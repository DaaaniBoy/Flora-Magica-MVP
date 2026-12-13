extends Control
## Main controller: builds the whole UI, routes input to the GameState model and
## presents feedback (floating texts, events, creatures, tooltips, modals).

const E = FM.E
enum Mode { NONE, PLANT, VASE, SHOVEL }

const GARDEN_POS := Vector2(470, 96)
const GARDEN_SIZE := 620.0

var state: GameState
var mode := Mode.NONE
var selected_seed := -1
var demo := false
var no_save := false
var shot_path := ""
var shot_overlay := ""
## Survives the scene reload done when the theme changes, so Settings reopens.
static var _reopen_settings := false

# --- nodes ---------------------------------------------------------------------------------
var garden_panel: PanelContainer
var grid_holder: Control
var slots: Array = []
var fx_layer: Control
var modal_layer: Control
var tooltip: PanelContainer
var tip_text: RichTextLabel
var toast_box: VBoxContainer

var gold_label: Label
var income_label: Label
var scroll_label: Label
var season_label: RichTextLabel
var kingdom_label: Label
var skill_btn: Button
var seed_cards := {}
var shovel_btn: Button
var upgrade_cards := {}
var vase_btn: Button
var prestige_btn: Button
var prestige_info: RichTextLabel
var prestige_bar: ProgressBar
var order_cards: Array = []
var buff_label: RichTextLabel
var hint_label: RichTextLabel
var fusion_box: VBoxContainer
var yield_box: VBoxContainer
var _yield_sig := ""
var _fusion_sig: Array = []
var mage: TextureRect
var creatures := {}
var creature_busy := {}

# --- runtime -------------------------------------------------------------------------------
var hover_idx := -1
var hover_ui := ""
var displayed_gold := 0.0
var autosave_clock := 0.0
var fusion_clock := 0.0
var pest_clock := 0.0
var hud_clock := 0.0
var rain_clock := 0.0
var mage_clock := 0.0
var open_modal: Control = null
var _pending_offline := {}


func _ready() -> void:
	theme = UIKit.make_theme()
	Palette.register_root(self)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	state = GameState.new()
	_parse_args()
	if demo:
		_setup_demo()
	elif not no_save:
		var data := SaveManager.load_data()
		if not data.is_empty():
			state.from_dict(data)
			var away := Time.get_unix_time_from_system() - float(data.get("saved_at", Time.get_unix_time_from_system()))
			_pending_offline = state.apply_offline(away)
	state.harvested.connect(_on_harvested)
	state.scroll_dropped.connect(_on_scroll_dropped)
	state.fusion_discovered.connect(_on_fusion_discovered)
	state.toast.connect(func(t, c): show_toast(t, c))
	state.board_changed.connect(_on_board_changed)

	_build_background()
	_build_garden()
	_build_topbar()
	_build_left()
	_build_right()
	_build_bottom()
	fx_layer = Control.new()
	fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.set_meta("palette_skip", true)
	add_child(fx_layer)
	_build_creatures()
	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(modal_layer)
	_build_tooltip()
	toast_box = UIKit.vbox(6)
	toast_box.position = Vector2(500, 96)
	toast_box.size = Vector2(600, 10)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_box)

	displayed_gold = state.gold
	for k in SaveManager.pending_settings:
		if state.settings.has(k):
			state.settings[k] = float(SaveManager.pending_settings[k])
	SaveManager.pending_settings = {}
	Sfx.set_volumes(state.settings["music"], state.settings["sfx"], state.settings["ambience"])
	Sfx.start_background()
	_update_hud()
	_refresh_highlights()
	if not _pending_offline.is_empty() and _pending_offline.get("gold", 0.0) > 0.0:
		_show_welcome_back(_pending_offline)
	if shot_path != "":
		_screenshot_later()
	elif _reopen_settings:
		_reopen_settings = false
		open_settings()


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--demo":
			demo = true
		elif a == "--fresh":
			no_save = true
		elif a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--overlay="):
			shot_overlay = a.substr(10)


# =============================================================================================
# BUILD UI
# =============================================================================================
func _build_background() -> void:
	var bg := UIKit.icon("res://assets/sprites/background.png", Vector2(1600, 900))
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = Vector2(1600, 900)
	bg.set_meta("palette_night", true)
	add_child(bg)


func _build_garden() -> void:
	garden_panel = PanelContainer.new()
	var st := UIKit.box(Color("#6b4a2f"), Color("#4a2e1e"), 5, 18)
	st.set_content_margin_all(12)
	garden_panel.add_theme_stylebox_override("panel", st)
	garden_panel.position = GARDEN_POS - Vector2(12, 12)
	garden_panel.size = Vector2(GARDEN_SIZE + 24, GARDEN_SIZE + 24)
	garden_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	garden_panel.set_meta("palette_skip", true)
	add_child(garden_panel)
	grid_holder = Control.new()
	grid_holder.position = GARDEN_POS
	grid_holder.size = Vector2(GARDEN_SIZE, GARDEN_SIZE)
	grid_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_holder.set_meta("palette_skip", true)
	add_child(grid_holder)
	_rebuild_grid()
	mage = UIKit.icon("res://assets/sprites/mage_0.png", Vector2(120, 160))
	mage.position = Vector2(GARDEN_POS.x - 118, GARDEN_POS.y + GARDEN_SIZE - 150)
	mage.size = Vector2(120, 160)
	mage.pivot_offset = Vector2(60, 160)
	add_child(mage)


func _rebuild_grid() -> void:
	for s in slots:
		s.queue_free()
	slots.clear()
	var n := state.grid_size
	var gap := 8.0
	var s := (GARDEN_SIZE - gap * (n - 1)) / n
	for i in n * n:
		var slot := GardenSlot.new()
		grid_holder.add_child(slot)
		slot.setup(i, s)
		var p := state.xy(i)
		slot.position = Vector2(p.x * (s + gap), p.y * (s + gap))
		slot.pressed.connect(_on_slot_pressed)
		slot.hovered.connect(_on_slot_hovered)
		slot.unhovered.connect(_on_slot_unhovered)
		slots.append(slot)


func _build_topbar() -> void:
	var bar := UIKit.panel()
	bar.position = Vector2(16, 10)
	bar.size = Vector2(1568, 72)
	bar.custom_minimum_size = Vector2(1568, 72)
	add_child(bar)
	var h := UIKit.hbox(14)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	bar.add_child(h)
	var logo := UIKit.title("Flora Mágica", 28, Color("#7a3fa0"))
	logo.custom_minimum_size = Vector2(200, 0)
	h.add_child(logo)
	h.add_child(UIKit.icon("res://assets/sprites/coin.png", Vector2(36, 36)))
	var gv := UIKit.vbox(0)
	gold_label = UIKit.label("0", 26, Color("#a06a00"))
	income_label = UIKit.label("", 13, UIKit.INK_SOFT)
	gv.add_child(gold_label)
	gv.add_child(income_label)
	gv.custom_minimum_size = Vector2(190, 0)
	h.add_child(gv)
	h.add_child(UIKit.icon("res://assets/sprites/scroll.png", Vector2(34, 34)))
	scroll_label = UIKit.label("0", 26, UIKit.PURPLE)
	scroll_label.custom_minimum_size = Vector2(60, 0)
	h.add_child(scroll_label)
	var sv := UIKit.vbox(0)
	season_label = UIKit.rich("", 17)
	season_label.custom_minimum_size = Vector2(380, 0)
	season_label.mouse_filter = Control.MOUSE_FILTER_PASS
	season_label.mouse_entered.connect(func(): _show_ui_tip("season"))
	season_label.mouse_exited.connect(_hide_tip)
	kingdom_label = UIKit.label("", 13, UIKit.INK_SOFT)
	sv.add_child(season_label)
	sv.add_child(kingdom_label)
	h.add_child(sv)
	h.add_child(UIKit.spacer())
	var ency := UIKit.button("Encyclopedia", Vector2(150, 48), 17)
	ency.pressed.connect(func(): Sfx.play("click"); open_encyclopedia())
	h.add_child(ency)
	skill_btn = UIKit.button("Skill Tree", Vector2(150, 48), 17)
	skill_btn.pressed.connect(func(): Sfx.play("click"); open_skill_tree())
	h.add_child(skill_btn)
	var gear := UIKit.button("Settings", Vector2(110, 48), 17)
	gear.pressed.connect(func(): Sfx.play("click"); open_settings())
	h.add_child(gear)


