extends Control
## Roster: pick the active fighter and read about each one's weapon, style
## and signature techniques. SELECT makes the viewed fighter the active one.

signal back_pressed
signal loadout_pressed
signal selected(id: String)

const UI = preload("res://scripts/ui/ui_kit.gd")

var _tiles := {}
var _detail: Control
var _select: Button
var _view := ""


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
	var title := UI.title("ROSTER", 54, G.C_GOLD, 9)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	vbox.add_child(row)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	row.add_child(grid)
	for h in G.FIGHTERS:
		var id: String = h["id"]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(134.0, 152.0)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(func(): _view_fighter(id))
		var art := Control.new()
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.draw.connect(_draw_tile.bind(art, h))
		btn.add_child(art)
		grid.add_child(btn)
		_tiles[id] = art

	_detail = Control.new()
	_detail.custom_minimum_size = Vector2(640.0, 420.0)
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.draw.connect(_draw_detail)
	row.add_child(_detail)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	vbox.add_child(buttons)
	var back := UI.button("BACK", 24, Vector2(180.0, 52.0))
	back.pressed.connect(func(): back_pressed.emit())
	buttons.add_child(back)
	var loadout := UI.button("LOADOUT", 24, Vector2(200.0, 52.0))
	loadout.pressed.connect(func(): loadout_pressed.emit())
	buttons.add_child(loadout)
	_select = UI.button("SELECT", 30, Vector2(260.0, 56.0))
	_select.pressed.connect(_select_pressed)
	buttons.add_child(_select)


func _view_fighter(id: String) -> void:
	_view = id
	Sfx.play("ui_move", -6.0)
	_refresh()


func _select_pressed() -> void:
	if not G.hero_unlocked(_view):
		Sfx.play("fail", -4.0)
		return
	Save.hero = _view
	Save.save_data()
	G.set_hero(_view)
	Sfx.play("ui_select", -2.0)
	selected.emit(_view)
	_refresh()


func _refresh() -> void:
	for id in _tiles.keys():
		var h := G.hero_def(id)
		var open: bool = G.hero_unlocked(id)
		var active: bool = id == Save.hero
		var viewed: bool = id == _view
		var btn: Button = _tiles[id].get_parent()
		var border := G.C_GOLD if active else (Color.WHITE if viewed else Color(h["color"], 0.4 if open else 0.15))
		btn.add_theme_stylebox_override("normal", UI.box(Color(0.09, 0.06, 0.14, 0.95), border, 4 if (active or viewed) else 2, 12, 0.0))
		btn.add_theme_stylebox_override("hover", UI.box(Color(0.15, 0.1, 0.22, 0.97), border, 4, 12, 0.0))
		btn.add_theme_stylebox_override("pressed", UI.box(Color(0.2, 0.13, 0.28, 0.98), Color.WHITE, 4, 12, 0.0))
		btn.add_theme_stylebox_override("focus", UI.box(Color(0.0, 0.0, 0.0, 0.0), G.C_GOLD, 3, 12, 0.0))
		_tiles[id].queue_redraw()
	var open_now: bool = G.hero_unlocked(_view)
	_select.disabled = not open_now
	_select.text = "SELECT" if open_now else "LOCKED"
	_detail.queue_redraw()


