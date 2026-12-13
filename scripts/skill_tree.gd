class_name SkillTreeView
extends Control
## Prestige skill tree (6.5): Alchemy, Zoology and Natural Events, bought with Magic Scrolls.

const CARD := Vector2(196, 128)
const ROW_GAP := 70.0
const COL_GAP := 26.0

var game
var state: GameState
var tabs: TabContainer
var scroll_label: Label
var cards := {}        # id -> {"button", "text", "icon", "branch"}
var canvases := {}     # branch -> LinesCanvas


class LinesCanvas extends Control:
	var view
	var branch := ""

	func _draw() -> void:
		for id in view.cards.keys():
			var c: Dictionary = view.cards[id]
			if c["branch"] != branch:
				continue
			var s: Dictionary = FM.SKILLS[id]
			for r in s.get("req", []):
				if not view.cards.has(r[0]):
					continue
				var a: Button = view.cards[r[0]]["button"]
				var b: Button = c["button"]
				var p0: Vector2 = a.position + Vector2(a.size.x / 2.0, a.size.y)
				var p1: Vector2 = b.position + Vector2(b.size.x / 2.0, 0)
				var ok: bool = view.state.level(r[0]) >= r[1]
				var col := Color("#5c9e3f") if ok else Color("#b9a891")
				var mid := (p0.y + p1.y) / 2.0
				draw_polyline(PackedVector2Array([p0, Vector2(p0.x, mid), Vector2(p1.x, mid), p1]), col, 5.0, true)


func setup(g) -> void:
	game = g
	state = g.state
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.06, 0.04, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var p := UIKit.panel(Color("#fbf1ff"), UIKit.PURPLE)
	p.position = Vector2(40, 30)
	p.size = Vector2(1520, 840)
	p.custom_minimum_size = p.size
	add_child(p)
	var v := UIKit.vbox(8)
	p.add_child(v)
	var head := UIKit.hbox(12)
	head.add_child(UIKit.title("Magic Skill Tree", 30, Color("#5a3f9e")))
	head.add_child(UIKit.spacer())
	head.add_child(UIKit.icon("res://assets/sprites/scroll.png", Vector2(36, 36)))
	scroll_label = UIKit.label("", 26, UIKit.PURPLE)
	head.add_child(scroll_label)
	head.add_child(UIKit.spacer())
	var close := UIKit.button("Back to the garden", Vector2(220, 46), 17)
	close.pressed.connect(func(): game.close_modal())
	head.add_child(close)
	v.add_child(head)
	v.add_child(UIKit.label("Magic Scrolls are earned by Prestige (cube root of gold earned in the run / %s) and by Pure Extraction. Skills are permanent." % FM.fmt(FM.PRESTIGE_GOLD), 14, UIKit.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER))
	tabs = TabContainer.new()
	tabs.custom_minimum_size = Vector2(1490, 700)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tabs)
	for branch in ["alchemy", "zoology", "events"]:
		tabs.add_child(_build_branch(branch))
	refresh()


func _build_branch(branch: String) -> Control:
	var info: Dictionary = FM.BRANCH_INFO[branch]
	var root := Control.new()
	root.name = info["name"]
	root.custom_minimum_size = Vector2(1460, 640)
	var desc := UIKit.label(info["desc"], 16, info["color"].darkened(0.3), HORIZONTAL_ALIGNMENT_CENTER)
	desc.position = Vector2(0, 6)
	desc.size = Vector2(1460, 24)
	root.add_child(desc)
	var canvas := LinesCanvas.new()
	canvas.view = self
	canvas.branch = branch
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(canvas)
	canvases[branch] = canvas
	var rows: Array = FM.SKILL_LAYOUT[branch]
	for r in rows.size():
		var row: Array = rows[r]
		var n := row.size()
		var total := n * CARD.x + (n - 1) * COL_GAP
		var x0 := (1460.0 - total) / 2.0
		for k in n:
			var id: String = row[k]
			if id == "":
				continue
			var b := _card(id, branch)
			b.position = Vector2(x0 + k * (CARD.x + COL_GAP), 50 + r * (CARD.y + ROW_GAP))
			root.add_child(b)
	return root