func _build_left() -> void:
	var p := UIKit.panel()
	p.position = Vector2(16, 96)
	p.size = Vector2(318, 790)
	p.custom_minimum_size = Vector2(318, 790)
	add_child(p)
	var v := UIKit.vbox(6)
	p.add_child(v)
	v.add_child(UIKit.title("Seed Shop"))
	var sub := UIKit.label("Pick a seed, then click an empty vase.", 13, UIKit.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(sub)
	var basic := GridContainer.new()
	basic.columns = 2
	basic.add_theme_constant_override("h_separation", 6)
	basic.add_theme_constant_override("v_separation", 6)
	v.add_child(basic)
	for t in FM.BASIC:
		basic.add_child(_seed_card(t))
	v.add_child(UIKit.label("Fusion seeds", 15, UIKit.WOOD_D, HORIZONTAL_ALIGNMENT_CENTER))
	var fus := GridContainer.new()
	fus.columns = 2
	fus.add_theme_constant_override("h_separation", 6)
	fus.add_theme_constant_override("v_separation", 6)
	v.add_child(fus)
	for t in FM.FUSIONS:
		fus.add_child(_seed_card(t))
	fusion_box = UIKit.vbox(2)
	v.add_child(fusion_box)
	shovel_btn = UIKit.button("  Shovel (remove a flower)", Vector2(0, 42))
	shovel_btn.icon = UIKit.tex("res://assets/sprites/shovel.png")
	shovel_btn.expand_icon = false
	shovel_btn.pressed.connect(_toggle_shovel)
	v.add_child(shovel_btn)
	v.add_child(UIKit.label("This run's harvest", 15, UIKit.WOOD_D, HORIZONTAL_ALIGNMENT_CENTER))
	yield_box = UIKit.vbox(3)
	v.add_child(yield_box)


func _seed_card(t: int) -> Button:
	var b := UIKit.button("", Vector2(146, 64))
	b.toggle_mode = false
	var h := UIKit.hbox(4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.position = Vector2(6, 4)
	h.size = Vector2(136, 56)
	b.add_child(h)
	var ic := UIKit.icon(FM.seed_path(t), Vector2(44, 44))
	h.add_child(ic)
	var tv := UIKit.vbox(0)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := UIKit.label(FM.fname(t), 16, FM.FLOWERS[t]["color"].darkened(0.25))
	var cost := UIKit.label("", 13, UIKit.INK)
	tv.add_child(nm)
	tv.add_child(cost)
	h.add_child(tv)
	b.pressed.connect(_on_seed_pressed.bind(t))
	b.mouse_entered.connect(func(): _show_ui_tip("seed:%d" % t))
	b.mouse_exited.connect(_hide_tip)
	seed_cards[t] = {"button": b, "cost": cost, "icon": ic, "name": nm}
	return b


func _build_right() -> void:
	var p := UIKit.panel()
	p.position = Vector2(1130, 96)
	p.size = Vector2(454, 790)
	p.custom_minimum_size = Vector2(454, 790)
	add_child(p)
	var v := UIKit.vbox(4)
	p.add_child(v)
	v.add_child(UIKit.title("Cultivation Upgrades", 20))
	vase_btn = _upgrade_button("vase", "res://Sprites/emptyvasef1.png")
	v.add_child(vase_btn)
	for id in ["speed", "value", "can"]:
		var icon_path: String = {"speed": "res://assets/sprites/drop.png", "value": "res://assets/sprites/coin.png", "can": "res://assets/sprites/can.png"}[id]
		v.add_child(_upgrade_button(id, icon_path))
	# prestige
	var pp := UIKit.panel(Color("#efe4ff"), UIKit.PURPLE)
	var pv := UIKit.vbox(4)
	pp.add_child(pv)
	pv.add_child(UIKit.title("Prestige - New Kingdom", 18, Color("#5a3f9e")))
	prestige_info = UIKit.rich("", 14)
	pv.add_child(prestige_info)
	prestige_bar = ProgressBar.new()
	prestige_bar.show_percentage = false
	prestige_bar.custom_minimum_size = Vector2(0, 12)
	prestige_bar.max_value = 1.0
	var fill := UIKit.box(UIKit.PURPLE, Color(0, 0, 0, 0), 0, 6, false)
	fill.set_content_margin_all(0)
	prestige_bar.add_theme_stylebox_override("fill", fill)
	pv.add_child(prestige_bar)
	prestige_btn = UIKit.button("Prestige", Vector2(0, 38))
	prestige_btn.pressed.connect(_confirm_prestige)
	pv.add_child(prestige_btn)
	v.add_child(pp)
	# NPC orders
	v.add_child(UIKit.title("Kingdom Orders", 18))
	for k in FM.ORDER_SLOTS:
		v.add_child(_order_card(k))


func _upgrade_button(id: String, icon_path: String) -> Button:
	var b := UIKit.button("", Vector2(0, 62))
	var h := UIKit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.position = Vector2(8, 4)
	h.size = Vector2(420, 54)
	b.add_child(h)
	h.add_child(UIKit.icon(icon_path, Vector2(44, 44)))
	var r := UIKit.rich("", 14)
	r.custom_minimum_size = Vector2(360, 0)
	h.add_child(r)
	upgrade_cards[id] = {"button": b, "text": r}
	if id == "vase":
		b.pressed.connect(_on_vase_pressed)
	else:
		b.pressed.connect(_on_upgrade_pressed.bind(id))
	b.mouse_entered.connect(func(): _show_ui_tip("upgrade:" + id))
	b.mouse_exited.connect(_hide_tip)
	return b


func _order_card(k: int) -> PanelContainer:
	var p := UIKit.panel(Color("#fffaf0"), Color("#c49a6c"))
	var h := UIKit.hbox(8)
	p.add_child(h)
	var ic := UIKit.icon("res://Sprites/fireseed.png", Vector2(46, 46))
	h.add_child(ic)
	var r := UIKit.rich("", 13)
	r.custom_minimum_size = Vector2(250, 0)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(r)
	var bv := UIKit.vbox(4)
	var deliver := UIKit.button("Deliver", Vector2(86, 34), 14)
	deliver.pressed.connect(_on_deliver.bind(k))
	var skip := UIKit.button("Decline", Vector2(86, 24), 12)
	skip.pressed.connect(func(): Sfx.play("click"); state.skip_order(k); _update_hud())
	bv.add_child(deliver)
	bv.add_child(skip)
	h.add_child(bv)
	# the customer's quote lives in the tooltip, so every card is the same height
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.mouse_entered.connect(func(): _show_ui_tip("order:%d" % k))
	p.mouse_exited.connect(_hide_tip)
	order_cards.append({"panel": p, "icon": ic, "text": r, "deliver": deliver, "skip": skip})
	return p


func _build_bottom() -> void:
	var p := UIKit.panel(Color(1, 0.96, 0.88, 0.94))
	p.position = Vector2(350, 752)
	p.size = Vector2(764, 96)
	p.custom_minimum_size = Vector2(764, 96)
	add_child(p)
	var v := UIKit.vbox(4)
	p.add_child(v)
	buff_label = UIKit.rich("", 15)
	v.add_child(buff_label)
	hint_label = UIKit.rich("", 15)
	v.add_child(hint_label)


func _build_tooltip() -> void:
	tooltip = PanelContainer.new()
	tooltip.add_theme_stylebox_override("panel", UIKit.box(Color("#3b2a20"), Color("#ffcc4d"), 2, 10))
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip.visible = false
	tooltip.z_index = 100
	tip_text = UIKit.rich("", 15)
	tip_text.custom_minimum_size = Vector2(330, 0)
	tip_text.add_theme_color_override("default_color", Color("#fff4e0"))
	tooltip.add_child(tip_text)
	tooltip.set_meta("palette_skip", true)
	add_child(tooltip)


func _build_creatures() -> void:
	for el in FM.BASIC:
		var c := UIKit.icon("res://assets/sprites/%s.png" % FM.CREATURES[el]["sprite"], Vector2(64, 64))
		c.size = Vector2(64, 64)
		c.pivot_offset = Vector2(32, 64)
		c.position = _creature_home(el)
		c.visible = false
		fx_layer.add_child(c)
		creatures[el] = c
		creature_busy[el] = false
	_sync_creatures()


func _creature_home(el: int) -> Vector2:
	var k := FM.BASIC.find(el)
	return Vector2(GARDEN_POS.x - 112 + k * 0, GARDEN_POS.y + 20 + k * 120)


func _sync_creatures() -> void:
	for el in FM.BASIC:
		var owned := state.has(FM.CREATURES[el]["skill"])
		var c: TextureRect = creatures[el]
		if owned and not c.visible:
			c.visible = true
			c.position = _creature_home(el)
		elif not owned:
			c.visible = false


# =============================================================================================
# FRAME LOOP
# =============================================================================================
func _process(delta: float) -> void:
	if Input.is_action_just_pressed("cheat_gold") and OS.is_debug_build():
		state.add_gold(50000); show_toast("[debug] +50K gold", UIKit.GOLD)
	if Input.is_action_just_pressed("cheat_gold_big") and OS.is_debug_build():
		state.add_gold(500000); state.scrolls += 5; show_toast("[debug] +500K gold, +5 scrolls", UIKit.GOLD)

	state.tick(delta)
	fusion_clock += delta
	if fusion_clock >= 1.0:
		state.tick_fusions(fusion_clock)
		fusion_clock = 0.0
	_tick_events(delta)

	for i in slots.size():
		var c: Dictionary = state.cells[i]
		var left := 0.0
		if c["type"] >= 0:
			left = (1.0 - c["growth"]) * state.stats(i)["time"]
		slots[i].refresh(c, left)

	displayed_gold = lerpf(displayed_gold, state.gold, minf(1.0, delta * 8.0))
	if absf(displayed_gold - state.gold) < 1.0:
		displayed_gold = state.gold
	gold_label.text = FM.fmt(displayed_gold)

	if hover_idx >= 0 and open_modal != null and is_instance_valid(open_modal):
		hover_idx = -1
		_hide_tip()
	hud_clock += delta
	if hud_clock > 0.15:
		hud_clock = 0.0
		_update_hud()
		if hover_idx >= 0 and tooltip.visible:
			_show_slot_tip(hover_idx)

	mage_clock += delta
	mage.texture = UIKit.tex("res://assets/sprites/mage_%d.png" % (int(mage_clock * 2.0) % 2))

	if tooltip.visible:
		var mp := get_local_mouse_position()
		var ts := tooltip.size
		var pos := mp + Vector2(18, 18)
		if pos.x + ts.x > 1590: pos.x = mp.x - ts.x - 12
		if pos.y + ts.y > 890: pos.y = 890 - ts.y
		tooltip.position = pos

	autosave_clock += delta
	if autosave_clock >= 20.0:
		autosave_clock = 0.0
		save()


func save() -> void:
	if not demo and not no_save:
		SaveManager.save_game(state)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if state:
			save()


# =============================================================================================
# HUD
# =============================================================================================
func _update_hud() -> void:
	income_label.text = "~%s gold/s  |  %s" % [FM.fmt(state.income_per_second()), state.kingdom_name()]
	scroll_label.text = str(state.scrolls)
	var s: Dictionary = FM.SEASONS[state.season]
	var ab: int = s["abundant"]
	var ra: int = s["rare"]
	UIKit.set_rich(season_label, "[b][color=%s]%s[/color][/b]  [color=%s]%s[/color] abundant, [color=%s]%s[/color] rare" % [
		FM.hexs(s["color"]), s["name"], FM.hexs(FM.FLOWERS[ab]["color"]), FM.fname(ab), FM.hexs(FM.FLOWERS[ra]["color"]), FM.fname(ra)])
	kingdom_label.text = "Garden %dx%d  -  Prestige %d  -  Global gold bonus +%.1f%%" % [state.grid_size, state.grid_size, state.prestige_count, (state.global_gold_mult() - 1.0) * 100.0]

	# seed cards
	for t in seed_cards.keys():
		var card: Dictionary = seed_cards[t]
		var b: Button = card["button"]
		var avail := state.seed_available(t)
		var ic: TextureRect = card["icon"]
		ic.modulate = Color.WHITE if avail else Color(0.15, 0.1, 0.1, 0.9)
		var cost_l: Label = card["cost"]
		var name_l: Label = card["name"]
		if avail:
			name_l.text = FM.fname(t)
			cost_l.text = "%s gold" % FM.fmt(state.seed_cost(t))
			UIKit.set_color(cost_l, "font_color", UIKit.INK if state.gold >= state.seed_cost(t) else UIKit.RED)
			b.disabled = false
		else:
			name_l.text = "???"
			var key: String = FM.FLOWERS[t]["key"]
			if state.has("seed_" + key):
				cost_l.text = "%d%% found" % int(100.0 * state.fusion_progress[t] / FM.FUSION_SEED_SECONDS)
			else:
				cost_l.text = "Skill Tree"
			UIKit.set_color(cost_l, "font_color", UIKit.INK_SOFT)
			b.disabled = true
		var sel: bool = mode == Mode.PLANT and selected_seed == t
		if card.get("sel", null) != sel:   # only swap the style when the selection changes
			card["sel"] = sel
			b.add_theme_stylebox_override("normal", UIKit.box(Color("#d9f2c4") if sel else Color("#f7d9a8"), UIKit.GREEN if sel else UIKit.WOOD, 3 if sel else 2, 10))
	# fusion discovery progress lines (rebuilt only when the list changes, text updated in place)
	var hunting: Array = []
	for f in FM.FUSIONS:
		if state.has("seed_" + FM.FLOWERS[f]["key"]) and not state.discovered[f]:
			hunting.append(f)
	if hunting != _fusion_sig:
		_fusion_sig = hunting
		for c in fusion_box.get_children():
			fusion_box.remove_child(c)
			c.queue_free()
		for f in hunting:
			fusion_box.add_child(UIKit.rich("", 13))
	for k in hunting.size():
		var f: int = hunting[k]
		var parts: Array = FM.FLOWERS[f]["parts"]
		UIKit.set_rich(fusion_box.get_child(k), "[color=%s]%s[/color]: %s + %s  [b]%s[/b]/30m" % [
			FM.hexs(FM.FLOWERS[f]["color"].darkened(0.2)), FM.fname(f), FM.fname(parts[0]), FM.fname(parts[1]),
			FM.fmt_time(state.fusion_progress[f])])

	_update_yield()
	shovel_btn.text = "  Shovel: click a flower!" if mode == Mode.SHOVEL else "  Shovel (remove a flower)"

	# upgrades
	var vt: RichTextLabel = upgrade_cards["vase"]["text"]
	var vb: Button = upgrade_cards["vase"]["button"]
	if state.vase_count() >= state.max_vases():
		UIKit.set_rich(vt, "[b]Vases[/b]  %d/%d  [color=#5c9e3f]MAX for this garden[/color]\nPrestige to expand the land." % [state.vase_count(), state.max_vases()])
		vb.disabled = true
	elif mode == Mode.VASE:
		UIKit.set_rich(vt, "[b]Place your vase![/b]\nClick an empty patch of soil (right-click cancels).")
		vb.disabled = false
	else:
		UIKit.set_rich(vt, "[b]Buy Vase[/b]  %d/%d\nCost: %s gold" % [state.vase_count(), state.max_vases(), _cost_str(state.vase_cost())])
		vb.disabled = false
	for id in ["speed", "value", "can"]:
		var u: Dictionary = FM.UPGRADES[id]
		var lv: int = state.upgrades[id]
		var t2: RichTextLabel = upgrade_cards[id]["text"]
		var b2: Button = upgrade_cards[id]["button"]
		var effect := ""
		match id:
			"speed": effect = "+%d%% growing speed" % roundi(100.0 * (state.upgrade_mult("speed") - 1.0))
			"value": effect = "+%d%% sell value" % roundi(100.0 * (state.upgrade_mult("value") - 1.0))
			"can": effect = "%.1fs per watering click" % state.can_seconds()
		if lv >= u["max"]:
			UIKit.set_rich(t2, "[b]%s[/b]  Lv MAX\n%s" % [u["name"], effect])
			b2.disabled = true
		else:
			UIKit.set_rich(t2, "[b]%s[/b]  Lv %d/%d  (%s)\nCost: %s gold" % [u["name"], lv, u["max"], effect, _cost_str(state.upgrade_cost(id))])
			b2.disabled = false

	# prestige
	var gain := state.prestige_scrolls()
	var target := state.next_scroll_gold() if gain >= 1 else float(FM.PRESTIGE_GOLD)
	prestige_bar.value = clampf(state.run_gold / target, 0.0, 1.0)
	if gain >= 1:
		UIKit.set_rich(prestige_info, "Earned this run: [b]%s[/b] gold. Reset for [color=#7a5cc7][b]+%d Magic Scroll%s[/b][/color]. Next scroll at %s." % [
			FM.fmt(state.run_gold), gain, "" if gain == 1 else "s", FM.fmt(target)])
		prestige_btn.disabled = false
		prestige_btn.text = "Travel to a new Kingdom!"
	else:
		UIKit.set_rich(prestige_info, "Earn [b]%s[/b] gold in one run to open trade with a bigger Kingdom. (%s / %s)" % [
			FM.fmt(FM.PRESTIGE_GOLD), FM.fmt(state.run_gold), FM.fmt(FM.PRESTIGE_GOLD)])
		prestige_btn.disabled = true
		prestige_btn.text = "Prestige locked"

	# orders
	for k in order_cards.size():
		var o: Dictionary = state.orders[k]
		var oc: Dictionary = order_cards[k]
		var r2: RichTextLabel = oc["text"]
		var ic2: TextureRect = oc["icon"]
		var dl: Button = oc["deliver"]
		var sk: Button = oc["skip"]
		if o["cooldown"] > 0.0:
			ic2.texture = null
			UIKit.set_rich(r2, "[color=#7a5a44][i]The counter is empty... a new customer arrives in %ds.[/i][/color]" % ceili(o["cooldown"]))
			dl.visible = false
			sk.visible = false
		else:
			var npc: Dictionary = FM.NPCS[o["npc"]]
			var t3: int = o["type"]
			ic2.texture = UIKit.tex(FM.seed_path(t3))
			UIKit.set_rich(r2, "[b]%s[/b] [color=#7a5a44](%s)[/color]\nWants [b]%d/%d[/b] [color=%s]%s[/color] → [color=#a06a00]+%s gold[/color]" % [
				npc["name"], npc["title"], o["have"], o["need"], FM.hexs(FM.FLOWERS[t3]["color"].darkened(0.2)), FM.fname(t3), FM.fmt(o["reward"])])
			dl.visible = true
			sk.visible = true
			dl.disabled = not state.order_ready(k)

	# skill tree badge
	var affordable := false
	for id in FM.SKILLS.keys():
		var c2 := state.skill_cost(id)
		if c2 > 0 and c2 <= state.scrolls and state.skill_unlocked(id):
			affordable = true
			break
	skill_btn.text = "Skill Tree (!)" if affordable else "Skill Tree"
	UIKit.set_color(skill_btn, "font_color", UIKit.PURPLE if affordable else UIKit.INK)

	# buffs
	var parts2: Array = []
	if state.storm_time > 0.0:
		parts2.append("[color=#3d7bd9][b]Mana Storm[/b] x2 speed %s[/color]" % FM.fmt_time(state.storm_time))
	if state.ladybug_time > 0.0:
		parts2.append("[color=#b8860b][b]Golden Ladybug[/b] x2 value %s[/color]" % FM.fmt_time(state.ladybug_time))
	if state.infestation_time > 0.0:
		var dbf := "  [b]-50% value![/b]" if state.infestation_debuff else "  click the bugs!"
		parts2.append("[color=#8e3fb8][b]Pest Infestation[/b] %s%s[/color]" % [FM.fmt_time(state.infestation_time), dbf])
	UIKit.set_rich(buff_label, "  |  ".join(parts2) if not parts2.is_empty() else "[color=#7a5a44]The garden is calm. Events roll every 2 minutes.[/color]")
	UIKit.set_rich(hint_label, _hint_text())


func _update_yield() -> void:
	var types: Array = []
	for t in FM.ALL:
		if state.run_gold_by_type[t] > 0.0:
			types.append(t)
	types.sort_custom(func(a, b): return state.run_gold_by_type[a] > state.run_gold_by_type[b])
	types = types.slice(0, 5)
	# rows are rebuilt only when the ranking changes; bars and amounts update in place
	var sig := ""
	for t in types:
		sig += "%d," % t
	if sig == _yield_sig:
		if not types.is_empty():
			var top0: float = state.run_gold_by_type[types[0]]
			for k in types.size():
				var row := yield_box.get_child(k)
				(row.get_child(1) as ProgressBar).value = state.run_gold_by_type[types[k]] / top0
				var amt: Label = row.get_child(2)
				var s := FM.fmt(state.run_gold_by_type[types[k]])
				if amt.text != s:
					amt.text = s
		return
	_yield_sig = sig
	for c in yield_box.get_children():
		yield_box.remove_child(c)
		c.queue_free()
	if types.is_empty():
		yield_box.add_child(UIKit.label("Harvest flowers to fill this chart.", 13, UIKit.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER))
		return
	var top: float = state.run_gold_by_type[types[0]]
	for t in types:
		var h := UIKit.hbox(6)
		var l := UIKit.label(FM.fname(t), 13, FM.FLOWERS[t]["color"].darkened(0.3))
		l.custom_minimum_size = Vector2(52, 0)
		h.add_child(l)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.value = state.run_gold_by_type[t] / top
		bar.custom_minimum_size = Vector2(150, 12)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := UIKit.box(FM.FLOWERS[t]["color"], Color(0, 0, 0, 0), 0, 5, false)
		fill.set_content_margin_all(0)
		bar.add_theme_stylebox_override("fill", fill)
		h.add_child(bar)
		h.add_child(UIKit.label(FM.fmt(state.run_gold_by_type[t]), 13))
		yield_box.add_child(h)


func _cost_str(c: float) -> String:
	var col := "#4a2e1e" if state.gold >= c else "#c0504d"
	return "[color=%s]%s[/color]" % [col, FM.fmt(c)]


func _hint_text() -> String:
	match mode:
		Mode.PLANT:
			return "[b]Planting %s[/b] - click an empty vase. Hover a vase to preview its neighbours. [i](right-click / Esc to stop)[/i]" % FM.fname(selected_seed)
		Mode.VASE:
			return "[b]Placing a vase[/b] - click an empty patch of soil. Position matters: neighbours buff each other!"
		Mode.SHOVEL:
			return "[b]Shovel[/b] - click a flower to remove it (no refund)."
	if state.flower_count() == 0:
		return "Welcome, little mage! Pick a [b]seed[/b] on the left and click the vase to plant it."
	for c in state.cells:
		if c["type"] >= 0 and c["growth"] >= 1.0:
			return "A flower is [color=#b8860b][b]ready[/b][/color]! Click it to harvest its Elemental Essences and sell them to the Kingdom."
	if state.lifetime_gold < 400:
		return "Click a growing flower to [b]water[/b] it - each drop skips %.1fs of growing time." % state.can_seconds()
	if state.vase_count() < 2:
		return "Save up for a second [b]vase[/b]. Neighbouring flowers buff (or annoy!) each other - hover a flower to see its aura."
	var tips := [
		"Hover any flower to see who buffs it and the shape of its aura.",
		"Fire next to Air raises Air's sell value. Water next to Earth makes Earth grow faster.",
		"Air flowers stretch the aura of Fire, Water and Fusion flowers... but shrink Earth's.",
		"Fill the [b]Kingdom Orders[/b] on the right for big gold bonuses.",
		"Reach %s gold in a run to [b]Prestige[/b]: a bigger garden, a new season and Magic Scrolls." % FM.fmt(FM.PRESTIGE_GOLD),
		"The season changes every prestige. Abundant elements grow fast, rare ones sell high.",
		"Your flowers keep growing while you are away - tamed critters harvest for you.",
	]
	return tips[int(state.play_time / 12.0) % tips.size()]


# =============================================================================================
# INPUT
# =============================================================================================
func _unhandled_input(event: InputEvent) -> void:
	var cancel: bool = event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT)
	if cancel:
		if open_modal:
			close_modal()
		elif mode != Mode.NONE:
			_set_mode(Mode.NONE)


func _input(event: InputEvent) -> void:
	# right-click anywhere cancels the current tool (even over buttons)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and mode != Mode.NONE and open_modal == null:
		_set_mode(Mode.NONE)
		get_viewport().set_input_as_handled()


func _set_mode(m: int, seed := -1) -> void:
	mode = m
	selected_seed = seed
	_refresh_highlights()
	_update_hud()


func _on_seed_pressed(t: int) -> void:
	Sfx.play("click")
	if mode == Mode.PLANT and selected_seed == t:
		_set_mode(Mode.NONE)
	else:
		_set_mode(Mode.PLANT, t)


func _toggle_shovel() -> void:
	Sfx.play("click")
	_set_mode(Mode.NONE if mode == Mode.SHOVEL else Mode.SHOVEL)


func _on_vase_pressed() -> void:
	if mode == Mode.VASE:
		_set_mode(Mode.NONE)
		return
	if state.vase_count() >= state.max_vases():
		return
	if state.gold < state.vase_cost():
		Sfx.play("error")
		show_toast("Not enough gold for a vase (%s)." % FM.fmt(state.vase_cost()), UIKit.RED)
		return
	Sfx.play("click")
	_set_mode(Mode.VASE)


func _on_upgrade_pressed(id: String) -> void:
	if state.buy_upgrade(id):
		Sfx.play("buy")
		_bounce(upgrade_cards[id]["button"])
		save()
	else:
		Sfx.play("error")
	_update_hud()
	_show_ui_tip("upgrade:" + id)


func _on_deliver(k: int) -> void:
	var reward := state.deliver_order(k)
	if reward > 0.0:
		Sfx.play("order")
		var card: PanelContainer = order_cards[k]["panel"]
		float_text(card.global_position + Vector2(200, 10), "+%s gold" % FM.fmt(reward), UIKit.GOLD, 26)
		show_toast("Order delivered! The customer leaves a big tip.", UIKit.GOLD)
		save()
	_update_hud()


func _on_slot_pressed(i: int) -> void:
	var c: Dictionary = state.cells[i]
	var slot: GardenSlot = slots[i]
	if c["type"] >= 0 and c["pest"] >= 0.0:
		state.squash_pest(i)
		Sfx.play("squish")
		float_text(_slot_center(i), "Squish!", Color("#c38cff"), 22)
		slot.squish()
		return
	match mode:
		Mode.VASE:
			if not c["vase"]:
				if state.place_vase(i):
					Sfx.play("plant")
					float_text(_slot_center(i), "New vase!", UIKit.GREEN, 22)
					_set_mode(Mode.NONE)
					save()
				else:
					Sfx.play("error")
			return
		Mode.SHOVEL:
			if c["type"] >= 0:
				state.dig(i)
				Sfx.play("plant")
				float_text(_slot_center(i), "Dug up", UIKit.INK_SOFT, 20)
				_set_mode(Mode.NONE)
			return
		Mode.PLANT:
			if c["vase"] and c["type"] < 0:
				if state.plant(i, selected_seed):
					Sfx.play("plant")
					slot.squish()
					_hop_mage()
					if state.gold < state.seed_cost(selected_seed):
						_set_mode(Mode.NONE)
					else:
						_refresh_highlights()
					save()
				else:
					Sfx.play("error")
					show_toast("Not enough gold for this seed (%s)." % FM.fmt(state.seed_cost(selected_seed)), UIKit.RED)
				return
	if c["type"] >= 0:
		if c["growth"] >= 1.0:
			state.harvest(i)
		else:
			state.water(i)
			Sfx.play("water", 0.12, 0.7)
			_water_fx(i)
			slot.squish()
			_hop_mage()
	elif c["vase"]:
		show_toast("Pick a seed in the Seed Shop first!", UIKit.INK_SOFT)
	else:
		show_toast("Locked soil - buy a vase to plant here.", UIKit.INK_SOFT)


func _on_slot_hovered(i: int) -> void:
	hover_idx = i
	_refresh_highlights()
	_show_slot_tip(i)


func _on_slot_unhovered(i: int) -> void:
	if hover_idx == i:
		hover_idx = -1
		_refresh_highlights()
		_hide_tip()


func _on_board_changed() -> void:
	if slots.size() != state.cells.size():
		_rebuild_grid()
	_sync_creatures()
	_refresh_highlights()


# =============================================================================================
# HIGHLIGHTS (aura preview = the positioning puzzle)
# =============================================================================================
func _refresh_highlights() -> void:
	for s in slots:
		s.set_highlight(Color(0, 0, 0, 0))
	var good := Color("#8fe36a")
	var bad := Color("#ff6b6b")
	var neutral := Color(1, 1, 1, 0.55)
	match mode:
		Mode.VASE:
			for i in slots.size():
				if not state.cells[i]["vase"]:
					slots[i].set_highlight(Color("#6fb7ff"), "+ vase")
			return
		Mode.SHOVEL:
			if hover_idx >= 0 and state.type_at(hover_idx) >= 0:
				slots[hover_idx].set_highlight(bad, "remove")
			return
		Mode.PLANT:
			for i in slots.size():
				if state.cells[i]["vase"] and state.cells[i]["type"] < 0:
					slots[i].set_highlight(Color(0.6, 1.0, 0.5, 0.6))
			if hover_idx >= 0 and state.cells[hover_idx]["vase"] and state.cells[hover_idx]["type"] < 0:
				state.cells[hover_idx]["type"] = selected_seed
				state._mark_dirty()
				var shape := state.aura_shape(hover_idx)
				var targets := state.aura_targets(hover_idx)
				for j in shape:
					var col := neutral
					if targets.has(j):
						col = good if targets[j] > 0 else (bad if targets[j] < 0 else neutral)
					slots[j].set_highlight(col)
				slots[hover_idx].set_highlight(Color("#ffd23a"), "here")
				state.cells[hover_idx]["type"] = -1
				state._mark_dirty()
			return
	if hover_idx >= 0 and state.type_at(hover_idx) >= 0:
		var shape2 := state.aura_shape(hover_idx)
		var targets2 := state.aura_targets(hover_idx)
		for j in shape2:
			var col2 := neutral
			if targets2.has(j):
				col2 = good if targets2[j] > 0 else (bad if targets2[j] < 0 else neutral)
			slots[j].set_highlight(col2)


# =============================================================================================
# TOOLTIPS
# =============================================================================================
func _show_slot_tip(i: int) -> void:
	var c: Dictionary = state.cells[i]
	var txt := ""
	if c["type"] >= 0:
		txt = _flower_tip(i)
	elif mode == Mode.PLANT and c["vase"]:
		state.cells[i]["type"] = selected_seed
		state._mark_dirty()
		txt = "[color=#ffd23a][b]Preview - if planted here:[/b][/color]\n" + _flower_tip(i, true)
		state.cells[i]["type"] = -1
		state._mark_dirty()
	elif c["vase"]:
		txt = "[b]Empty vase[/b]\nPick a seed in the Seed Shop and click here to plant it."
	else:
		txt = "[b]Bare soil[/b]\nBuy a vase on the right to grow flowers here."
	_set_tip(txt)


func _flower_tip(i: int, preview := false) -> String:
	var st := state.flower_stats(i)
	var t: int = st["type"]
	var col := FM.hexs(FM.FLOWERS[t]["color"].lightened(0.2))
	var c: Dictionary = state.cells[i]
	var s := "[b][color=%s]%s Flower[/color][/b]" % [col, FM.fname(t)]
	if FM.is_fusion(t):
		s += "  [color=#c9b8ff](fusion)[/color]"
	if not preview:
		if c["growth"] >= 1.0:
			s += "  [color=#ffd23a]READY![/color]"
		else:
			s += "  %d%%" % int(c["growth"] * 100.0)
	s += "\n"
	s += "Growing time: %s\n" % _cmp(st["base_time"], st["time"], "s", true)
	s += "Sell value: %s gold\n" % _cmp(st["base_value"], st["value"], "", false)
	s += "Harvest quality: %s  (~%.2f essences)\n" % [_cmp(st["base_quality"], st["quality"], "%", false), state.expected_essences(st["quality"])]
	if t != E.ICE and t != E.PLASMA and t != E.AIR:
		s += "Aura range: %d\n" % st["range"]
	var notes: Array = st["notes"]
	if not notes.is_empty():
		s += "[color=#ffcc4d]Neighbours:[/color]\n"
		var merged := {}
		for n in notes:
			var key := "%d|%s" % [n["from"], n["stat"]]
			merged[key] = merged.get(key, 0.0) + n["amount"]
		for key in merged.keys():
			var parts: PackedStringArray = key.split("|")
			var amt: float = merged[key]
			var stat_name: String = {"speed": "Growing Speed", "value": "Sell Value", "quality": "Harvest Quality"}[parts[1]]
			s += "  [color=%s]%+d%% %s[/color] from %s\n" % ["#8fe36a" if amt > 0 else "#ff8b8b", roundi(amt * 100.0), stat_name, FM.fname(int(parts[0]))]
	var mults: Array = []
	var sinfo: Dictionary = FM.SEASONS[state.season]
	if FM.contains(t, sinfo["abundant"]): mults.append("[color=#8fe36a]abundant this %s[/color]" % sinfo["name"])
	if FM.contains(t, sinfo["rare"]): mults.append("[color=#ffcc4d]rare this %s[/color]" % sinfo["name"])
	for el in FM.BASIC:
		if FM.contains(t, el) and state.has(FM.CREATURES[el]["skill"]):
			mults.append("%s +50%%" % FM.CREATURES[el]["name"])
	if state.collector_for(t) >= 0:
		mults.append("auto-harvested by the %s" % FM.CREATURES[state.collector_for(t)]["name"])
	if not mults.is_empty():
		s += ", ".join(mults) + "\n"
	s += "[color=#c9b29a][i]%s[/i][/color]" % FM.AURA_TEXT[t]
	return s


func _cmp(base: float, cur: float, suffix: String, lower_is_better: bool) -> String:
	var b := "%d%s" % [roundi(base), suffix]
	if absf(base - cur) < 0.5:
		return b
	var better := (cur < base) if lower_is_better else (cur > base)
	return "%s -> [color=%s]%d%s[/color]" % [b, "#8fe36a" if better else "#ff8b8b", roundi(cur), suffix]


func _show_ui_tip(what: String) -> void:
	hover_ui = what
	var txt := ""
	if what == "season":
		var s: Dictionary = FM.SEASONS[state.season]
		txt = "[b]%s[/b] - the season changes every prestige (Summer > Autumn > Winter > Spring).\n\n[color=#8fe36a]Abundant %s:[/color] +50%% Growing Speed, -25%% Sell Value\n[color=#ffcc4d]Rare %s:[/color] -25%% Growing Speed, +50%% Sell Value\n\nFusions containing those elements are affected too." % [s["name"], FM.fname(s["abundant"]), FM.fname(s["rare"])]
	elif what.begins_with("seed:"):
		var t := int(what.substr(5))
		var d: Dictionary = FM.FLOWERS[t]
		if state.seed_available(t):
			txt = "[b][color=%s]%s seed[/color][/b]\nValue %d  |  Time %ds  |  Quality %d%%\n%s\n[color=#c9b29a][i]%s[/i][/color]" % [
				FM.hexs(d["color"].lightened(0.2)), d["name"], d["value"], d["time"], d["quality"], FM.AURA_TEXT[t], FM.FLAVOR[t]]
		else:
			var parts: Array = d["parts"]
			txt = "[b]Mysterious fusion seed[/b]\nUnlock [b]%s Seed[/b] in the Alchemy branch, then keep a %s flower next to a %s flower for 30 minutes in one run." % [
				d["name"], FM.fname(parts[0]), FM.fname(parts[1])]
	elif what.begins_with("upgrade:"):
		var id := what.substr(8)
		if id == "vase":
			txt = "[b]Vases[/b]\nEach vase is one more plant slot. Cost = 1000 x 1.5^vases bought.\nThe garden grows to 4x4 after your first prestige and 5x5 after prestiging with fusions unlocked."
		else:
			var u: Dictionary = FM.UPGRADES[id]
			txt = "[b]%s[/b]\n%s\nCost = %d x %.2f^level. Max level %d." % [u["name"], u["desc"], u["base"], u["mult"], u["max"]]
	elif what.begins_with("order:"):
		var o: Dictionary = state.orders[int(what.substr(6))]
		if o["cooldown"] <= 0.0:
			var npc: Dictionary = FM.NPCS[o["npc"]]
			txt = "[b]%s[/b], %s\n[i]\"%s\"[/i]\n\nHarvest %d %s essences, then press Deliver for %s gold." % [
				npc["name"], npc["title"], npc["line"], o["need"], FM.fname(o["type"]), FM.fmt(o["reward"])]
	_set_tip(txt)


## Shows the tooltip; re-lays it out only when its text changed (no flicker while hovering).
func _set_tip(txt: String) -> void:
	tooltip.visible = txt != ""
	if tip_text.text != txt:
		tip_text.text = txt
		tooltip.reset_size()


func _hide_tip() -> void:
	hover_ui = ""
	tooltip.visible = false


# =============================================================================================
# FEEDBACK
# =============================================================================================
func _slot_center(i: int) -> Vector2:
	var s: GardenSlot = slots[i]
	return s.global_position + s.size * Vector2(0.5, 0.35)


func float_text(pos: Vector2, text: String, color: Color, size := 22) -> void:
	var l := UIKit.label(text, size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color("#3b2a20"))
	l.size = Vector2(220, 40)
	l.position = pos - Vector2(110, 20)
	l.pivot_offset = Vector2(110, 20)
	fx_layer.add_child(l)
	l.scale = Vector2(0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", l.position.y - 70, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.4)
	tw.tween_callback(l.queue_free)


func _particles(pos: Vector2, tex_path: String, n: int, spread := 60.0, up := true) -> void:
	for k in n:
		var p := UIKit.icon(tex_path, Vector2(14, 14))
		p.size = Vector2(14, 14)
		p.position = pos
		fx_layer.add_child(p)
		var target: Vector2 = pos + Vector2(randf_range(-spread, spread), randf_range(-spread, 0) if up else randf_range(10, spread))
		var tw := create_tween()
		tw.tween_property(p, "position", target, randf_range(0.4, 0.8)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "modulate:a", 0.0, 0.8)
		tw.tween_callback(p.queue_free)


func _water_fx(i: int) -> void:
	var c := _slot_center(i)
	for k in 4:
		var d := UIKit.icon("res://assets/sprites/drop.png", Vector2(10, 15))
		d.size = Vector2(10, 15)
		d.position = c + Vector2(randf_range(-30, 30), -50 - randf_range(0, 20))
		fx_layer.add_child(d)
		var tw := create_tween()
		tw.tween_property(d, "position:y", c.y + 10, 0.35).set_delay(k * 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(d, "modulate:a", 0.0, 0.15)
		tw.tween_callback(d.queue_free)


func _hop_mage() -> void:
	var tw := create_tween()
	tw.tween_property(mage, "scale", Vector2(1.08, 0.92), 0.08)
	tw.tween_property(mage, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _bounce(node: Control) -> void:
	node.pivot_offset = node.size / 2.0
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector2(1.05, 1.05), 0.07)
	tw.tween_property(node, "scale", Vector2.ONE, 0.15)


func show_toast(text: String, color := UIKit.INK) -> void:
	var p := UIKit.panel(Color(1, 0.97, 0.9, 0.96), color)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UIKit.label(text, 16, color.darkened(0.2) if color != UIKit.INK else UIKit.INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(560, 0)
	p.add_child(l)
	toast_box.add_child(p)
	while toast_box.get_child_count() > 3:
		toast_box.get_child(0).queue_free()
		toast_box.remove_child(toast_box.get_child(0))
	var tw := create_tween()
	p.modulate.a = 0.0
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.8)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


func _on_harvested(i: int, amount: float, essences: int, auto: bool) -> void:
	var pos := _slot_center(i)
	var col := Color("#ffe066")
	var txt := "+%s" % FM.fmt(amount)
	if essences >= 3:
		txt = "SUPER CRIT x%d!\n" % essences + txt
		col = Color("#ff7a5c")
	elif essences == 2:
		txt = "CRIT x2!\n" + txt
		col = Color("#ffb347")
	float_text(pos, txt, col, 24 if essences < 2 else 28)
	_particles(pos, "res://assets/sprites/coin.png", 3 + essences * 2)
	Sfx.play("harvest", 0.1, 0.8 if auto else 1.0)
	slots[i].squish()
	if auto:
		var el := state.collector_for(state.type_at(i))
		if el >= 0:
			_creature_collect(el, i)


func _on_scroll_dropped(i: int) -> void:
	float_text(_slot_center(i) + Vector2(0, -40), "+1 Magic Scroll!", Color("#c9a6ff"), 26)
	_particles(_slot_center(i), "res://assets/sprites/scroll.png", 3)
	Sfx.play("event")


func _on_fusion_discovered(t: int) -> void:
	Sfx.play("prestige")
	show_toast("%s SEED OBTAINED! It is now for sale in the Seed Shop." % FM.fname(t).to_upper(), FM.FLOWERS[t]["color"])
	var m := UIKit.modal(modal_layer, 560, 380, "New Fusion Discovered!")
	var v: VBoxContainer = m[1]
	var ic := UIKit.icon(FM.sprite_path(t, 3), Vector2(160, 160))
	v.add_child(ic)
	var r := UIKit.rich("[center][b][color=%s]%s Flower[/color][/b]\n%s\n[i]%s[/i][/center]" % [FM.hexs(FM.FLOWERS[t]["color"].darkened(0.2)), FM.fname(t), FM.AURA_TEXT[t], FM.FLAVOR[t]], 15)
	v.add_child(r)
	var ok := UIKit.button("Wonderful!", Vector2(0, 44), 18)
	ok.pressed.connect(close_modal)
	v.add_child(ok)
	open_modal = m[0]
	save()


func _creature_collect(el: int, i: int) -> void:
	var c: TextureRect = creatures[el]
	if not c.visible or creature_busy[el]:
		return
	creature_busy[el] = true
	var home := _creature_home(el)
	var target: Vector2 = slots[i].global_position + Vector2(slots[i].size.x * 0.5 - 32, slots[i].size.y * 0.55)
	var tw := create_tween()
	c.flip_h = target.x < c.position.x
	tw.tween_property(c, "position", target, 0.35).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(c, "scale", Vector2(1.2, 0.85), 0.12)
	tw.tween_property(c, "scale", Vector2.ONE, 0.12)
	tw.tween_interval(0.15)
	tw.tween_callback(func(): c.flip_h = home.x < c.position.x)
	tw.tween_property(c, "position", home, 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): creature_busy[el] = false; c.flip_h = false)


# =============================================================================================
# NATURAL EVENTS (6.3.1)
# =============================================================================================
func _tick_events(delta: float) -> void:
	if state.flower_count() > 0:
		state.event_clock += delta
	if state.event_clock >= FM.EVENT_ROLL_SECONDS:
		state.event_clock = 0.0
		_roll_events()
	if state.infestation_time > 0.0:
		pest_clock -= delta
		if pest_clock <= 0.0:
			pest_clock = randf_range(9.0, 16.0)
			var i := state.infest_random()
			if i >= 0:
				Sfx.play("squish", 0.2, 0.6)
	if state.storm_time > 0.0:
		rain_clock += delta
		while rain_clock > 0.06:
			rain_clock -= 0.06
			_rain_drop()


func _roll_events() -> void:
	if state.infestation_time <= 0.0 and randf() < state.pest_chance():
		state.start_infestation()
		pest_clock = 1.0
		Sfx.play("event")
		show_toast("Pest Infestation! Click the little bugs before they spread (%s)." % FM.fmt_time(state.infestation_time), Color("#8e3fb8"))
	if state.has("ladybug") and randf() < state.ladybug_chance():
		_spawn_ladybug()
	if state.has("mana_storm") and randf() < state.storm_chance():
		_spawn_cloud()


func _spawn_cloud() -> void:
	Sfx.play("event")
	var b := TextureButton.new()
	b.texture_normal = UIKit.tex("res://assets/sprites/mana_cloud.png")
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.size = Vector2(150, 100)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.position = Vector2(GARDEN_POS.x - 160, GARDEN_POS.y + 10)
	modal_layer.add_child(b)
	modal_layer.move_child(b, 0)
	var tw := create_tween()
	tw.tween_property(b, "position:x", GARDEN_POS.x + GARDEN_SIZE + 10, 14.0)
	tw.tween_callback(b.queue_free)
	var bob := create_tween().set_loops(8)
	bob.tween_property(b, "position:y", GARDEN_POS.y + 22, 0.9).set_trans(Tween.TRANS_SINE)
	bob.tween_property(b, "position:y", GARDEN_POS.y + 6, 0.9).set_trans(Tween.TRANS_SINE)
	b.pressed.connect(func():
		tw.kill(); bob.kill()
		state.activate_storm()
		Sfx.play("prestige", 0.0, 0.7)
		show_toast("Mana Storm! Every flower grows twice as fast (%s)." % FM.fmt_time(state.storm_time), UIKit.BLUE)
		_particles(b.position + b.size / 2, "res://assets/sprites/drop.png", 12, 90, false)
		b.queue_free())
	show_toast("A charged blue cloud is drifting by... click it!", UIKit.BLUE)


func _spawn_ladybug() -> void:
	Sfx.play("event")
	var b := TextureButton.new()
	b.texture_normal = UIKit.tex("res://assets/sprites/ladybug.png")
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.size = Vector2(56, 56)
	b.pivot_offset = Vector2(28, 28)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.position = GARDEN_POS + Vector2(randf_range(40, GARDEN_SIZE - 90), randf_range(40, GARDEN_SIZE - 90))
	modal_layer.add_child(b)
	modal_layer.move_child(b, 0)
	var tw := create_tween()
	for k in 7:
		var p := GARDEN_POS + Vector2(randf_range(20, GARDEN_SIZE - 80), randf_range(20, GARDEN_SIZE - 80))
		tw.tween_property(b, "rotation", (p - b.position).angle() + PI / 2, 0.15)
		tw.tween_property(b, "position", p, 1.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "position:y", -80.0, 1.0)
	tw.tween_callback(b.queue_free)
	b.pressed.connect(func():
		tw.kill()
		state.activate_ladybug()
		Sfx.play("prestige", 0.0, 0.7)
		show_toast("Golden luck! Every flower sells for double (%s)." % FM.fmt_time(state.ladybug_time), UIKit.GOLD)
		_particles(b.position + b.size / 2, "res://assets/sprites/sparkle.png", 14, 80)
		b.queue_free())
	show_toast("A Golden Ladybug landed in the garden! Catch it!", UIKit.GOLD)


func _rain_drop() -> void:
	var d := UIKit.icon("res://assets/sprites/drop.png", Vector2(8, 12))
	d.size = Vector2(8, 12)
	d.modulate = Color(0.7, 0.85, 1.0, 0.8)
	d.position = GARDEN_POS + Vector2(randf_range(0, GARDEN_SIZE), -10)
	fx_layer.add_child(d)
	var tw := create_tween()
	tw.tween_property(d, "position:y", GARDEN_POS.y + randf_range(GARDEN_SIZE * 0.3, GARDEN_SIZE), randf_range(0.5, 0.9)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(d.queue_free)


# =============================================================================================
# MODALS
# =============================================================================================
func close_modal() -> void:
	if open_modal:
		open_modal.queue_free()
		open_modal = null
		Sfx.play("click")
	_update_hud()


func open_skill_tree() -> void:
	close_modal()
	var view := SkillTreeView.new()
	modal_layer.add_child(view)
	view.setup(self)
	open_modal = view


func open_encyclopedia() -> void:
	close_modal()
	var view := EncyclopediaView.new()
	modal_layer.add_child(view)
	view.setup(self)
	open_modal = view


func open_settings() -> void:
	close_modal()
	var m := UIKit.modal(modal_layer, 640, 590, "Settings")
	var v: VBoxContainer = m[1]
	for key in ["music", "ambience", "sfx"]:
		var h := UIKit.hbox(10)
		var nm: String = {"music": "Lo-fi music", "ambience": "Flower-shop ambience", "sfx": "Sound effects"}[key]
		var l := UIKit.label(nm, 17)
		l.custom_minimum_size = Vector2(220, 0)
		h.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = state.settings[key]
		sl.custom_minimum_size = Vector2(300, 28)
		sl.value_changed.connect(func(val):
			state.settings[key] = val
			Sfx.set_volumes(state.settings["music"], state.settings["sfx"], state.settings["ambience"]))
		h.add_child(sl)
		v.add_child(h)
	var hr := UIKit.hbox(10)
	var rl := UIKit.label("Window size", 17)
	rl.custom_minimum_size = Vector2(220, 0)
	hr.add_child(rl)
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(300, 36)
	ob.focus_mode = Control.FOCUS_NONE
	var opts: Array = SaveManager.available_resolutions()
	for r in opts:
		ob.add_item(r)
	ob.selected = maxi(0, opts.find(SaveManager.resolution))
	ob.item_selected.connect(func(i): SaveManager.set_resolution(opts[i]); Sfx.play("click"))
	hr.add_child(ob)
	v.add_child(hr)
	var ht := UIKit.hbox(10)
	var tl := UIKit.label("Theme", 17)
	tl.custom_minimum_size = Vector2(220, 0)
	ht.add_child(tl)
	var tb := OptionButton.new()
	tb.custom_minimum_size = Vector2(300, 36)
	tb.focus_mode = Control.FOCUS_NONE
	tb.add_item("Light (day shop)")
	tb.add_item("Dark (night shop)")
	tb.selected = 1 if Palette.dark else 0
	tb.item_selected.connect(func(i):
		Sfx.play("click")
		SaveManager.set_dark_theme(i == 1)
		save()
		_reopen_settings = true
		get_tree().reload_current_scene())
	ht.add_child(tb)
	v.add_child(ht)
	var help := UIKit.rich("""[b]How to play[/b]
- Buy seeds and plant them in vases. Click flowers to [b]water[/b] them, click again when they sparkle to [b]harvest[/b].
- Neighbours matter! Hover a flower to see its aura. Fire<->Air, Earth<->Water, Water<->Earth... find the best layout.
- Fill [b]Kingdom Orders[/b] for bonus gold. Catch ladybugs and charged clouds, squash pests.
- Reach @PG@ gold in a run to [b]Prestige[/b]: bigger garden, new season, Magic Scrolls for the Skill Tree.
- Your garden keeps growing while you are away (up to 24h).
[color=#7a5a44]Right-click or Esc cancels any tool.[/color]""".replace("@PG@", FM.fmt(FM.PRESTIGE_GOLD)), 14)
	v.add_child(help)
	v.add_child(UIKit.label("Time played: %s   |   Orders delivered: %d   |   Lifetime gold: %s" % [FM.fmt_time(state.play_time), state.orders_done, FM.fmt(state.lifetime_gold)], 13, UIKit.INK_SOFT))
	var h2 := UIKit.hbox(10)
	var reset := UIKit.button("Erase save...", Vector2(160, 40))
	reset.add_theme_color_override("font_color", UIKit.RED)
	reset.pressed.connect(_confirm_reset)
	h2.add_child(reset)
	h2.add_child(UIKit.spacer())
	var to_title := UIKit.button("Save & title screen", Vector2(220, 40))
	to_title.pressed.connect(func():
		save()
		Sfx.play("click")
		get_tree().change_scene_to_file("res://scenes/title.tscn"))
	h2.add_child(to_title)
	var ok := UIKit.button("Close", Vector2(160, 40))
	ok.pressed.connect(func(): save(); close_modal())
	h2.add_child(ok)
	v.add_child(h2)
	open_modal = m[0]


func _confirm_reset() -> void:
	close_modal()
	var m := UIKit.modal(modal_layer, 520, 240, "Erase everything?")
	var v: VBoxContainer = m[1]
	var l := UIKit.label("This deletes your garden, scrolls and skills forever.", 16, UIKit.INK, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(l)
	var h := UIKit.hbox(10)
	var no := UIKit.button("Keep my garden", Vector2(220, 44))
	no.pressed.connect(close_modal)
	var yes := UIKit.button("Erase", Vector2(220, 44))
	yes.add_theme_color_override("font_color", UIKit.RED)
	yes.pressed.connect(func():
		SaveManager.delete_save()
		demo = true # prevents the autosave from writing the old state back while reloading
		get_tree().reload_current_scene())
	h.add_child(no)
	h.add_child(yes)
	v.add_child(h)
	open_modal = m[0]


func _confirm_prestige() -> void:
	if not state.can_prestige():
		return
	close_modal()
	var gain := state.prestige_scrolls()
	var next_season: Dictionary = FM.SEASONS[(state.season + 1) % 4]
	var ns := state.next_grid_size()
	var m := UIKit.modal(modal_layer, 640, 420, "Travel to a new Kingdom?")
	var v: VBoxContainer = m[1]
	var r := UIKit.rich("""[center]You will sell your shop and reopen it in the [b]%s[/b].

[color=#7a5cc7][b]+%d Magic Scroll%s[/b][/color] to spend in the Skill Tree
Garden size: [b]%dx%d[/b]   |   Next season: [b][color=%s]%s[/color][/b]
Permanent gold bonus: [b]+%.1f%%[/b]

[color=#c0504d]Gold, vases, upgrades and planted flowers are reset.[/color]
Skills, scrolls and discovered fusion seeds are kept.[/center]""" % [
		FM.KINGDOMS[mini(state.prestige_count + 1, FM.KINGDOMS.size() - 1)], gain, "" if gain == 1 else "s", ns, ns,
		FM.hexs(next_season["color"]), next_season["name"], (GameState.global_gold_mult_for(state.prestige_count + 1) - 1.0) * 100.0], 16)
	v.add_child(r)
	var h := UIKit.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var no := UIKit.button("Not yet", Vector2(200, 46))
	no.pressed.connect(close_modal)
	var yes := UIKit.button("Pack the seeds and go!", Vector2(260, 46))
	yes.pressed.connect(_do_prestige)
	h.add_child(no)
	h.add_child(yes)
	v.add_child(h)
	open_modal = m[0]


func _do_prestige() -> void:
	close_modal()
	var gained := state.do_prestige()
	_set_mode(Mode.NONE)
	_rebuild_grid()
	_sync_creatures()
	Sfx.play("prestige")
	show_toast("Welcome to the %s! +%d Magic Scrolls." % [state.kingdom_name(), gained], UIKit.PURPLE)
	_particles(Vector2(800, 400), "res://assets/sprites/sparkle.png", 30, 300)
	save()
	_update_hud()


func _show_welcome_back(res: Dictionary) -> void:
	var m := UIKit.modal(modal_layer, 560, 330, "Welcome back!")
	var v: VBoxContainer = m[1]
	v.add_child(UIKit.icon("res://assets/sprites/mage_0.png", Vector2(72, 96)))
	var r := UIKit.rich("[center]You were away for [b]%s[/b].\nYour garden kept blooming and the critters kept busy:\n\n[font_size=26][color=#a06a00][b]+%s gold[/b][/color][/font_size]\n[color=#7a5a44](%d harvests)[/color][/center]" % [
		FM.fmt_time(res["seconds"]), FM.fmt(res["gold"]), res["harvests"]], 16)
	v.add_child(r)
	var ok := UIKit.button("Yay!", Vector2(0, 44), 18)
	ok.pressed.connect(close_modal)
	v.add_child(ok)
	open_modal = m[0]
	Sfx.play("order")


# =============================================================================================
# DEMO + SCREENSHOTS (developer tooling, not used in normal play)
# =============================================================================================
func _setup_demo() -> void:
	seed(7)
	state.prestige_count = 3
	state.season = FM.Season.SPRING
	state.grid_size = 5
	state.build_grid(false)
	state.gold = 2.6e6
	state.run_gold = 1.42e6
	state.lifetime_gold = 9.8e6
	state.scrolls = 6
	for id in ["seed_lava", "seed_vapor", "seed_ice", "prod_lava", "animal_fire", "animal_water", "collect_water",
			"mana_storm", "ladybug", "anti_pest", "lasting_luck"]:
		state.skills[id] = 1
	state.skills["prod_lava"] = 3
	state.discovered[E.LAVA] = true
	state.discovered[E.ICE] = true
	state.fusion_progress[E.VAPOR] = 1140.0
	state.upgrades = {"speed": 12, "value": 15, "can": 9}
	var layout := [E.AIR, E.FIRE, E.AIR, -1, E.WATER,
		E.FIRE, E.LAVA, E.FIRE, E.EARTH, E.WATER,
		E.AIR, E.FIRE, E.ICE, E.WATER, E.EARTH,
		E.EARTH, E.WATER, E.EARTH, E.LAVA, -2,
		E.WATER, E.EARTH, -1, -2, -2]
	for i in layout.size():
		var t: int = layout[i]
		state.cells[i]["vase"] = t != -2
		state.cells[i]["type"] = t if t >= 0 else -1
		state.cells[i]["growth"] = [0.2, 0.5, 0.8, 1.0, 0.95][i % 5]
		if t >= 0:
			state.ever_planted[t] += 3
			state.essences_harvested[t] += 20
			state.gold_by_type[t] += 15000.0 * (1 + i % 3)
	state.cells[6]["growth"] = 1.0
	state.ladybug_time = 95.0
	state.start_infestation()
	state.cells[10]["pest"] = 7.0
	state.orders[0]["have"] = state.orders[0]["need"]


func _screenshot_later() -> void:
	await get_tree().create_timer(1.5).timeout
	match shot_overlay:
		"skills": open_skill_tree()
		"ency": open_encyclopedia()
		"settings": open_settings()
		"prestige": _confirm_prestige()
		"hover":
			hover_idx = 12
			_refresh_highlights()
			_show_slot_tip(12)
			tooltip.position = slots[12].global_position + Vector2(130, 40)
		"plant":
			_set_mode(Mode.PLANT, E.AIR)
			hover_idx = 3
			_refresh_highlights()
			_show_slot_tip(3)
			tooltip.position = slots[3].global_position + Vector2(-340, 120)
	await get_tree().create_timer(1.0).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_path)
	get_tree().quit()