func _draw_tile(art: Control, h: Dictionary) -> void:
	var s := art.size
	var id: String = h["id"]
	var open: bool = G.hero_unlocked(id)
	UI.draw_avatar(art, id, Rect2(7.0, 7.0, s.x - 14.0, s.x - 14.0), h["color"], not open)
	art.draw_string_outline(UI.display_font(), Vector2(0.0, s.y - 9.0), h["name"], HORIZONTAL_ALIGNMENT_CENTER, s.x, 20, 5, UI.INK)
	art.draw_string(UI.display_font(), Vector2(0.0, s.y - 9.0), h["name"], HORIZONTAL_ALIGNMENT_CENTER, s.x, 20,
		h["color"] if open else UI.MUTED)
	if id == Save.hero:
		art.draw_string_outline(UI.display_font(), Vector2(0.0, 26.0), "ACTIVE", HORIZONTAL_ALIGNMENT_CENTER, s.x, 15, 4, UI.INK)
		art.draw_string(UI.display_font(), Vector2(0.0, 26.0), "ACTIVE", HORIZONTAL_ALIGNMENT_CENTER, s.x, 15, G.C_GOLD)
	elif not open:
		art.draw_string_outline(UI.display_font(), Vector2(0.0, 26.0), "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, s.x, 15, 4, UI.INK)
		art.draw_string(UI.display_font(), Vector2(0.0, 26.0), "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, s.x, 15, G.C_RED)


func _draw_detail() -> void:
	var c := _detail
	var h := G.hero_def(_view)
	var w := G.weapon_def(h["weapon"])
	var open: bool = G.hero_unlocked(_view)
	var col: Color = h["color"]
	var f := UI.display_font()
	var body := ThemeDB.fallback_font
	UI.draw_avatar(c, _view, Rect2(0.0, 10.0, 300.0, 300.0), col, not open)
	var x := 324.0
	c.draw_string_outline(f, Vector2(x, 58.0), h["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 56, 9, UI.INK)
	c.draw_string(f, Vector2(x, 58.0), h["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 56, col)
	c.draw_string(body, Vector2(x, 86.0), h["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.MUTED)
	c.draw_string(f, Vector2(x, 118.0), String(w["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, G.C_GOLD)
	c.draw_multiline_string(body, Vector2(x, 144.0), h["style"], HORIZONTAL_ALIGNMENT_LEFT, 310.0, 15, -1, UI.PAPER)
	var bars: Array = [
		["HEALTH", float(h["hp"]) / 150.0], ["SPEED", (float(h["speed"]) - 0.7) / 0.5],
		["POWER", float(w["dmg"]) * float(h["dmg"]) / 1.6], ["CHAKRA", float(h["chakra"]) / 120.0],
	]
	var y := 206.0
	for b in bars:
		c.draw_string(body, Vector2(x, y + 9.0), b[0], HORIZONTAL_ALIGNMENT_LEFT, 70, 11, UI.MUTED)
		c.draw_rect(Rect2(x + 76.0, y, 230.0, 8.0), Color(1.0, 1.0, 1.0, 0.12))
		c.draw_rect(Rect2(x + 76.0, y, 230.0 * clampf(float(b[1]), 0.06, 1.0), 8.0), col)
		y += 15.0
	c.draw_string(f, Vector2(x, 292.0), "SKILL   " + String(h["skill_name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
	c.draw_string(f, Vector2(x, 318.0), "ULTIMATE   " + String(h["ult"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
	if open:
		c.draw_multiline_string(body, Vector2(x, 352.0), "\"" + String(h["quote"]) + "\"", HORIZONTAL_ALIGNMENT_LEFT, 310.0, 15, -1, UI.MUTED)
	else:
		c.draw_multiline_string(body, Vector2(x, 352.0), "Clear chapter %d of the Story to unlock." % int(h["unlock"]), HORIZONTAL_ALIGNMENT_LEFT, 310.0, 16, -1, G.C_RED)
	c.draw_string(body, Vector2(0.0, 334.0), "Reach %d%%   ·   swing speed %d%%" % [
		roundi(float(w["reach"]) * 100.0), roundi(float(w["speed"]) * 100.0)],
		HORIZONTAL_ALIGNMENT_LEFT, 300.0, 13, UI.MUTED)
	c.draw_string(body, Vector2(0.0, 352.0), "Damage %d%%" % roundi(float(w["dmg"]) * float(h["dmg"]) * 100.0),
		HORIZONTAL_ALIGNMENT_LEFT, 300.0, 13, UI.MUTED)


func open() -> void:
	_view = Save.hero
	_refresh()
	show()
	UI.fade_in(self)


func close() -> void:
	hide()
