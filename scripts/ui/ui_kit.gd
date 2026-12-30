extends RefCounted
## Shared UI helpers: fonts, colours and small widget factories.

const DISPLAY_FONT_PATH := "res://assets/fonts/Bangers-Regular.ttf"
const KANJI_FONT_PATH := "res://assets/fonts/KanjiAccent.ttf"
const INK := Color("120b18")
const GOLD := Color("ffd23a")
const ORANGE := Color("ff7b1c")
const PAPER := Color("f4ead8")
const MUTED := Color("c9bcdc")
const PANEL_BG := Color(0.075, 0.045, 0.115, 0.93)

static var _display: Font = null
static var _kanji: Font = null
static var _theme: Theme = null
static var _avatars := {}


static func display_font() -> Font:
	if _display == null:
		_display = ThemeDB.fallback_font
		if ResourceLoader.exists(DISPLAY_FONT_PATH):
			var f: Font = load(DISPLAY_FONT_PATH)
			if f != null:
				_display = f
	return _display


static func kanji_font() -> Font:
	if _kanji == null:
		_kanji = display_font()
		if ResourceLoader.exists(KANJI_FONT_PATH):
			var f: Font = load(KANJI_FONT_PATH)
			if f != null:
				_kanji = f
	return _kanji


## Portrait texture of a fighter or boss, or null when the file is missing.
static func avatar(id: String) -> Texture2D:
	if not _avatars.has(id):
		var t: Texture2D = null
		var path := "res://assets/avatars/%s.png" % id
		if ResourceLoader.exists(path):
			t = load(path)
		_avatars[id] = t
	return _avatars[id]


## Draws a portrait with a frame, or a tinted initial when it is missing.
static func draw_avatar(ci: CanvasItem, id: String, rect: Rect2, col: Color, locked := false) -> void:
	var t := avatar(id)
	if t != null:
		ci.draw_texture_rect(t, rect, false, Color(0.16, 0.16, 0.22) if locked else Color.WHITE)
	else:
		ci.draw_rect(rect, Color(col, 0.22))
		ci.draw_string(display_font(), Vector2(rect.position.x, rect.position.y + rect.size.y * 0.66), id.substr(0, 1).to_upper(),
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, int(rect.size.y * 0.56), col)
	ci.draw_rect(rect, Color(1.0, 1.0, 1.0, 0.2) if locked else col, false, 3.0)


## Display name of a dialogue speaker: fighter, boss, or "" for the narrator.
static func speaker_name(id: String) -> String:
	if id == "narrator" or id == "":
		return ""
	for h in G.FIGHTERS:
		if h["id"] == id:
			return h["name"]
	if G.BOSSES.has(id):
		return G.BOSSES[id]["name"]
	return id.to_upper()


static func box(bg: Color, border: Color, bw: int, radius: int, pad := 14.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0.0, 3.0)
	return s


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = 18
	t.set_stylebox("normal", "Button", box(Color(0.13, 0.08, 0.2, 0.9), Color("ff7b1c"), 2, 10, 10.0))
	t.set_stylebox("hover", "Button", box(Color(0.24, 0.14, 0.34, 0.95), GOLD, 2, 10, 10.0))
	t.set_stylebox("pressed", "Button", box(ORANGE, Color.WHITE, 2, 10, 10.0))
	t.set_stylebox("focus", "Button", box(Color(0.0, 0.0, 0.0, 0.0), GOLD, 3, 10, 10.0))
	t.set_stylebox("disabled", "Button", box(Color(0.12, 0.1, 0.14, 0.7), Color(0.4, 0.4, 0.45), 2, 10, 10.0))
	t.set_font("font", "Button", display_font())
	t.set_font_size("font_size", "Button", 28)
	t.set_color("font_color", "Button", GOLD)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(0.6, 0.6, 0.6, 0.6))
	t.set_stylebox("panel", "PanelContainer", box(PANEL_BG, Color(1.0, 0.48, 0.11, 0.5), 2, 16, 26.0))
	t.set_stylebox("panel", "Panel", box(PANEL_BG, Color(1.0, 0.48, 0.11, 0.5), 2, 16, 26.0))
	t.set_font("font", "Label", ThemeDB.fallback_font)
	t.set_color("font_color", "Label", PAPER)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.0, 0.0, 0.0, 0.55)
	track.set_corner_radius_all(5)
	track.content_margin_top = 5.0
	track.content_margin_bottom = 5.0
	t.set_stylebox("slider", "HSlider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = ORANGE
	fill.set_corner_radius_all(5)
	fill.content_margin_top = 5.0
	fill.content_margin_bottom = 5.0
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	_theme = t
	return t


## Fades a panel in when it opens (call after show()).
static func fade_in(c: Control, dur := 0.16) -> void:
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(c, "modulate:a", 1.0, dur)


static func label(text: String, size := 20, color := PAPER, font: Font = null, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = font if font != null else ThemeDB.fallback_font
	ls.font_size = size
	ls.font_color = color
	if outline > 0:
		ls.outline_size = outline
		ls.outline_color = INK
	l.label_settings = ls
	return l


static func title(text: String, size := 72, color := GOLD, outline := 10) -> Label:
	return label(text, size, color, display_font(), outline)


static func button(text: String, size := 28, min_size := Vector2(320.0, 54.0)) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", display_font())
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	return b


## A centred column of buttons inside a styled panel.
static func menu_panel(title_text: String, title_color := GOLD) -> Array:
	var panel := PanelContainer.new()
	panel.theme = theme()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)
	if title_text != "":
		var t := title(title_text, 64, title_color)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(t)
	return [panel, vbox]
