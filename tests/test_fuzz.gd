extends SceneTree
## Randomised playtest:  godot --headless -s tests/test_fuzz.gd -- --fresh
## 1) model: thousands of random actions on GameState, checking invariants after each one;
## 2) UI: the same through the game controller (buttons, modals, frames, prestige).
## Any "SCRIPT ERROR" in the output also counts as a failure (check it in CI logs).

var fails := 0
var fail_msgs := {}


func check(cond: bool, msg: String) -> void:
	if not cond:
		fails += 1
		if not fail_msgs.has(msg):
			fail_msgs[msg] = true
			print("FAIL: ", msg)


func finite(x: float) -> bool:
	return not is_nan(x) and not is_inf(x)


func invariants(st: GameState, where: String) -> void:
	check(finite(st.gold) and st.gold >= -0.001, "%s: gold finite and >= 0 (%s)" % [where, st.gold])
	check(finite(st.run_gold) and st.run_gold >= 0.0, "%s: run gold sane" % where)
	check(st.scrolls >= 0, "%s: scrolls >= 0" % where)
	check(st.cells.size() == st.grid_size * st.grid_size, "%s: grid size matches cells" % where)
	check(st.vase_count() <= st.max_vases(), "%s: vases <= max" % where)
	for i in st.cells.size():
		var c: Dictionary = st.cells[i]
		var t: int = c["type"]
		check(t >= -1 and t < FM.FLOWERS.size(), "%s: valid type" % where)
		check(c["growth"] >= 0.0 and c["growth"] <= 1.0, "%s: growth within 0..1" % where)
		if t >= 0:
			check(c["vase"], "%s: flower only in a vase" % where)
			var s := st.stats(i)
			check(finite(s["time"]) and s["time"] > 0.0, "%s: grow time > 0 (%s)" % [where, s["time"]])
			check(finite(s["value"]) and s["value"] >= 0.0, "%s: value >= 0 (%s)" % [where, s["value"]])
			check(finite(s["quality"]) and s["quality"] >= 0.0, "%s: quality >= 0" % where)
	check(finite(st.income_per_second()), "%s: income finite" % where)
	var npcs := {}
	for o in st.orders:
		if o["cooldown"] <= 0.0:
			check(o["need"] > 0, "%s: order needs something" % where)
			check(not npcs.has(o["npc"]), "%s: no duplicate NPC in orders" % where)
			npcs[o["npc"]] = true
			check(st.seed_available(o["type"]), "%s: order asks for an available flower" % where)


func roundtrip(st: GameState) -> void:
	var a := st.to_dict()
	var b := GameState.new()
	b.from_dict(JSON.parse_string(JSON.stringify(a)))
	var d := b.to_dict()
	a.erase("saved_at")
	d.erase("saved_at")
	if JSON.stringify(a) != JSON.stringify(d) and not fail_msgs.has("save -> load -> save is identical"):
		for k in a:
			if JSON.stringify(a[k]) != JSON.stringify(d.get(k)):
				print("  differs: ", k, "\n    before: ", JSON.stringify(a[k]).left(300), "\n    after:  ", JSON.stringify(d.get(k)).left(300))
	check(JSON.stringify(a) == JSON.stringify(d), "save -> load -> save is identical")
	for i in st.cells.size():
		if st.type_at(i) >= 0:
			check(is_equal_approx(st.stats(i)["value"], b.stats(i)["value"]), "loaded game has the same flower stats")


func model_fuzz(seed_n: int, steps: int) -> void:
	seed(seed_n)
	var st := GameState.new()
	var all_skills: Array = FM.SKILLS.keys()
	for step in steps:
		var r := randi() % 100
		var i := randi() % st.cells.size()
		if r < 25:
			st.plant(i, randi() % FM.FLOWERS.size())
		elif r < 40:
			st.water(i)
		elif r < 55:
			st.harvest(i)
		elif r < 60:
			st.dig(i)
		elif r < 65:
			if st.can_buy_vase():
				st.place_vase(i)
		elif r < 72:
			st.buy_upgrade(["speed", "value", "can"][randi() % 3])
		elif r < 76:
			st.scrolls += randi() % 3
			st.buy_skill(all_skills[randi() % all_skills.size()])
		elif r < 80:
			if randf() < 0.5:
				st.start_infestation()
				for k in 3:
					st.infest_random()
			else:
				st.squash_pest(i)
		elif r < 83:
			[st.activate_storm, st.activate_ladybug][randi() % 2].call()
		elif r < 87:
			var k := randi() % maxi(1, st.orders.size())
			if st.orders.size() > 0:
				if st.order_ready(k):
					st.deliver_order(k)
				elif randf() < 0.3:
					st.skip_order(k)
		elif r < 89:
			st.add_gold(randf() * 400000.0)
			if st.can_prestige():
				var before := st.grid_size
				var gain := st.do_prestige()
				check(gain >= 1, "prestige gives at least one scroll")
				check(st.grid_size >= before, "prestige never shrinks the garden")
				check(st.gold == FM.START_GOLD, "prestige resets gold")
		elif r < 90:
			var res := st.apply_offline(randf() * 200000.0)
			check(finite(res["gold"]) and res["gold"] >= 0.0, "offline gold sane")
		else:
			var dt := randf() * 30.0
			st.tick(dt)
			st.tick_fusions(dt)
		invariants(st, "model seed %d step %d" % [seed_n, step])
		if step % 250 == 0:
			roundtrip(st)
	roundtrip(st)
	print("model seed %d: prestige %d, grid %d, gold %s" % [seed_n, st.prestige_count, st.grid_size, FM.fmt(st.gold)])


func ui_fuzz(seed_n: int, steps: int) -> void:
	seed(seed_n)
	var g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var st: GameState = g.state
	for step in steps:
		var r := randi() % 100
		var n: int = st.cells.size()
		if r < 20:
			g._on_seed_pressed(randi() % FM.FLOWERS.size())
			g._on_slot_pressed(randi() % n)
		elif r < 45:
			g._on_slot_pressed(randi() % n)
		elif r < 50:
			g._on_vase_pressed()
			g._on_slot_pressed(randi() % n)
		elif r < 55:
			g._toggle_shovel()
			g._on_slot_pressed(randi() % n)
		elif r < 62:
			g._on_upgrade_pressed(["speed", "value", "can"][randi() % 3])
		elif r < 66:
			if st.orders.size() > 0:
				g._on_deliver(randi() % st.orders.size())
		elif r < 70:
			g._on_slot_hovered(randi() % n)
			g._refresh_highlights()
			g._on_slot_unhovered(randi() % n)
		elif r < 73:
			[g.open_skill_tree, g.open_encyclopedia, g.open_settings].pick_random().call()
			await process_frame
			g.close_modal()
		elif r < 75:
			st.add_gold(500000.0)
			if st.can_prestige():
				g._do_prestige()
				await process_frame
				check(g.slots.size() == st.cells.size(), "UI grid rebuilt after prestige")
		elif r < 77:
			g._roll_events()
		else:
			g._process(randf() * 2.0)
		if step % 20 == 0:
			await process_frame
		invariants(st, "ui seed %d step %d" % [seed_n, step])
	g.queue_free()
	await process_frame
	print("ui seed %d: prestige %d, grid %d" % [seed_n, st.prestige_count, st.grid_size])


func _initialize() -> void:
	for s in [1, 2, 3, 4, 5]:
		model_fuzz(s, 3000)
	for s in [11, 12, 13]:
		await ui_fuzz(s, 1500)
	print("\n%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
