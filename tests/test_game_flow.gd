extends SceneTree
## UI flow smoke test:  godot --headless -s tests/test_game_flow.gd -- --fresh

var fails := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok   ", msg)
	else:
		fails += 1
		print("FAIL: ", msg)

func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var g = scene.instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var E = FM.E
	var st: GameState = g.state
	var center := 4
	check(st.vase_count() == 1 and st.cells[center]["vase"], "fresh game: one vase in the centre")
	check(st.gold == FM.START_GOLD, "start gold")
	g._on_seed_pressed(E.FIRE)
	check(g.mode == g.Mode.PLANT, "seed selects plant mode")
	g._on_slot_pressed(center)
	check(st.type_at(center) == E.FIRE and st.gold == 0, "planted fire for 100 gold")
	check(g.mode == g.Mode.NONE, "left plant mode when broke")
	var before: float = st.cells[center]["growth"]
	g._on_slot_pressed(center)
	check(st.cells[center]["growth"] > before, "click waters the flower")
	st.cells[center]["growth"] = 1.0
	g._on_slot_pressed(center)
	check(st.gold > 0 and st.cells[center]["growth"] == 0.0, "harvest gives gold (%s)" % st.gold)
	for k in 5:
		await process_frame
	st.add_gold(5000)
	g._on_vase_pressed()
	check(g.mode == g.Mode.VASE, "vase mode")
	g._on_slot_pressed(1)
	check(st.cells[1]["vase"] and st.vase_count() == 2, "vase placed")
	g._on_upgrade_pressed("speed")
	g._on_upgrade_pressed("value")
	g._on_upgrade_pressed("can")
	check(st.upgrades["speed"] == 1 and st.upgrades["can"] == 1, "upgrades bought")
	check(is_equal_approx(st.can_seconds(), 1.25), "watering can 1.25s")
	g._on_seed_pressed(E.AIR)
	g._on_slot_pressed(1)
	check(st.type_at(1) == E.AIR, "air planted next to fire")
	g._on_slot_hovered(1)
	g._on_slot_unhovered(1)
	g._toggle_shovel()
	g._on_slot_pressed(1)
	check(st.type_at(1) == -1, "shovel removes flower")
	# events
	st.skills["ladybug"] = 1; st.skills["mana_storm"] = 1
	g._spawn_cloud(); g._spawn_ladybug()
	st.start_infestation()
	var pi := st.infest_random()
	check(pi == center, "pest lands on the only flower")
	g._on_slot_pressed(center)
	check(st.cells[center]["pest"] < 0.0, "pest squashed")
	st.activate_storm(); st.activate_ladybug()
	for k in 30:
		await process_frame
	# orders
	var o: Dictionary = st.orders[0]
	o["have"] = o["need"]
	var gold_before := st.gold
	g._on_deliver(0)
	check(st.gold > gold_before and st.orders[0]["cooldown"] > 0.0, "order delivered")
	# modals
	g.open_skill_tree(); await process_frame
	st.scrolls = 10
	g.open_modal._buy("animal_fire")
	check(st.has("animal_fire"), "skill bought from tree view")
	g.open_modal._buy("collect_fire")
	g.close_modal()
	g.open_encyclopedia(); await process_frame; g.close_modal()
	g.open_settings(); await process_frame; g.close_modal()
	st.end_infestation()
	st.cells[center]["growth"] = 1.0
	for k in 3:
		await process_frame
	check(st.cells[center]["growth"] < 1.0, "salamander auto-harvests fire")
	# fusion discovery + prestige
	st.add_gold(1.0e6)
	g._confirm_prestige(); await process_frame
	g._do_prestige()
	await process_frame
	check(st.prestige_count == 1 and st.grid_size == 4 and g.slots.size() == 16, "prestige rebuilt a 4x4 garden")
	st.scrolls += 5
	st.buy_skill("seed_lava")
	st.gold = 1e6
	for i in st.cells.size(): st.cells[i]["vase"] = true
	st.plant(0, E.FIRE); st.plant(1, E.EARTH)
	st.tick_fusions(FM.FUSION_SEED_SECONDS)
	await process_frame
	check(st.discovered[E.LAVA], "lava seed discovered after 30 min side by side")
	g.close_modal()
	check(st.plant(5, E.LAVA), "lava seed can be planted")
	for k in 10:
		await process_frame
	g._show_welcome_back({"seconds": 3600.0, "gold": 1234.0, "harvests": 3})
	await process_frame
	g.close_modal()
	print("\n%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