func _card(id: String, branch: String) -> Button:
	var s: Dictionary = FM.SKILLS[id]
	var b := UIKit.button("", CARD)
	b.size = CARD
	var v := UIKit.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.position = Vector2(8, 6)
	v.size = CARD - Vector2(16, 12)
	b.add_child(v)
	var top := UIKit.hbox(6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := UIKit.icon(FM.icon_path(s["icon"]), Vector2(44, 44))
	top.add_child(ic)
	var nm := UIKit.label(s["name"], 15, UIKit.WOOD_D)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(124, 0)
	top.add_child(nm)
	v.add_child(top)
	var r := UIKit.rich("", 14)
	v.add_child(r)
	b.pressed.connect(_buy.bind(id))
	b.mouse_entered.connect(_tip.bind(id))
	b.mouse_exited.connect(func(): game._hide_tip())
	cards[id] = {"button": b, "text": r, "icon": ic, "branch": branch}
	return b


func refresh() -> void:
	scroll_label.text = "%d Magic Scrolls" % state.scrolls
	for id in cards.keys():
		var c: Dictionary = cards[id]
		var s: Dictionary = FM.SKILLS[id]
		var b: Button = c["button"]
		var r: RichTextLabel = c["text"]
		var lv := state.level(id)
		var mx: int = s["max"]
		var unlocked := state.skill_unlocked(id)
		var cost := state.skill_cost(id)
		var lvl_txt := "Lv %d/%d" % [lv, mx] if mx > 1 else ("Owned" if lv > 0 else "Single level")
		var bg := Color("#f7d9a8")
		var border := UIKit.WOOD
		if lv >= mx:
			r.text = "[color=#3f7a2a][b]%s[/b][/color]\n[color=#3f7a2a]MAXED[/color]" % lvl_txt
			bg = Color("#dff2cf"); border = UIKit.GREEN
		elif not unlocked:
			r.text = "[color=#8a7a6a]%s\nLocked[/color]" % lvl_txt
			bg = Color("#e6ddd0"); border = Color("#b9a891")
		else:
			var col := "#5a3f9e" if state.scrolls >= cost else "#c0504d"
			r.text = "%s\n[color=%s][b]%d scroll%s[/b][/color]" % [lvl_txt, col, cost, "" if cost == 1 else "s"]
			if state.scrolls >= cost:
				bg = Color("#fff1c2"); border = UIKit.GOLD
		(c["icon"] as TextureRect).modulate = Color.WHITE if unlocked or lv > 0 else Color(0.4, 0.35, 0.35, 0.8)
		var st := UIKit.box(bg, border, 3, 12)
		b.add_theme_stylebox_override("normal", st)
		var hs := UIKit.box(bg.lightened(0.25), border, 3, 12)
		b.add_theme_stylebox_override("hover", hs)
	for k in canvases.keys():
		canvases[k].queue_redraw()


func _buy(id: String) -> void:
	if state.buy_skill(id):
		Sfx.play("prestige", 0.05, 0.8)
		var b: Button = cards[id]["button"]
		b.pivot_offset = b.size / 2.0
		var tw := create_tween()
		tw.tween_property(b, "scale", Vector2(1.08, 1.08), 0.08)
		tw.tween_property(b, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
		game.save()
	else:
		Sfx.play("error")
	refresh()
	_tip(id)


func _tip(id: String) -> void:
	var s: Dictionary = FM.SKILLS[id]
	var lv := state.level(id)
	var t := "[b]%s[/b]  [color=#c9b8ff](%s)[/color]\n%s" % [s["name"], FM.BRANCH_INFO[s["branch"]]["name"], s["desc"]]
	if s["max"] > 1:
		var costs: PackedStringArray = []
		for c in s["costs"]:
			costs.append(str(c))
		t += "\n\nLevel %d/%d  -  costs per level: %s" % [lv, s["max"], " / ".join(costs)]
	var reqs: Array = []
	for r in s.get("req", []):
		var ok: bool = state.level(r[0]) >= r[1]
		reqs.append("[color=%s]%s[/color]" % ["#8fe36a" if ok else "#ff8b8b", FM.SKILLS[r[0]]["name"]])
	if s.has("req_any"):
		reqs.append("[color=%s]any Fusion Seed[/color]" % ("#8fe36a" if state.skill_unlocked(id) else "#ff8b8b"))
	if not reqs.is_empty():
		t += "\nRequires: " + ", ".join(reqs)
	if s.has("fusion") and lv > 0:
		var f: int = s["fusion"]
		if state.discovered[f]:
			t += "\n[color=#8fe36a]Seed obtained - buy it in the Seed Shop![/color]"
		else:
			t += "\nProgress this run: %s / 30m" % FM.fmt_time(state.fusion_progress[f])
	game.tip_text.text = t
	game.tooltip.visible = true
	game.tooltip.reset_size()
