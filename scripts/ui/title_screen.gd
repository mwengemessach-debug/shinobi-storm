extends Control
## Main menu: the game modes on the left, the active fighter on the right.

signal story_pressed
signal towers_pressed
signal trial_pressed
signal roster_pressed
signal training_pressed
signal feats_pressed
signal settings_pressed
signal howto_pressed
signal quit_pressed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _begin: Button
var _portrait: Control
var _name: Label
var _title: Label
var _quote: Label
var _scrolls: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.01, 0.06, 0.42)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 34)
	add_child(margin)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)

	var logo := HBoxContainer.new()
	logo.add_theme_constant_override("separation", 20)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(logo)
	logo.add_child(_logo_word("SHINOBI", Color.WHITE))
	logo.add_child(_logo_word("STORM", G.C_GOLD))
	left.add_child(UI.label("LEGENDS OF THE GALE   ·   SWORDS, AXES AND STORMS", 17, UI.MUTED, null, 4))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 26.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(gap)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(cols)
	var col_a := VBoxContainer.new()
	col_a.add_theme_constant_override("separation", 8)
	cols.add_child(col_a)
	var col_b := VBoxContainer.new()
	col_b.add_theme_constant_override("separation", 8)
	cols.add_child(col_b)

	_begin = _add_button(col_a, "STORY", 34, Vector2(250.0, 62.0))
	_begin.pressed.connect(func(): story_pressed.emit())
	_add_button(col_a, "TOWERS", 24, Vector2(250.0, 46.0)).pressed.connect(func(): towers_pressed.emit())
	_add_button(col_a, "DAILY TRIAL", 24, Vector2(250.0, 46.0)).pressed.connect(func(): trial_pressed.emit())
	_add_button(col_a, "ROSTER", 24, Vector2(250.0, 46.0)).pressed.connect(func(): roster_pressed.emit())
	_add_button(col_b, "TRAINING", 24, Vector2(250.0, 46.0)).pressed.connect(func(): training_pressed.emit())
	_add_button(col_b, "FEATS", 24, Vector2(250.0, 46.0)).pressed.connect(func(): feats_pressed.emit())
	_add_button(col_b, "SETTINGS", 24, Vector2(250.0, 46.0)).pressed.connect(func(): settings_pressed.emit())
	_add_button(col_b, "HOW TO PLAY", 24, Vector2(250.0, 46.0)).pressed.connect(func(): howto_pressed.emit())
	if not OS.has_feature("web") and not G.touch_mode:
		_add_button(col_b, "QUIT", 24, Vector2(250.0, 46.0)).pressed.connect(func(): quit_pressed.emit())

	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.custom_minimum_size = Vector2(360.0, 0.0)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	_portrait = Control.new()
	_portrait.custom_minimum_size = Vector2(300.0, 300.0)
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_END
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.draw.connect(_draw_portrait)
	right.add_child(_portrait)
	_name = UI.label("", 46, Color.WHITE, UI.display_font(), 8)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_name)
	_title = UI.label("", 18, UI.MUTED, null, 4)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_title)
	_quote = UI.label("", 15, UI.PAPER, null, 4)
	_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quote.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_quote.custom_minimum_size = Vector2(360.0, 0.0)
	right.add_child(_quote)
	_scrolls = UI.label("", 22, G.C_GOLD, UI.display_font(), 5)
	_scrolls.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_scrolls)
	var ver := UI.label("v" + G.GAME_VERSION + "   ·   Godot 4", 13, Color(1.0, 1.0, 1.0, 0.45))
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(ver)


func _draw_portrait() -> void:
	UI.draw_avatar(_portrait, G.hero["id"], Rect2(Vector2.ZERO, _portrait.size), G.hero["color"])


func _logo_word(text: String, col: Color) -> Label:
	var l := UI.title(text, 104, col, 14)
	var ls := l.label_settings
	ls.shadow_color = Color(0.64, 0.23, 0.0, 0.9)
	ls.shadow_size = 0
	ls.shadow_offset = Vector2(0.0, 7.0)
	return l


func _add_button(parent: Control, text: String, size: int, min_size: Vector2) -> Button:
	var b := UI.button(text, size, min_size)
	parent.add_child(b)
	return b


func open() -> void:
	var h: Dictionary = G.hero
	_name.text = h["name"]
	_name.add_theme_color_override("font_color", h["color"])
	_title.text = "%s   ·   %s" % [h["title"], G.weapon_def(h["weapon"])["name"]]
	_quote.text = "\"" + String(h["quote"]) + "\""
	_scrolls.text = "SCROLLS  %d" % Save.scrolls
	_portrait.queue_redraw()
	show()
	UI.fade_in(self)
	_begin.grab_focus.call_deferred()


func close() -> void:
	hide()
