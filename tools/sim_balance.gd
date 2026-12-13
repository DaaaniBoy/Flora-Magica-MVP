extends SceneTree
## Balance simulator: a bot plays the real GameState in simulated time and reports how long
## each milestone takes.
##   godot --headless -s tools/sim_balance.gd -- --cps=1 --hours=40 [--seed=1] [--verbose]
## --cps   clicks per second spent watering (0 = idle player, 2 = very active)
## The bot harvests on time, delivers orders, buys the best shop item it can afford,
## prestiges when the scroll rate of the run starts to fall, and spends scrolls on a
## sensible skill order. Natural events are rolled like the game does (no pests clicked).

var cps := 1.0
var hours := 40.0
var verbose := false
var st: GameState
var t := 0.0
var run_start := 0.0
var best_rate := 0.0
var click_acc := 0.0
var milestones: Array = []
var runs: Array = []
var prof := [0, 0, 0, 0]

const SKILL_ORDER := [
	"animal_fire", "animal_water", "animal_earth", "animal_air", "ladybug", "mana_storm",
	"seed_vapor", "seed_lava", "seed_plasma", "seed_ice", "seed_mud", "seed_sand",
	"collect_fire", "collect_water", "collect_earth", "collect_air",
	"spec_fire", "spec_water", "spec_earth", "spec_air",
	"prod_vapor", "prod_plasma", "prod_lava", "prod_ice", "prod_sand", "prod_mud",
	"anti_pest", "protection", "mana_flood", "blue_clouds", "lasting_luck", "ladybug_swarm",
	"pure_extraction",
]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cps="): cps = float(a.substr(6))
		elif a.begins_with("--hours="): hours = float(a.substr(8))
		elif a.begins_with("--seed="): seed(int(a.substr(7)))
		elif a == "--verbose": verbose = true
	st = GameState.new()
	# stats only change with the board, upgrades, skills and events: mark them by hand
	# (the game recomputes on every change signal, too slow for hours of simulated play)
	st.changed.disconnect(st._mark_dirty)
	_mark("start", "")
	var dt := 2.0
	var last_grid := st.grid_size
	var all_skills := false
	var all_disc := false
	while t < hours * 3600.0:
		_step(dt)
		t += dt
		if st.grid_size != last_grid:
			last_grid = st.grid_size
			_mark("garden %dx%d" % [last_grid, last_grid], "")
		if not all_disc and st.discovered.values().all(func(v): return v):
			all_disc = true
			_mark("all 6 fusions discovered", "")
		if not all_skills and _tree_done():
			all_skills = true
			_mark("skill tree complete", "")
	print("\n=== cps=%.1f  simulated %.0fh ===" % [cps, hours])
	for m in milestones:
		print("%8s  %s %s" % [FM.fmt_time(m[0]), m[1], m[2]])
	print("profile ms tick/water/plant/shop+prestige: ", prof.map(func(x): return x / 1000))
	print("\nprestige runs: %d" % runs.size())
	var shown := 0
	for r in runs:
		if shown < 12 or r == runs[-1]:
			print("  run %2d: %7s  +%3d scrolls  run gold %-8s  up S%d V%d C%d  vases %d" % ([shown + 1] + r))
		shown += 1
	print("final: scrolls spent+held %d, prestige %d, gold/s %s, skills %d/%d" % [
		_scrolls_total(), st.prestige_count, FM.fmt(st.income_per_second()), _skills_owned(), _skills_max()])
	quit()


func _mark(what: String, extra: String) -> void:
	milestones.append([t, what, extra])
	if verbose:
		print("%8s  %s %s" % [FM.fmt_time(t), what, extra])


func _step(dt: float) -> void:
	var buffs := st.storm_time > 0.0 or st.ladybug_time > 0.0 or st.infestation_debuff
	var p0 := Time.get_ticks_usec()
	st.tick(dt)
	prof[0] += Time.get_ticks_usec() - p0
	if buffs != (st.storm_time > 0.0 or st.ladybug_time > 0.0 or st.infestation_debuff):
		st._dirty = true
	st.tick_fusions(dt)
	# natural events every 2 minutes (bot clicks clouds / ladybugs, ignores pests)
	st.event_clock += dt
	if st.event_clock >= FM.EVENT_ROLL_SECONDS:
		st.event_clock = 0.0
		if st.has("ladybug") and randf() < st.ladybug_chance():
			st.ladybug_time = FM.LADYBUG_DURATION + 30.0 * st.level("lasting_luck")
		if st.has("mana_storm") and randf() < st.storm_chance():
			st.storm_time = FM.STORM_DURATION + 30.0 * st.level("mana_flood")
		st._dirty = true
	# harvest + water
	for i in st.cells.size():
		if st.type_at(i) >= 0 and st.cells[i]["growth"] >= 1.0:
			st.harvest(i)
	p0 = Time.get_ticks_usec()
	click_acc += cps * dt
	while click_acc >= 1.0:
		click_acc -= 1.0
		var best := -1
		var best_left := 0.0
		for i in st.cells.size():
			if st.type_at(i) >= 0 and st.cells[i]["growth"] < 1.0:
				var left: float = (1.0 - st.cells[i]["growth"]) * st.stats(i)["time"]
				if left > best_left:
					best_left = left; best = i
		if best >= 0:
			st.water(best)
	prof[1] += Time.get_ticks_usec() - p0
	for k in st.orders.size():
		if st.order_ready(k):
			st.deliver_order(k)
		elif st.orders[k]["cooldown"] <= 0.0 and not st.orders[k]["type"] in _planted_types():
			st.skip_order(k)
	if int(t) % 5 == 0:
		p0 = Time.get_ticks_usec()
		_plant()
		prof[2] += Time.get_ticks_usec() - p0
		p0 = Time.get_ticks_usec()
		_shop()
		_maybe_prestige()
		prof[3] += Time.get_ticks_usec() - p0


