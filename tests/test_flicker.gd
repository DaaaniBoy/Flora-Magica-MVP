extends SceneTree
## Flicker check:  godot --headless -s tests/test_flicker.gd -- --fresh --dark
##
## Plays for a few hundred frames and, right before each frame is drawn, looks for things
## that make the UI blink: a light-palette colour still showing in the dark theme, a
## stylebox not yet converted, or HUD nodes being torn down and rebuilt while nothing changed.

var fails := 0
var bad_frames := 0
var examples: Array[String] = []
var g: Node
var pal: Node
var hud_nodes: Dictionary = {}
var rebuilt := 0
var frame := 0
var inspected := 0


func _probe_script() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node\nfunc _process(_d):\n\tget_meta(\"cb\").call()\n"
	s.reload()
	return s


func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok   ", msg)
	else:
		fails += 1
		print("FAIL: ", msg)


func _initialize() -> void:
	pal = root.get_node("Palette")
	var scene: PackedScene = load("res://scenes/main.tscn")
	g = scene.instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	# a node that runs last in every frame, i.e. what the frame will draw
	var probe := Node.new()
	probe.process_priority = 1_000_000
	probe.set_script(_probe_script())
	probe.set_meta("cb", _inspect)
	root.add_child(probe)
	var st: GameState = g.state
	st.add_gold(1e6)
	st.skills["seed_lava"] = 1
	st.skills["ladybug"] = 1; st.skills["mana_storm"] = 1
	for k in 400:
		frame = k
		match k % 40:
			3: g._on_seed_pressed(FM.E.FIRE)
			5: g._on_slot_pressed(4)
			8: g._on_seed_pressed(FM.E.EARTH)
			10: g._on_slot_pressed(3)
			12: g._on_slot_hovered(4)
			25: g._on_slot_unhovered(4)
			30: g._on_upgrade_pressed("speed")
			33: st.cells[4]["growth"] = 1.0
			35: g._on_slot_pressed(4)
		if k == 100: st.start_infestation()
		if k == 200: g._spawn_ladybug()
		await process_frame
	probe.queue_free()
	check(inspected > 300, "probe ran every frame (%d)" % inspected)
	if pal.dark:
		check(bad_frames == 0, "no light colour reaches the screen in the dark theme (%d bad frames)" % bad_frames)
		for e in examples:
			print("     ", e)
	check(rebuilt == 0, "HUD lines are not rebuilt while unchanged (%d rebuilds)" % rebuilt)
	print("%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)


func _inspect() -> void:
	inspected += 1
	# rebuilt rows: count new children under the fusion/yield boxes after the first frames
	for box in [g.fusion_box, g.yield_box]:
		for c in box.get_children():
			if not hud_nodes.has(c.get_instance_id()):
				hud_nodes[c.get_instance_id()] = frame
				if frame > 60 and box == g.fusion_box:
					rebuilt += 1
	if pal.dark:
		var bad := _scan(g)
		if bad != "":
			bad_frames += 1
			if examples.size() < 6:
				examples.append("frame %d: %s" % [frame, bad])


func _scan(n: Node) -> String:
	if n.has_meta("palette_skip"):
		return ""
	if n is Control:
		var c := n as Control
		for nm: String in pal.COLOR_NAMES:
			if c.has_theme_color_override(nm):
				var key := "pc_" + nm
				if not c.has_meta(key) or c.get_theme_color(nm) != c.get_meta(key):
					return "%s %s=%s" % [c.get_path(), nm, c.get_theme_color(nm).to_html(false)]
		for nm: String in pal.BOX_NAMES:
			if c.has_theme_stylebox_override(nm):
				var sb := c.get_theme_stylebox(nm)
				if sb is StyleBoxFlat and not sb.has_meta("palette_done"):
					return "%s stylebox %s" % [c.get_path(), nm]
		if c is RichTextLabel and (c as RichTextLabel).text != str(c.get_meta("pc_text", "")):
			return "%s text not converted" % c.get_path()
	for ch in n.get_children():
		var r := _scan(ch)
		if r != "":
			return r
	return ""
