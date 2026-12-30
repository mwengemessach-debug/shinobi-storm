extends Control
## Training: permanent mastery ranks bought with scrolls earned in runs.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _rows := {}
var _scrolls: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.02, 0.01, 0.04, 0.78)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var parts := UI.menu_panel("TRAINING")
	var panel: PanelContainer = parts[0]
	var vbox: VBoxContainer = parts[1]
	center.add_child(panel)

	var sub := UI.label("Scrolls come from wave ranks, bosses and missions.", 16, UI.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 10)
	vbox.add_child(grid)
	for m in G.MASTERY:
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 0)
		texts.custom_minimum_size = Vector2(330.0, 0.0)
		texts.add_child(UI.label(m["name"], 22, G.C_GOLD, UI.display_font()))
		texts.add_child(UI.label(m["desc"], 14, UI.PAPER))
		grid.add_child(texts)
		var pips := Control.new()
		pips.custom_minimum_size = Vector2(120.0, 30.0)
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.draw.connect(_draw_pips.bind(pips, m))
		grid.add_child(pips)
		var id: String = m["id"]
		var btn := UI.button("BUY", 22, Vector2(140.0, 42.0))
		btn.pressed.connect(_buy.bind(id))
		grid.add_child(btn)
		_rows[id] = {"pips": pips, "btn": btn}

	_scrolls = UI.label("", 26, G.C_ORANGE, UI.display_font(), 5)
	_scrolls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_scrolls)

	var back := UI.button("BACK", 26, Vector2(240.0, 50.0))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): closed.emit())
	vbox.add_child(back)


func _draw_pips(pips: Control, m: Dictionary) -> void:
	var level := int(Save.mastery.get(m["id"], 0))
	var n := int(m["max"])
	var gap := 22.0
	var x0 := pips.size.x * 0.5 - (n - 1) * gap * 0.5
	for i in n:
		var p := Vector2(x0 + i * gap, pips.size.y * 0.5)
		if i < level:
			pips.draw_circle(p, 7.0, G.C_GOLD)
		else:
			pips.draw_arc(p, 7.0, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.4), 2.0, true)


func _buy(id: String) -> void:
	var m: Dictionary = G.mastery_def(id)
	var level := int(Save.mastery.get(id, 0))
	if level >= int(m["max"]):
		return
	var cost: int = m["cost"][level]
	if Save.scrolls < cost:
		Sfx.play("fail", -4.0)
		return
	Save.scrolls -= cost
	Save.mastery[id] = level + 1
	Save.award_feat("mastery")
	Save.save_data()
	Sfx.play("buy", -1.0)
	_refresh()


func _refresh() -> void:
	for m in G.MASTERY:
		var id: String = m["id"]
		var level := int(Save.mastery.get(id, 0))
		var btn: Button = _rows[id]["btn"]
		if level >= int(m["max"]):
			btn.text = "MAXED"
			btn.disabled = true
		else:
			btn.text = "BUY  %d" % int(m["cost"][level])
			btn.disabled = Save.scrolls < int(m["cost"][level])
		_rows[id]["pips"].queue_redraw()
	_scrolls.text = "SCROLLS  %d" % Save.scrolls


func open() -> void:
	_refresh()
	show()
	UI.fade_in(self)


func close() -> void:
	hide()