func _planted_types() -> Array:
	var r: Array = []
	for i in st.cells.size():
		if st.type_at(i) >= 0 and not st.type_at(i) in r:
			r.append(st.type_at(i))
	return r


func _shop() -> void:
	for i in st.cells.size():
		if st.cells[i]["vase"] and st.type_at(i) < 0:
			return   # save for seeds first
	for guard in 50:
		var opts: Array = []
		if st.vase_count() < st.max_vases():
			opts.append(["vase", st.vase_cost() * 0.6])   # vases are worth more than a level
		for id in FM.UPGRADES.keys():
			if st.upgrades[id] < FM.UPGRADES[id]["max"]:
				var w := 1.0 if id != "can" else (1.0 if cps >= 1.0 else 4.0)
				opts.append([id, st.upgrade_cost(id) * w])
		if opts.is_empty():
			return
		opts.sort_custom(func(a, b): return a[1] < b[1])
		var id: String = opts[0][0]
		if id == "vase":
			var free := -1
			for i in st.cells.size():
				if not st.cells[i]["vase"]:
					free = i; break
			if free < 0 or not st.place_vase(free):
				return
		elif not st.buy_upgrade(id):
			return
		st._dirty = true


## Plants every empty vase with the flower that raises income the most
## (and keeps any fusion pair the run still needs side by side).
func _plant() -> void:
	for i in st.cells.size():
		if not st.cells[i]["vase"] or st.type_at(i) >= 0:
			continue
		var best := -1
		var best_score := -1.0
		for ty in FM.ALL:
			if not st.seed_available(ty) or st.seed_cost(ty) > st.gold:
				continue
			st.cells[i]["type"] = ty
			st._dirty = true
			var score := st.income_per_second() - st.seed_cost(ty) / 600.0
			score += _pair_bonus(i, ty)
			st.cells[i]["type"] = -1
			st._dirty = true
			if score > best_score:
				best_score = score; best = ty
		if best >= 0:
			st.plant(i, best)


func _pair_bonus(i: int, ty: int) -> float:
	var bonus := 0.0
	for f in FM.FUSIONS:
		if st.discovered[f] or not st.has("seed_" + FM.FLOWERS[f]["key"]):
			continue
		var parts: Array = FM.FLOWERS[f]["parts"]
		if not ty in parts:
			continue
		var other: int = parts[1] if ty == parts[0] else parts[0]
		var p := st.xy(i)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if st.type_at(st.idx_of(p.x + d.x, p.y + d.y)) == other:
				bonus += 1e9
	return bonus


func _maybe_prestige() -> void:
	var gain := st.prestige_scrolls()
	var rt := t - run_start
	if gain < 1 or rt < 60.0:
		return
	var rate := st.scroll_progress() / rt
	best_rate = maxf(best_rate, rate)
	# keep going while fusions are being discovered this run
	for f in FM.FUSIONS:
		if not st.discovered[f] and st.has("seed_" + FM.FLOWERS[f]["key"]) and st.fusion_progress[f] > 0.0:
			return
	if rate < best_rate * 0.85 or rt > 6 * 3600.0:
		runs.append([FM.fmt_time(rt), gain, FM.fmt(st.run_gold), st.upgrades["speed"], st.upgrades["value"], st.upgrades["can"], st.vase_count()])
		if runs.size() == 1:
			_mark("first prestige", "(+%d scrolls)" % gain)
		st.do_prestige()
		st._dirty = true
		run_start = t
		best_rate = 0.0
		_buy_skills()


func _buy_skills() -> void:
	var bought := true
	while bought:
		bought = false
		for id in SKILL_ORDER:
			if st.buy_skill(id):
				st._dirty = true
				bought = true
				if verbose: print("         skill %s" % id)
				break


func _tree_done() -> bool:
	for id in FM.SKILLS.keys():
		if st.level(id) < FM.SKILLS[id]["max"]:
			return false
	return true


func _skills_owned() -> int:
	var n := 0
	for id in FM.SKILLS.keys():
		n += st.level(id)
	return n


func _skills_max() -> int:
	var n := 0
	for id in FM.SKILLS.keys():
		n += FM.SKILLS[id]["max"]
	return n


func _scrolls_total() -> int:
	var n := st.scrolls
	for id in FM.SKILLS.keys():
		var c: Array = FM.SKILLS[id]["costs"]
		for k in st.level(id):
			n += c[k]
	return n
