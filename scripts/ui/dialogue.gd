extends Control
## Story dialogue: a portrait, a name and a line of text. Tap, click or press
## the jump key to advance; SKIP jumps to the end.

signal finished

const UI = preload("res://scripts/ui/ui_kit.gd")

var _lines: Array = []
var _i := 0
var _shown := 0.0
var _speaker := ""
var _portrait: Control
var _name: Label
var _text: Label
var _hint: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.02, 0.01, 0.04, 0.45)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dimmer)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -36.0
	panel.custom_minimum_size = Vector2(1100.0, 210.0)
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	panel.add_child(row)
	_portrait = Control.new()
	_portrait.custom_minimum_size = Vector2(176.0, 176.0)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.draw.connect(_draw_portrait)
	row.add_child(_portrait)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 4)
	row.add_child(texts)
	_name = UI.label("", 32, G.C_GOLD, UI.display_font(), 6)
	texts.add_child(_name)
	_text = UI.label("", 22, UI.PAPER)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	texts.add_child(_text)
	_hint = UI.label("TAP or press SPACE to continue", 14, UI.MUTED)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	texts.add_child(_hint)

	var skip := UI.button("SKIP", 22, Vector2(120.0, 42.0))
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -160.0
	skip.offset_right = -40.0
	skip.offset_top = 36.0
	skip.offset_bottom = 78.0
	skip.pressed.connect(_finish)
	add_child(skip)


func play(lines: Array) -> void:
	_lines = lines
	_i = 0
	show()
	UI.fade_in(self)
	_show_line()


func _show_line() -> void:
	_speaker = String(_lines[_i][0])
	_name.text = UI.speaker_name(_speaker)
	_text.text = String(_lines[_i][1])
	_shown = 0.0
	_text.visible_characters = 0
	_portrait.queue_redraw()


func _process(dt: float) -> void:
	if not visible:
		return
	_shown += dt * 80.0
	_text.visible_characters = mini(_text.text.length(), int(_shown))
	_hint.modulate.a = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)


func _draw_portrait() -> void:
	var s := _portrait.size
	if _speaker == "narrator" or _speaker == "":
		_portrait.draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 1.0, 1.0, 0.05))
		_portrait.draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 1.0, 1.0, 0.2), false, 3.0)
		_portrait.draw_string(UI.kanji_font(), Vector2(0.0, s.y * 0.66), "忍", HORIZONTAL_ALIGNMENT_CENTER, s.x, int(s.y * 0.6), Color(G.C_GOLD, 0.5))
		return
	var col: Color = G.C_RED if G.BOSSES.has(_speaker) else G.hero_def(_speaker)["color"]
	UI.draw_avatar(_portrait, _speaker, Rect2(Vector2.ZERO, s), col)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		accept_event()
		_advance()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_accept") or event.is_action_pressed("jump")):
		get_viewport().set_input_as_handled()
		_advance()


func _advance() -> void:
	if _shown < float(_text.text.length()):
		_shown = float(_text.text.length())
		return
	_i += 1
	if _i >= _lines.size():
		_finish()
	else:
		Sfx.play("ui_move", -8.0)
		_show_line()


func _finish() -> void:
	hide()
	finished.emit()
