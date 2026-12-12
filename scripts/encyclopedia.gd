class_name EncyclopediaView
extends Control
## "Enciclopédia da Flora Mágica" (6.3.2): discovered flowers with their stats, silhouettes for the rest.

var game
var state: GameState


func setup(g) -> void:
	game = g
	state = g.state
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.06, 0.04, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var p := UIKit.panel(Color("#f6fbef"), UIKit.GREEN)
	p.position = Vector2(60, 30)
	p.size = Vector2(1480, 840)
	p.custom_minimum_size = p.size
	add_child(p)
	var v := UIKit.vbox(10)
	p.add_child(v)
	var head := UIKit.hbox(12)
	head.add_child(UIKit.title("Encyclopedia of Magical Flora", 30, Color("#3f7a2a")))
	head.add_child(UIKit.spacer())
	var found := 0
	for t in FM.ALL:
		if _known(t):
			found += 1
	head.add_child(UIKit.label("Discovered %d / %d" % [found, FM.ALL.size()], 22, UIKit.GREEN.darkened(0.3)))
	head.add_child(UIKit.spacer())
	var close := UIKit.button("Close", Vector2(160, 46), 17)
	close.pressed.connect(func(): game.close_modal())
	head.add_child(close)
	v.add_child(head)
	var line := "How many flowers could there be? Plant every element and unlock fusions in the Alchemy branch to fill these pages."
	if found == FM.ALL.size():
		line = "Every page is filled! The whole Kingdom talks about your garden."
	v.add_child(UIKit.label(line, 15, UIKit.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	v.add_child(grid)
	var max_gold := 1.0
	for t in FM.ALL:
		max_gold = maxf(max_gold, state.gold_by_type[t])
	for t in FM.ALL:
		grid.add_child(_card(t, max_gold))


func _known(t: int) -> bool:
	return state.ever_planted[t] > 0 or (FM.is_fusion(t) and state.discovered[t])


func _card(t: int, max_gold: float) -> PanelContainer:
	var d: Dictionary = FM.FLOWERS[t]
	var known := _known(t)
	var p := UIKit.panel(Color("#fffdf5") if known else Color("#ece6da"), d["color"].darkened(0.2) if known else Color("#b9a891"))
	p.custom_minimum_size = Vector2(274, 340)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := UIKit.vbox(4)
	p.add_child(v)
	var ic := UIKit.icon(FM.sprite_path(t, 3), Vector2(140, 140))
	if not known:
		ic.modulate = Color(0.12, 0.08, 0.1, 0.85)
	v.add_child(ic)
	if known:
		v.add_child(UIKit.title("%s Flower" % d["name"], 19, d["color"].darkened(0.3)))
		var tag := "Fusion: %s + %s" % [FM.fname(d["parts"][0]), FM.fname(d["parts"][1])] if FM.is_fusion(t) else "Basic element"
		v.add_child(UIKit.label(tag, 13, UIKit.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER))
		var r := UIKit.rich("[center]Value [b]%d[/b]  |  [b]%ds[/b]  |  Quality [b]%d%%[/b]\nCultivated: [b]%d[/b]   Essences: [b]%d[/b]\nGold earned: [color=#a06a00][b]%s[/b][/color][/center]" % [
			d["value"], d["time"], d["quality"], state.ever_planted[t], state.essences_harvested[t], FM.fmt(state.gold_by_type[t])], 14)
		v.add_child(r)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		bar.max_value = 1.0
		bar.value = state.gold_by_type[t] / max_gold
		var fill := UIKit.box(d["color"], Color(0, 0, 0, 0), 0, 5, false)
		fill.set_content_margin_all(0)
		bar.add_theme_stylebox_override("fill", fill)
		v.add_child(bar)
		var fl := UIKit.label(FM.FLAVOR[t], 13, UIKit.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fl.custom_minimum_size = Vector2(250, 0)
		v.add_child(fl)
		p.mouse_entered.connect(func():
			game.tip_text.text = "[b]%s Flower - aura[/b]\n%s" % [d["name"], FM.AURA_TEXT[t]]
			game.tooltip.visible = true
			game.tooltip.reset_size())
		p.mouse_exited.connect(func(): game._hide_tip())
	else:
		v.add_child(UIKit.title("? ? ?", 22, Color("#8a7a6a")))
		var hint := "Plant one to record it." if not FM.is_fusion(t) else "A fusion of two elements... maybe the Alchemy branch knows more."
		var l := UIKit.label(hint, 14, Color("#8a7a6a"), HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(250, 0)
		v.add_child(l)
	return p
