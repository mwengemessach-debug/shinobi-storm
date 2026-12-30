extends Control
## Story map: six chapters, each ending with a boss. Clearing one unlocks the
## next and, for the first four, a new fighter.

signal chapter_chosen(i: int)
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
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)
	var title := UI.title("STORY", 54, G.C_GOLD, 9)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var sub := UI.label("Four waves and a boss in every chapter. Clear one to unlock the next.", 16, UI.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	vbox.add_child(grid)
	for i in G.CHAPTERS.size():
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(370.0, 200.0)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(_pick.bind(i))
		var art := Control.new()
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.draw.connect(_draw_card.bind(art, i))
		btn.add_child(art)
		grid.add_child(btn)
		_cards.append(art)

	var back := UI.button("BACK", 26, Vector2(220.0, 50.0))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): back_pressed.emit())
	vbox.add_child(back)


func _pick(i: int) -> void:
	if Save.story < i:
		Sfx.play("fail", -4.0)
		return
	Sfx.play("ui_select", -2.0)
	chapter_chosen.emit(i)


func _refresh() -> void:
	for i in _cards.size():
		var open := Save.story >= i
		var cleared := Save.story > i
		var boss: String = G.boss_avatar(G.boss_for_wave((i + 1) * 5))
		var border := G.C_GOLD if cleared else (G.C_HP if open else Color(1.0, 1.0, 1.0, 0.15))
		var btn: Button = _cards[i].get_parent()
		btn.add_theme_stylebox_override("normal", UI.box(Color(0.09, 0.06, 0.14, 0.95), border, 3 if open else 2, 14, 0.0))
		btn.add_theme_stylebox_override("hover", UI.box(Color(0.15, 0.1, 0.22, 0.97), G.C_GOLD, 3, 14, 0.0))
		btn.add_theme_stylebox_override("pressed", UI.box(Color(0.2, 0.13, 0.28, 0.98), Color.WHITE, 3, 14, 0.0))
		btn.add_theme_stylebox_override("focus", UI.box(Color(0.0, 0.0, 0.0, 0.0), G.C_GOLD, 3, 14, 0.0))
		_cards[i].queue_redraw()


func _draw_card(art: Control, i: int) -> void:
	var ch := G.chapter_def(i)
	var open := Save.story >= i
	var cleared := Save.story > i
	var boss: String = G.boss_avatar(G.boss_for_wave((i + 1) * 5))
	var f := UI.display_font()
	var body := ThemeDB.fallback_font
	UI.draw_avatar(art, boss, Rect2(14.0, 14.0, 172.0, 172.0), G.C_RED, not open)
	var x := 202.0
	art.draw_string(f, Vector2(x, 40.0), "CHAPTER %d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, G.C_GOLD if open else UI.MUTED)
	art.draw_string(f, Vector2(x, 68.0), ch["name"], HORIZONTAL_ALIGNMENT_LEFT, 160.0, 20, Color.WHITE if open else UI.MUTED)
	art.draw_multiline_string(body, Vector2(x, 90.0), ch["sub"], HORIZONTAL_ALIGNMENT_LEFT, 158.0, 12, -1, UI.MUTED)
	var status := "CLEARED" if cleared else ("READY" if open else "LOCKED")
	var scol := G.C_GOLD if cleared else (G.C_HP if open else G.C_RED)
	art.draw_string(f, Vector2(x, 164.0), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, scol)
	if String(ch["reward"]) != "":
		var rh := G.hero_def(ch["reward"])
		art.draw_string(body, Vector2(x, 184.0), "Joins: " + String(rh["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, rh["color"] if open else UI.MUTED)


func open() -> void:
	_refresh()
	show()
	UI.fade_in(self)


func close() -> void:
	hide()
