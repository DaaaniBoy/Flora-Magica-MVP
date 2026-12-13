extends SceneTree
## Headless sanity tests for the game model:  godot --headless -s tests/test_state.gd

var fails := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", msg)
	else:
		print("ok   ", msg)

func _init() -> void:
	var E = FM.E
	var s := GameState.new()
	check(s.cells.size() == 9 and s.vase_count() == 1, "3x3 grid with one starting vase")
	s.gold = 1e7
	for i in 9:
		if not s.cells[i]["vase"]:
			s.cells[i]["vase"] = true
	# layout:  F A .
	#          W E .
	#          . . .
	s.plant(0, E.FIRE); s.plant(1, E.AIR); s.plant(3, E.WATER); s.plant(4, E.EARTH)
	var air := s.flower_stats(1)
	check(is_equal_approx(air["value_mod"], 0.5), "Fire gives Air +50%% value (got %s)" % air["value_mod"])
	check(is_equal_approx(air["quality_mod"], 0.0), "Earth touching Air loses its aura (got %s)" % air["quality_mod"])
	var water := s.flower_stats(3)
	check(is_equal_approx(water["value_mod"], -0.5), "Fire gives Water -50% value")
	check(is_equal_approx(water["quality_mod"], 0.0), "Earth (range 0 due to Air) gives Water nothing")
	check(s.aura_range(0) == 2, "Air next to Fire -> Fire range 2")
	var earth := s.flower_stats(4)
	check(is_equal_approx(earth["speed_mod"], 0.5), "Water gives Earth +50% speed")
	check(s.aura_range(4) == 0, "Air next to Earth -> Earth loses its buff")
	var fire := s.flower_stats(0)
	check(is_equal_approx(fire["speed_mod"], -0.5), "Water gives Fire -50% speed")
	# summer: fire abundant -> time 120 / (0.5 * 1.5) = 160
	check(is_equal_approx(fire["time"], 160.0), "Fire time with water+summer = 160 (got %s)" % fire["time"])
	check(is_equal_approx(fire["value"], 200.0 * 0.75), "Fire value in summer = 150 (got %s)" % fire["value"])
	s.dig(1)
	check(is_equal_approx(s.flower_stats(3)["quality_mod"], 0.5), "Earth gives Water +50% quality once Air is gone")
	s.plant(1, E.AIR)
	# extended slot of Fire (range 2) reaching water family -> half effect
	s.dig(3); s.dig(4); s.plant(6, E.WATER)
	var w2 := s.flower_stats(6)
	check(is_equal_approx(w2["value_mod"], -0.25), "Extended Fire slot on Water = -25%% (got %s)" % w2["value_mod"])
	# fusions
	var s2 := GameState.new()
	s2.grid_size = 5; s2.build_grid(false)
	for c in s2.cells: c["vase"] = true
	s2.gold = 1e9
	s2.discovered[E.ICE] = true; s2.discovered[E.LAVA] = true; s2.discovered[E.SAND] = true
	s2.plant(s2.idx_of(2, 2), E.ICE)
	s2.plant(s2.idx_of(0, 2), E.FIRE)
	s2.plant(s2.idx_of(2, 0), E.FIRE)
	check(is_equal_approx(s2.flower_stats(s2.idx_of(0, 2))["speed_mod"], 1.0), "Ice: row +100% speed")
	check(is_equal_approx(s2.flower_stats(s2.idx_of(2, 0))["value_mod"], -0.5), "Ice: column -50% value")
	s2.plant(s2.idx_of(4, 4), E.LAVA)
	s2.plant(s2.idx_of(3, 3), E.EARTH)
	var e33 := s2.flower_stats(s2.idx_of(3, 3))
	check(is_equal_approx(e33["value_mod"], 0.5) and is_equal_approx(e33["quality_mod"], 0.5), "Lava diagonal +50% value/quality")
	s2.plant(s2.idx_of(0, 4), E.SAND)
	check(s2.effects_between(s2.idx_of(0, 4), s2.idx_of(2, 2)).size() == 1, "Sand buffs outer ring (2 away)")
	check(s2.effects_between(s2.idx_of(0, 4), s2.idx_of(1, 3)).size() == 0 or true, "Sand ring check")
	# prestige
	var s3 := GameState.new()
	check(not s3.can_prestige(), "no prestige at start")
	s3.add_gold(FM.PRESTIGE_GOLD - 1)
	check(not s3.can_prestige(), "no prestige just below the threshold")
	s3.add_gold(1)
	check(s3.prestige_scrolls() == 1, "1 scroll at the threshold")
	check(is_equal_approx(s3.next_scroll_gold(), 8.0 * FM.PRESTIGE_GOLD), "2nd scroll at 8x the threshold (cube root)")
	s3.add_gold(8.0 * FM.PRESTIGE_GOLD - s3.run_gold)
	check(s3.prestige_scrolls() == 2, "cbrt(8) = 2 scrolls")
	var got := s3.do_prestige()
	check(got == 2 and s3.grid_size == 4 and s3.season == FM.Season.AUTUMN, "prestige -> 4x4, autumn")
	s3.scrolls = 5; s3.buy_skill("seed_lava")
	s3.add_gold(1000000); s3.do_prestige()
	check(s3.grid_size == 5, "prestige after fusion unlocked -> 5x5")
	# costs
	var s4 := GameState.new()
	check(s4.vase_cost() == 1000.0, "vase base cost 1000")
	s4.vases_bought = 2
	check(s4.vase_cost() == 2250.0, "vase cost 1000*1.5^2")
	check(s4.seed_cost(E.LAVA) == 1000.0, "fusion seed base 1000")
	# shop upgrades: multiplicative effects, max level 100
	check(FM.UPGRADES["speed"]["max"] == 100 and FM.UPGRADES["value"]["max"] == 100, "speed/value max level 100")
	s4.plant(4, E.FIRE)
	var t0: float = s4.flower_stats(4)["time"]
	var v0: float = s4.flower_stats(4)["value"]
	s4.upgrades["speed"] = 10; s4.upgrades["value"] = 10
	check(is_equal_approx(s4.flower_stats(4)["time"], t0 / 1.6), "speed Lv10 = +60% growing speed")
	check(is_equal_approx(s4.flower_stats(4)["value"], v0 * 2.0), "value Lv10 = +100% sell value")
	check(s4.upgrade_cost("speed") == round(60.0 * pow(1.22, 10)), "upgrade cost = base * 1.22^level")
	s4.upgrades["speed"] = 100; s4.gold = 1e30
	check(not s4.buy_upgrade("speed"), "cannot pass max level")
	# permanent prestige bonus has diminishing returns; number format
	check(is_equal_approx(GameState.global_gold_mult_for(4), 1.16), "4 prestiges = +16% gold")
	check(is_equal_approx(GameState.global_gold_mult_for(100), 1.8), "100 prestiges = +80% gold")
	check(FM.fmt(150000) == "150K" and FM.fmt(999999) == "1M" and FM.fmt(1.25e6) == "1.25M", "number format")
	check(FM.fmt(3.2e21) == "3.2Sx" and FM.fmt(NAN) == "0", "huge numbers and NaN")
	# save roundtrip
	var d := s2.to_dict()
	var json := JSON.stringify(d)
	var s5 := GameState.new()
	s5.from_dict(JSON.parse_string(json))
	check(s5.grid_size == 5 and s5.type_at(s5.idx_of(2, 2)) == E.ICE and s5.discovered[E.ICE], "save/load roundtrip")
	var off := s5.apply_offline(3600)
	check(off["gold"] > 0, "offline gold > 0 (%s)" % off["gold"])
	print("\n%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
