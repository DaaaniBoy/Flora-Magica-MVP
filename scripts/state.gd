class_name GameState
extends RefCounted
## Pure game model: economy, garden grid, elemental interactions, seasons, events,
## prestige, NPC orders and offline progress. No UI code lives here.

signal changed                                   # anything that the HUD shows changed
signal board_changed                             # grid layout / flowers changed
signal harvested(idx: int, gold: float, essences: int, auto: bool)
signal scroll_dropped(idx: int)
signal fusion_discovered(t: int)
signal toast(text: String, color: Color)

const E = FM.E

# ---- economy ------------------------------------------------------------------------------
var gold: float = FM.START_GOLD
var run_gold: float = 0.0          # gold earned in the current run (prestige requirement)
var lifetime_gold: float = 0.0
var scrolls: int = 0
var prestige_count: int = 0
var season: int = FM.Season.SUMMER
var grid_size: int = 3

# ---- garden ---------------------------------------------------------------------------------
# cell = {"vase": bool, "type": int (-1 empty), "growth": float 0..1, "pest": float (-1 none, else seconds left to react)}
var cells: Array = []
var vases_bought: int = 0
var upgrades := {"speed": 0, "value": 0, "can": 0}
var seeds_bought := {}             # type -> count bought this run (seed cost scaling)

# ---- progression ----------------------------------------------------------------------------
var skills := {}                   # id -> level
var discovered := {}               # fusion type -> true when its seed has been obtained (permanent)
var fusion_progress := {}          # fusion type -> seconds side by side this run
var ever_planted := {}             # type -> count (encyclopedia)
var essences_harvested := {}       # type -> count
var gold_by_type := {}             # type -> lifetime gold
var run_gold_by_type := {}         # type -> gold this run

# ---- events ---------------------------------------------------------------------------------
var event_clock: float = 0.0
var storm_time: float = 0.0
var ladybug_time: float = 0.0
var infestation_time: float = 0.0
var infestation_debuff: bool = false
var pest_spawn_clock: float = 0.0

# ---- NPC orders -----------------------------------------------------------------------------
var orders: Array = []             # {"npc": int, "type": int, "need": int, "have": int, "reward": float, "cooldown": float}
var orders_done: int = 0

# ---- misc -----------------------------------------------------------------------------------
var play_time: float = 0.0
var tutorial_step: int = 0
var settings := {"music": 0.7, "sfx": 0.8, "ambience": 0.5}

var _stats: Array = []
var _dirty := true


func _init() -> void:
	changed.connect(_mark_dirty)
	board_changed.connect(_mark_dirty)
	for t in FM.ALL:
		ever_planted[t] = 0
		essences_harvested[t] = 0
		gold_by_type[t] = 0.0
		run_gold_by_type[t] = 0.0
		seeds_bought[t] = 0
	for f in FM.FUSIONS:
		discovered[f] = false
		fusion_progress[f] = 0.0
	build_grid(true)
	_fill_orders()


# =============================================================================================
# GRID
# =============================================================================================
func build_grid(first_vase: bool) -> void:
	cells.clear()
	for i in grid_size * grid_size:
		cells.append({"vase": false, "type": -1, "growth": 0.0, "pest": -1.0})
	if first_vase:
		cells[(grid_size * grid_size) / 2]["vase"] = true


