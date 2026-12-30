extends Control
## Boon selection: three cards, pick one after every wave.

signal chosen(id: String)

const UI = preload("res://scripts/ui/ui_kit.gd")

var _cards: HBoxContainer
var _sub: Label
var _player: Node2D = null
var _options: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.02, 0.01, 0.04, 0.55)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	center.add_child(vbox)
	var title := UI.title("CHOOSE A BOON", 66, G.C_GOLD, 10)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	_sub = UI.label("", 18, UI.MUTED, null, 4)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_sub)
	_cards = HBoxContainer.new()
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", 22)
	vbox.add_child(_cards)


func open(options: Array, player: Node2D, wave: int) -> void:
	_player = player
	_options = options
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	var first: Button = null
	for b in options:
		var card := _make_card(b)
		_cards.add_child(card)
		if first == null:
			first = card
	_sub.text = "Wave %d cleared   ·   pick one, they stack" % wave
	show()
	UI.fade_in(self)
	if first != null:
		first.grab_focus.call_deferred()


func close() -> void:
	hide()


func _make_card(b: Dictionary) -> Button:
	var col: Color = b["color"]
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(290.0, 350.0)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_stylebox_override("normal", UI.box(Color(0.09, 0.06, 0.14, 0.95), Color(col, 0.55), 2, 16, 0.0))
	btn.add_theme_stylebox_override("hover", UI.box(Color(0.15, 0.1, 0.22, 0.97), G.C_GOLD, 3, 16, 0.0))
	btn.add_theme_stylebox_override("pressed", UI.box(Color(0.2, 0.13, 0.28, 0.98), Color.WHITE, 3, 16, 0.0))
	btn.add_theme_stylebox_override("focus", UI.box(Color(0.0, 0.0, 0.0, 0.0), G.C_GOLD, 4, 16, 0.0))
	var art := Control.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(_draw_card.bind(art, b))
	btn.add_child(art)
	var id: String = b["id"]
	btn.pressed.connect(func(): chosen.emit(id))
	return btn


func _draw_card(art: Control, b: Dictionary) -> void:
	var s := art.size
	var col: Color = b["color"]
	var c := Vector2(s.x * 0.5, 100.0)
	art.draw_circle(c, 64.0, Color(col, 0.16))
	art.draw_arc(c, 64.0, 0.0, TAU, 56, col, 3.0, true)
	art.draw_string(UI.kanji_font(), Vector2(c.x - 50.0, c.y + 28.0), b["glyph"], HORIZONTAL_ALIGNMENT_CENTER, 100, 80, col)
	var f := UI.display_font()
	art.draw_string_outline(f, Vector2(0.0, 214.0), b["name"], HORIZONTAL_ALIGNMENT_CENTER, s.x, 34, 7, UI.INK)
	art.draw_string(f, Vector2(0.0, 214.0), b["name"], HORIZONTAL_ALIGNMENT_CENTER, s.x, 34, Color.WHITE)
	art.draw_multiline_string(ThemeDB.fallback_font, Vector2(22.0, 250.0), b["desc"], HORIZONTAL_ALIGNMENT_CENTER, s.x - 44.0, 18, -1, UI.PAPER)
	var stacks := 0
	if _player != null:
		stacks = _player.boon_stacks(b["id"])
	var max_stacks: int = b["max"]
	var gap := 20.0
	var x0 := s.x * 0.5 - (max_stacks - 1) * gap * 0.5
	for i in max_stacks:
		var p := Vector2(x0 + i * gap, s.y - 34.0)
		if i < stacks:
			art.draw_circle(p, 6.0, col)
		else:
			art.draw_arc(p, 6.0, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.45), 2.0, true)
	if stacks >= max_stacks - 1:
		art.draw_string(ThemeDB.fallback_font, Vector2(0.0, s.y - 54.0), "LAST STACK", HORIZONTAL_ALIGNMENT_CENTER, s.x, 12, G.C_GOLD)
