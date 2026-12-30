extends Control
## Towers: ten floors each, every floor with a modifier and a boss on the
## fifth and the tenth.

signal tower_chosen(i: int)
signal back_pressed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _cards: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.02, 0.01, 0.04, 0.84)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)
	var title := UI.title("TOWERS", 54, G.C_GOLD, 9)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var sub := UI.label("Ten floors, a boss on the fifth and the tenth. Loot on floor 5 and floor 10.", 16, UI.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	vbox.add_child(row)
	for i in G.TOWERS.size():
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(360.0, 330.0)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(_pick.bind(i))
		var art := Control.new()
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.draw.connect(_draw_card.bind(art, i))
		btn.add_child(art)
		row.add_child(btn)
		_cards.append(art)

	var back := UI.button("BACK", 26, Vector2(220.0, 50.0))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): back_pressed.emit())
	vbox.add_child(back)


func _pick(i: int) -> void:
	Sfx.play("ui_select", -2.0)
	tower_chosen.emit(i)


func _refresh() -> void:
	for i in _cards.size():
		var t := G.tower_def(i)
		var col: Color = t["color"]
		var btn: Button = _cards[i].get_parent()
		btn.add_theme_stylebox_override("normal", UI.box(Color(0.09, 0.06, 0.14, 0.95), Color(col, 0.6), 3, 16, 0.0))
		btn.add_theme_stylebox_override("hover", UI.box(Color(0.15, 0.1, 0.22, 0.97), G.C_GOLD, 3, 16, 0.0))
		btn.add_theme_stylebox_override("pressed", UI.box(Color(0.2, 0.13, 0.28, 0.98), Color.WHITE, 3, 16, 0.0))
		btn.add_theme_stylebox_override("focus", UI.box(Color(0.0, 0.0, 0.0, 0.0), G.C_GOLD, 3, 16, 0.0))
		_cards[i].queue_redraw()


func _draw_card(art: Control, i: int) -> void:
	var s := art.size
	var t := G.tower_def(i)
	var col: Color = t["color"]
	var mod: Dictionary = G.MODIFIERS[t["mod"]]
	var done := Save.tower_floor(t["id"])
	var f := UI.display_font()
	var body := ThemeDB.fallback_font
	art.draw_string(f, Vector2(0.0, 50.0), t["name"], HORIZONTAL_ALIGNMENT_CENTER, s.x, 32, col)
	art.draw_string(f, Vector2(0.0, 88.0), mod["name"], HORIZONTAL_ALIGNMENT_CENTER, s.x, 24, G.C_GOLD)
	art.draw_multiline_string(body, Vector2(30.0, 116.0), mod["desc"], HORIZONTAL_ALIGNMENT_CENTER, s.x - 60.0, 16, -1, UI.PAPER)
	for k in 10:
		var p := Vector2(s.x * 0.5 - 4.5 * 26.0 + k * 26.0, 196.0)
		if k == 4 or k == 9:
			art.draw_circle(p, 11.0, Color(G.C_RED, 0.25))
		if k < done:
			art.draw_circle(p, 7.0, col)
		else:
			art.draw_arc(p, 7.0, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.4), 2.0, true)
	art.draw_string(f, Vector2(0.0, 246.0), "FLOOR %d / 10" % done, HORIZONTAL_ALIGNMENT_CENTER, s.x, 30, Color.WHITE)
	var hint := "CLEARED  ·  replay from floor 1" if done >= 10 else ("Continue at floor %d" % (done + 1) if done > 0 else "Start at floor 1")
	art.draw_string(body, Vector2(0.0, 276.0), hint, HORIZONTAL_ALIGNMENT_CENTER, s.x, 15, UI.MUTED)
	art.draw_string(f, Vector2(0.0, 310.0), "ENTER", HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, col)


func open() -> void:
	_refresh()
	show()
	UI.fade_in(self)


func close() -> void:
	hide()