func idx_of(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= grid_size or y >= grid_size:
		return -1
	return y * grid_size + x


func xy(i: int) -> Vector2i:
	return Vector2i(i % grid_size, i / grid_size)


func type_at(i: int) -> int:
	if i < 0 or i >= cells.size():
		return -1
	return cells[i]["type"]


func vase_count() -> int:
	var n := 0
	for c in cells:
		if c["vase"]:
			n += 1
	return n


func flower_count() -> int:
	var n := 0
	for c in cells:
		if c["type"] >= 0:
			n += 1
	return n


func max_vases() -> int:
	return grid_size * grid_size


func level(skill_id: String) -> int:
	return int(skills.get(skill_id, 0))


func has(skill_id: String) -> bool:
	return level(skill_id) > 0


# =============================================================================================
# ELEMENTAL INTERACTIONS (6.3.3 + 7.4)
# =============================================================================================
func air_neighbours(i: int) -> int:
	var p := xy(i)
	var n := 0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if type_at(idx_of(p.x + d.x, p.y + d.y)) == E.AIR:
			n += 1
	return n


## Range of the aura of the flower at i (Pollinating Breath from adjacent Air flowers).
func aura_range(i: int) -> int:
	var t := type_at(i)
	var air := air_neighbours(i)
	match t:
		E.FIRE, E.WATER:
			return 1 + air
		E.EARTH:
			return max(0, 1 - air)
		E.LAVA, E.VAPOR, E.MUD:
			return 1 + air
		E.SAND:
			return 3 if air > 0 else 2
		_:
			return 1


## Effects that the flower at `src` applies to the flower at `dst`.
## Returns Array of {"stat": "speed"/"value"/"quality", "amount": float}.
func effects_between(src: int, dst: int) -> Array:
	var out: Array = []
	var s := type_at(src)
	var t := type_at(dst)
	if s < 0 or t < 0 or src == dst:
		return out
	var a := xy(src)
	var b := xy(dst)
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	var manh := dx + dy
	var cheb := maxi(dx, dy)
	var rng := aura_range(src)
	var hit := false
	var extended := false
	match s:
		E.FIRE, E.EARTH, E.WATER:
			hit = (dx == 0 or dy == 0) and manh >= 1 and manh <= rng
			extended = manh > 1
		E.LAVA, E.VAPOR, E.MUD:
			hit = dx == dy and dx >= 1 and dx <= rng
			extended = dx > 1
		E.PLASMA:
			hit = cheb == 1
		E.SAND:
			hit = cheb >= 1 and cheb <= rng
			extended = cheb == 3
		E.ICE:
			hit = (dx == 0) != (dy == 0)
		_:
			hit = false
	if not hit:
		return out
	var eff := 1.0
	if extended:
		if t == E.PLASMA:
			return out # Plasma cancels every Pollinating Breath bonus aimed at it
		if t in FM.WATER_FAMILY or s == E.WATER:
			eff = 0.5
	var add := func(stat: String, amount: float) -> void:
		out.append({"stat": stat, "amount": amount * eff})
	match s:
		E.FIRE:
			if t == E.WATER: add.call("value", -0.5)
			elif t == E.AIR: add.call("value", 0.5)
		E.EARTH:
			if t == E.WATER: add.call("quality", 0.5)
			elif t == E.AIR: add.call("quality", -0.5)
		E.WATER:
			if t == E.FIRE: add.call("speed", -0.5)
			elif t == E.EARTH: add.call("speed", 0.5)
		E.LAVA:
			add.call("value", 0.5)
			add.call("quality", 0.5)
			if t in FM.WATER_FAMILY: add.call("speed", -0.5)
		E.VAPOR:
			add.call("speed", 0.75)
			if t in FM.EARTH_FAMILY: add.call("quality", -0.5)
		E.MUD:
			add.call("quality", 1.0)
			add.call("speed", -0.5)
		E.PLASMA:
			add.call("value", 0.5)
		E.SAND:
			if cheb == 1: add.call("speed", -0.5)
			else: add.call("quality", 0.75)
		E.ICE:
			if dy == 0:
				add.call("speed", 1.0)
			else:
				add.call("quality", -0.5)
				add.call("value", -0.5)
	return out


## Cells the flower at i touches with its aura -> net sign (+1 good, -1 bad, 0 neutral).
func aura_targets(i: int) -> Dictionary:
	var res := {}
	if type_at(i) < 0:
		return res
	for j in cells.size():
		if j == i or type_at(j) < 0:
			continue
		var effs := effects_between(i, j)
		if effs.is_empty():
			continue
		var sum := 0.0
		for e in effs:
			sum += e["amount"]
		res[j] = signf(sum)
	return res


## Cells covered by the aura shape (even if empty) – used for the hover preview.
func aura_shape(i: int) -> Array:
	var res: Array = []
	var s := type_at(i)
	if s < 0:
		return res
	var a := xy(i)
	var rng := aura_range(i)
	for j in cells.size():
		if j == i:
			continue
		var b := xy(j)
		var dx := absi(a.x - b.x)
		var dy := absi(a.y - b.y)
		var cheb := maxi(dx, dy)
		var inside := false
		match s:
			E.FIRE, E.EARTH, E.WATER:
				inside = (dx == 0 or dy == 0) and dx + dy <= rng
			E.LAVA, E.VAPOR, E.MUD:
				inside = dx == dy and dx <= rng
			E.PLASMA:
				inside = cheb == 1
			E.SAND:
				inside = cheb <= rng
			E.ICE:
				inside = dx == 0 or dy == 0
			E.AIR:
				inside = dx + dy == 1
		if inside:
			res.append(j)
	return res


# =============================================================================================
# FLOWER STATS
# =============================================================================================
func _mark_dirty() -> void:
	_dirty = true


## Cached stats of the flower at i (rebuilt whenever something changes).
func stats(i: int) -> Dictionary:
	if _dirty or _stats.size() != cells.size():
		_stats.clear()
		for j in cells.size():
			_stats.append(flower_stats(j))
		_dirty = false
	return _stats[i]


func flower_stats(i: int) -> Dictionary:
	var t := type_at(i)
	if t < 0:
		return {}
	var d: Dictionary = FM.FLOWERS[t]
	var base_time := float(d["time"])
	var base_value := float(d["value"])
	var base_quality := float(d["quality"])

	var speed_mod := 0.0
	var value_mod := 0.0
	var quality_mod := 0.0
	var notes: Array = []
	for j in cells.size():
		if j == i or type_at(j) < 0:
			continue
		for e in effects_between(j, i):
			match e["stat"]:
				"speed": speed_mod += e["amount"]
				"value": value_mod += e["amount"]
				"quality": quality_mod += e["amount"]
			notes.append({"from": type_at(j), "stat": e["stat"], "amount": e["amount"]})

	# step 1: adjacency acts on the BASE attribute (never below 10% for speed / quality)
	var speed_factor := maxf(0.1, 1.0 + speed_mod)
	var value: float = base_value * maxf(0.0, 1.0 + value_mod)
	var quality: float = maxf(base_quality * 0.1, base_quality * (1.0 + quality_mod))

	# step 2: multipliers on the CURRENT attribute
	var speed_mult := upgrade_mult("speed")
	var value_mult := upgrade_mult("value")
	var sinfo: Dictionary = FM.SEASONS[season]
	if FM.contains(t, sinfo["abundant"]):
		speed_mult *= 1.5; value_mult *= 0.75
	if FM.contains(t, sinfo["rare"]):
		speed_mult *= 0.75; value_mult *= 1.5
	for el in FM.BASIC:
		if FM.contains(t, el) and has(FM.CREATURES[el]["skill"]):
			speed_mult *= 1.5; value_mult *= 1.5
	if FM.is_fusion(t):
		var prod := level("prod_" + d["key"])
		speed_mult *= 1.0 + 0.1 * prod
		value_mult *= 1.0 + 0.1 * prod
	if storm_time > 0.0:
		speed_mult *= 2.0
	if ladybug_time > 0.0:
		value_mult *= 2.0
	if infestation_debuff:
		value_mult *= 0.5

	var time: float = base_time / maxf(0.1, speed_factor * speed_mult)
	return {
		"type": t,
		"base_time": float(d["time"]), "time": time,
		"base_value": float(d["value"]), "value": value * value_mult,
		"base_quality": base_quality, "quality": quality,
		"speed_mod": speed_mod, "value_mod": value_mod, "quality_mod": quality_mod,
		"speed_mult": speed_mult, "value_mult": value_mult,
		"range": aura_range(i), "notes": notes,
	}


func global_gold_mult() -> float:
	return global_gold_mult_for(prestige_count)


## Permanent gold multiplier after `n` prestiges (diminishing: 8% x sqrt(n)).
static func global_gold_mult_for(n: int) -> float:
	return 1.0 + FM.PRESTIGE_GLOBAL_BONUS * sqrt(float(maxi(0, n)))


func can_seconds() -> float:
	return 1.0 + FM.UPGRADES["can"]["step"] * upgrades["can"]


## Shop upgrade multiplier: 1 + step * level (Growing Speed, Sell Value).
func upgrade_mult(id: String) -> float:
	return 1.0 + FM.UPGRADES[id]["step"] * upgrades[id]


func expected_essences(quality: float) -> float:
	return 1.0 + quality / 100.0


func roll_essences(quality: float) -> int:
	var n := 1 + int(quality / 100.0)
	if randf() * 100.0 < fmod(quality, 100.0):
		n += 1
	return n


## Approximate passive income per second (all flowers harvested on time).
func income_per_second() -> float:
	var total := 0.0
	for i in cells.size():
		if type_at(i) < 0:
			continue
		var st := stats(i)
		total += st["value"] * expected_essences(st["quality"]) / maxf(1.0, st["time"])
	return total * global_gold_mult()


# =============================================================================================
# TICK
# =============================================================================================
func tick(delta: float) -> void:
	play_time += delta
	for i in cells.size():
		var c: Dictionary = cells[i]
		if c["type"] < 0:
			continue
		if c["pest"] >= 0.0:
			c["pest"] = maxf(0.0, c["pest"] - delta)
			if c["pest"] <= 0.0 and infestation_time > 0.0 and not infestation_debuff:
				infestation_debuff = true
				toast.emit("A pest escaped! Sell Value halved until the infestation ends.", Color("#c38cff"))
				changed.emit()
			continue # infested flowers stop growing
		if c["growth"] < 1.0:
			var st := stats(i)
			c["growth"] = minf(1.0, c["growth"] + delta / maxf(0.5, st["time"]))
		if c["growth"] >= 1.0 and is_auto_collected(c["type"]):
			harvest(i, true)

	# timed buffs
	if storm_time > 0.0:
		storm_time = maxf(0.0, storm_time - delta)
		if storm_time == 0.0: changed.emit()
	if ladybug_time > 0.0:
		ladybug_time = maxf(0.0, ladybug_time - delta)
		if ladybug_time == 0.0: changed.emit()
	if infestation_time > 0.0:
		infestation_time = maxf(0.0, infestation_time - delta)
		if infestation_time == 0.0:
			end_infestation()

	# NPC orders cooldowns
	for o in orders:
		if o["cooldown"] > 0.0:
			o["cooldown"] = maxf(0.0, o["cooldown"] - delta)
			if o["cooldown"] == 0.0:
				_new_order(o)
				changed.emit()


## Called once per second: fusion-seed discovery timers.
func tick_fusions(delta: float) -> void:
	for f in FM.FUSIONS:
		if discovered[f] or not has("seed_" + FM.FLOWERS[f]["key"]):
			continue
		var parts: Array = FM.FLOWERS[f]["parts"]
		if _pair_adjacent(parts[0], parts[1]):
			fusion_progress[f] += delta
			if fusion_progress[f] >= FM.FUSION_SEED_SECONDS:
				discovered[f] = true
				fusion_discovered.emit(f)
				changed.emit()


func _pair_adjacent(a: int, b: int) -> bool:
	for i in cells.size():
		if type_at(i) != a:
			continue
		var p := xy(i)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if type_at(idx_of(p.x + d.x, p.y + d.y)) == b:
				return true
	return false


func is_auto_collected(t: int) -> bool:
	if FM.is_fusion(t):
		for el in FM.FLOWERS[t]["parts"]:
			if has("spec_" + FM.FLOWERS[el]["key"]):
				return true
		return false
	return has("collect_" + FM.FLOWERS[t]["key"])


func collector_for(t: int) -> int:
	## Which creature (element) collects this flower, -1 if none.
	if FM.is_fusion(t):
		for el in FM.FLOWERS[t]["parts"]:
			if has("spec_" + FM.FLOWERS[el]["key"]):
				return el
		return -1
	return t if has("collect_" + FM.FLOWERS[t]["key"]) else -1


# =============================================================================================
# PLAYER ACTIONS
# =============================================================================================
func add_gold(amount: float, t: int = -1) -> void:
	gold += amount
	run_gold += amount
	lifetime_gold += amount
	if t >= 0:
		gold_by_type[t] += amount
		run_gold_by_type[t] += amount
	changed.emit()


func harvest(i: int, auto := false) -> void:
	var c: Dictionary = cells[i]
	var t: int = c["type"]
	if t < 0 or c["growth"] < 1.0:
		return
	var st := stats(i)
	var ess := roll_essences(st["quality"])
	var amount: float = round(st["value"] * ess * global_gold_mult())
	c["growth"] = 0.0
	essences_harvested[t] += ess
	add_gold(amount, t)
	_progress_orders(t, ess)
	if FM.is_fusion(t) and level("pure_extraction") > 0:
		if randf() < FM.PURE_EXTRACTION_CHANCE * level("pure_extraction"):
			scrolls += 1
			scroll_dropped.emit(i)
	harvested.emit(i, amount, ess, auto)


func water(i: int) -> void:
	var c: Dictionary = cells[i]
	if c["type"] < 0 or c["growth"] >= 1.0 or c["pest"] >= 0.0:
		return
	var st := stats(i)
	c["growth"] = minf(1.0, c["growth"] + can_seconds() / maxf(0.5, st["time"]))


func seed_cost(t: int) -> float:
	return round(FM.FLOWERS[t]["cost"] * pow(FM.SEED_MULT, seeds_bought[t]))


func seed_available(t: int) -> bool:
	if t in FM.BASIC:
		return true
	return discovered.get(t, false)


func plant(i: int, t: int) -> bool:
	var c: Dictionary = cells[i]
	if not c["vase"] or c["type"] >= 0 or not seed_available(t):
		return false
	var cost := seed_cost(t)
	if gold < cost:
		return false
	gold -= cost
	seeds_bought[t] += 1
	c["type"] = t
	c["growth"] = 0.0
	c["pest"] = -1.0
	ever_planted[t] += 1
	changed.emit()
	board_changed.emit()
	return true


func dig(i: int) -> void:
	var c: Dictionary = cells[i]
	if c["type"] < 0:
		return
	c["type"] = -1
	c["growth"] = 0.0
	c["pest"] = -1.0
	board_changed.emit()
	changed.emit()


func vase_cost() -> float:
	return round(FM.VASE_BASE_COST * pow(FM.VASE_MULT, vases_bought))


func can_buy_vase() -> bool:
	return vase_count() < max_vases() and gold >= vase_cost()


func place_vase(i: int) -> bool:
	if cells[i]["vase"] or not can_buy_vase():
		return false
	gold -= vase_cost()
	vases_bought += 1
	cells[i]["vase"] = true
	changed.emit()
	board_changed.emit()
	return true


func upgrade_cost(id: String) -> float:
	return round(FM.UPGRADES[id]["base"] * pow(FM.UPGRADES[id]["mult"], upgrades[id]))


func buy_upgrade(id: String) -> bool:
	if upgrades[id] >= FM.UPGRADES[id]["max"]:
		return false
	var cost := upgrade_cost(id)
	if gold < cost:
		return false
	gold -= cost
	upgrades[id] += 1
	changed.emit()
	return true


# ---- skills ---------------------------------------------------------------------------------
func skill_cost(id: String) -> int:
	var s: Dictionary = FM.SKILLS[id]
	var lv := level(id)
	if lv >= s["max"]:
		return -1
	return s["costs"][lv]


func skill_unlocked(id: String) -> bool:
	var s: Dictionary = FM.SKILLS[id]
	for r in s.get("req", []):
		if level(r[0]) < r[1]:
			return false
	var any: Array = s.get("req_any", [])
	if not any.is_empty():
		for r in any:
			if has(r):
				return true
		return false
	return true


func buy_skill(id: String) -> bool:
	var cost := skill_cost(id)
	if cost < 0 or not skill_unlocked(id) or scrolls < cost:
		return false
	scrolls -= cost
	skills[id] = level(id) + 1
	changed.emit()
	board_changed.emit()
	return true


func any_alchemy() -> bool:
	for f in FM.FUSIONS:
		if has("seed_" + FM.FLOWERS[f]["key"]):
			return true
	return false


# ---- prestige -------------------------------------------------------------------------------
func prestige_scrolls() -> int:
	return int(floor(scroll_progress() + 1e-9))


## Continuous scroll count for this run (the integer part is what a prestige gives).
func scroll_progress() -> float:
	return pow(maxf(0.0, run_gold) / float(FM.PRESTIGE_GOLD), FM.PRESTIGE_EXPONENT)


func can_prestige() -> bool:
	return prestige_scrolls() >= 1


func next_scroll_gold() -> float:
	var n := float(prestige_scrolls() + 1)
	return ceilf(pow(n, 1.0 / FM.PRESTIGE_EXPONENT) * float(FM.PRESTIGE_GOLD))


func next_grid_size() -> int:
	if grid_size == 3:
		return 4
	if grid_size == 4 and any_alchemy():
		return 5
	return grid_size


func kingdom_name() -> String:
	return FM.KINGDOMS[mini(prestige_count, FM.KINGDOMS.size() - 1)]


func do_prestige() -> int:
	if not can_prestige():
		return 0
	var gained := prestige_scrolls()
	scrolls += gained
	prestige_count += 1
	season = (season + 1) % 4
	grid_size = next_grid_size()
	gold = FM.START_GOLD
	run_gold = 0.0
	vases_bought = 0
	for k in upgrades.keys():
		upgrades[k] = 0
	for t in FM.ALL:
		seeds_bought[t] = 0
		run_gold_by_type[t] = 0.0
	for f in FM.FUSIONS:
		if not discovered[f]:
			fusion_progress[f] = 0.0
	storm_time = 0.0
	ladybug_time = 0.0
	end_infestation()
	event_clock = 0.0
	build_grid(true)
	orders.clear()
	_fill_orders()
	changed.emit()
	board_changed.emit()
	return gained


# =============================================================================================
# NATURAL EVENTS
# =============================================================================================
func pest_chance() -> float:
	return FM.PEST_BASE_CHANCE - 0.08 * level("protection")


func storm_chance() -> float:
	return FM.STORM_BASE_CHANCE + 0.08 * level("blue_clouds")


func ladybug_chance() -> float:
	return FM.LADYBUG_BASE_CHANCE + 0.08 * level("ladybug_swarm")


func start_infestation() -> void:
	infestation_time = FM.PEST_DURATION - 30.0 * level("anti_pest")
	infestation_debuff = false
	pest_spawn_clock = 2.0
	changed.emit()


func end_infestation() -> void:
	infestation_time = 0.0
	infestation_debuff = false
	for c in cells:
		c["pest"] = -1.0
	changed.emit()


func infest_random() -> int:
	var options: Array = []
	for i in cells.size():
		if cells[i]["type"] >= 0 and cells[i]["pest"] < 0.0:
			options.append(i)
	if options.is_empty():
		return -1
	var i: int = options.pick_random()
	cells[i]["pest"] = FM.PEST_REACT_SECONDS
	return i


func squash_pest(i: int) -> bool:
	if cells[i]["pest"] < 0.0:
		return false
	cells[i]["pest"] = -1.0
	return true


func activate_storm() -> void:
	storm_time += FM.STORM_DURATION + 30.0 * level("mana_flood")
	changed.emit()


func activate_ladybug() -> void:
	ladybug_time += FM.LADYBUG_DURATION + 30.0 * level("lasting_luck")
	changed.emit()


# =============================================================================================
# NPC ORDERS
# =============================================================================================
func _fill_orders() -> void:
	while orders.size() < FM.ORDER_SLOTS:
		var o := {"npc": 0, "type": E.FIRE, "need": 1, "have": 0, "reward": 0.0, "cooldown": 0.0}
		_new_order(o)
		orders.append(o)


func _available_types() -> Array:
	var res: Array = FM.BASIC.duplicate()
	for f in FM.FUSIONS:
		if discovered[f]:
			res.append(f)
	return res


func _new_order(o: Dictionary) -> void:
	var taken: Array = []
	for other in orders:
		if other != o and other["cooldown"] <= 0.0:
			taken.append(other["npc"])
	var npc_i := randi() % FM.NPCS.size()
	for attempt in 10:
		if not npc_i in taken:
			break
		npc_i = randi() % FM.NPCS.size()
	var npc: Dictionary = FM.NPCS[npc_i]
	var t: int = npc["likes"]
	if t < 0:
		t = _available_types().pick_random()
	var fusion := FM.is_fusion(t)
	var need := randi_range(2, 4) if fusion else randi_range(4, 12)
	need += prestige_count
	o["npc"] = npc_i
	o["type"] = t
	o["need"] = need
	o["have"] = 0
	var unit: float = float(FM.FLOWERS[t]["value"]) * upgrade_mult("value")
	o["reward"] = round(need * unit * FM.ORDER_REWARD_MULT * global_gold_mult())
	o["cooldown"] = 0.0


func _progress_orders(t: int, ess: int) -> void:
	for o in orders:
		if o["cooldown"] <= 0.0 and o["type"] == t and o["have"] < o["need"]:
			o["have"] = mini(o["need"], o["have"] + ess)
			changed.emit()
			return


func order_ready(k: int) -> bool:
	var o: Dictionary = orders[k]
	return o["cooldown"] <= 0.0 and o["have"] >= o["need"]


func deliver_order(k: int) -> float:
	if not order_ready(k):
		return 0.0
	var o: Dictionary = orders[k]
	var reward: float = o["reward"]
	add_gold(reward)
	orders_done += 1
	o["cooldown"] = FM.ORDER_COOLDOWN
	o["have"] = 0
	changed.emit()
	return reward


func skip_order(k: int) -> void:
	var o: Dictionary = orders[k]
	o["cooldown"] = FM.ORDER_COOLDOWN
	changed.emit()


# =============================================================================================
# OFFLINE (AFK) PROGRESS
# =============================================================================================
## Simulates time away. Returns {"seconds", "gold", "harvests"}.
func apply_offline(seconds: float) -> Dictionary:
	seconds = clampf(seconds, 0.0, FM.OFFLINE_CAP_SECONDS)
	var res := {"seconds": seconds, "gold": 0.0, "harvests": 0}
	if seconds < 30.0:
		return res
	# buffs and events run out while away
	storm_time = maxf(0.0, storm_time - seconds)
	ladybug_time = maxf(0.0, ladybug_time - seconds)
	if infestation_time > 0.0:
		end_infestation()
	var gm := global_gold_mult()
	for i in cells.size():
		var c: Dictionary = cells[i]
		var t: int = c["type"]
		if t < 0:
			continue
		c["pest"] = -1.0
		var st := flower_stats(i)
		var cycles_f: float = c["growth"] + seconds / maxf(1.0, st["time"])
		var per: float = st["value"] * expected_essences(st["quality"]) * gm
		if is_auto_collected(t):
			var cycles := int(floor(cycles_f))
			res["gold"] += cycles * per
			res["harvests"] += cycles
			essences_harvested[t] += int(cycles * expected_essences(st["quality"]))
			gold_by_type[t] += cycles * per
			run_gold_by_type[t] += cycles * per
			c["growth"] = fmod(cycles_f, 1.0)
		else:
			# the mage's helpers sell part of what grew while you were away
			var extra := int(floor(cycles_f)) - 1
			if extra > 0:
				var g: float = extra * per * FM.OFFLINE_MANUAL_EFFICIENCY
				res["gold"] += g
				res["harvests"] += extra
				gold_by_type[t] += g
				run_gold_by_type[t] += g
			c["growth"] = minf(1.0, cycles_f)
	res["gold"] = round(res["gold"])
	gold += res["gold"]
	run_gold += res["gold"]
	lifetime_gold += res["gold"]
	tick_fusions(seconds)
	changed.emit()
	return res


# =============================================================================================
# SAVE / LOAD
# =============================================================================================
func to_dict() -> Dictionary:
	return {
		"version": 3,
		"saved_at": Time.get_unix_time_from_system(),
		"gold": gold, "run_gold": run_gold, "lifetime_gold": lifetime_gold,
		"scrolls": scrolls, "prestige_count": prestige_count, "season": season, "grid_size": grid_size,
		"cells": cells, "vases_bought": vases_bought, "upgrades": upgrades,
		"seeds_bought": _keys_to_str(seeds_bought), "skills": skills,
		"discovered": _keys_to_str(discovered), "fusion_progress": _keys_to_str(fusion_progress),
		"ever_planted": _keys_to_str(ever_planted), "essences_harvested": _keys_to_str(essences_harvested),
		"gold_by_type": _keys_to_str(gold_by_type), "run_gold_by_type": _keys_to_str(run_gold_by_type),
		"storm_time": storm_time, "ladybug_time": ladybug_time,
		"infestation_time": infestation_time, "infestation_debuff": infestation_debuff,
		"orders": orders, "orders_done": orders_done,
		"play_time": play_time, "tutorial_step": tutorial_step, "settings": settings,
	}


func from_dict(d: Dictionary) -> void:
	gold = float(d.get("gold", gold))
	run_gold = float(d.get("run_gold", 0.0))
	lifetime_gold = float(d.get("lifetime_gold", 0.0))
	scrolls = int(d.get("scrolls", 0))
	prestige_count = int(d.get("prestige_count", 0))
	season = int(d.get("season", 0))
	grid_size = int(d.get("grid_size", 3))
	vases_bought = int(d.get("vases_bought", 0))
	var up: Dictionary = d.get("upgrades", {})
	for k in upgrades.keys():
		upgrades[k] = int(up.get(k, 0))
	skills = {}
	var sk: Dictionary = d.get("skills", {})
	for k in sk.keys():
		if FM.SKILLS.has(k):
			skills[k] = int(sk[k])
	_load_int_map(seeds_bought, d.get("seeds_bought", {}), true)
	_load_int_map(discovered, d.get("discovered", {}), false, true)
	_load_int_map(fusion_progress, d.get("fusion_progress", {}), false)
	_load_int_map(ever_planted, d.get("ever_planted", {}), true)
	_load_int_map(essences_harvested, d.get("essences_harvested", {}), true)
	_load_int_map(gold_by_type, d.get("gold_by_type", {}), false)
	_load_int_map(run_gold_by_type, d.get("run_gold_by_type", {}), false)
	storm_time = float(d.get("storm_time", 0.0))
	ladybug_time = float(d.get("ladybug_time", 0.0))
	infestation_time = float(d.get("infestation_time", 0.0))
	infestation_debuff = bool(d.get("infestation_debuff", false)) and infestation_time > 0.0
	orders_done = int(d.get("orders_done", 0))
	play_time = float(d.get("play_time", 0.0))
	tutorial_step = int(d.get("tutorial_step", 0))
	var st: Dictionary = d.get("settings", {})
	for k in settings.keys():
		settings[k] = float(st.get(k, settings[k]))
	build_grid(false)
	var saved_cells: Array = d.get("cells", [])
	for i in mini(saved_cells.size(), cells.size()):
		var c: Dictionary = saved_cells[i]
		cells[i]["vase"] = bool(c.get("vase", false))
		cells[i]["type"] = int(c.get("type", -1))
		cells[i]["growth"] = float(c.get("growth", 0.0))
		# pests survive a restart only while their infestation is still running
		cells[i]["pest"] = float(c.get("pest", -1.0)) if infestation_time > 0.0 and cells[i]["type"] >= 0 else -1.0
	if vase_count() == 0:
		cells[cells.size() / 2]["vase"] = true
	orders.clear()
	for o in d.get("orders", []):
		orders.append({"npc": int(o.get("npc", 0)), "type": int(o.get("type", 0)), "need": int(o.get("need", 1)),
			"have": int(o.get("have", 0)), "reward": float(o.get("reward", 0.0)), "cooldown": float(o.get("cooldown", 0.0))})
	_fill_orders()


func _keys_to_str(m: Dictionary) -> Dictionary:
	var r := {}
	for k in m.keys():
		r[str(k)] = m[k]
	return r


func _load_int_map(target: Dictionary, src: Dictionary, as_int: bool, as_bool := false) -> void:
	for k in target.keys():
		var v = src.get(str(k), target[k])
		if as_bool:
			target[k] = bool(v)
		elif as_int:
			target[k] = int(v)
		else:
			target[k] = float(v)
