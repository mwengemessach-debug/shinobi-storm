extends CanvasLayer
## Short cinematic overlays: the versus card before a boss and the cut-in
## strip when a fighter unleashes an ultimate, an awakening or a finisher.

signal versus_done

const UI = preload("res://scripts/ui/ui_kit.gd")

var _canvas: Control
var _kind := ""
var _start := 0
var _t := 0.0
var _dur := 0.0
var _title := ""
var _fighter := ""
var _boss := ""
var _col := Color.WHITE


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw)
	add_child(_canvas)
	hide()


func cut_in(kind: String, fighter_id: String, title: String, col: Color) -> void:
	_kind = kind
	_fighter = fighter_id
	_title = title
	_col = col
	_dur = 1.0 if kind == "finisher" else 0.75
	_start = Time.get_ticks_msec()
	show()


func versus(fighter_id: String, boss_id: String) -> void:
	_kind = "versus"
	_fighter = fighter_id
	_boss = boss_id
	_dur = 2.1
	_start = Time.get_ticks_msec()
	show()


func clear() -> void:
	hide()


func _process(_dt: float) -> void:
	if not visible:
		return
	_t = (Time.get_ticks_msec() - _start) / 1000.0
	_canvas.queue_redraw()
	if _t >= _dur:
		hide()
		if _kind == "versus":
			versus_done.emit()


func _draw() -> void:
	if _kind == "versus":
		_draw_versus(_canvas)
	else:
		_draw_cut_in(_canvas)


func _draw_cut_in(c: Control) -> void:
	var w := c.size.x
	var h := c.size.y
	var a := clampf(_t / 0.07, 0.0, 1.0) * clampf((_dur - _t) / 0.2, 0.0, 1.0)
	var slide := lerpf(-w * 0.3, 0.0, clampf(_t / 0.14, 0.0, 1.0))
	var band := h * 0.36
	var y0 := h * 0.5 - band * 0.5
	var slant := 64.0
	var pts := PackedVector2Array([Vector2(-80.0 + slide, y0 + slant), Vector2(w + 80.0 + slide, y0 - slant),
		Vector2(w + 80.0 + slide, y0 + band - slant), Vector2(-80.0 + slide, y0 + band + slant)])
	c.draw_colored_polygon(pts, Color(0.03, 0.02, 0.06, 0.93 * a))
	c.draw_line(pts[0], pts[1], Color(_col, a), 6.0, true)
	c.draw_line(pts[3], pts[2], Color(_col, a), 6.0, true)
	# speed lines racing along the band
	for i in 30:
		var lx := fposmod(i * 211.0 - _t * 3200.0, w + 500.0) - 250.0 + slide
		var ly := y0 + fposmod(i * 37.0, band) + slant - 2.0 * slant * (lx - slide) / w
		var ll := 120.0 + fposmod(i * 53.0, 260.0)
		c.draw_line(Vector2(lx, ly), Vector2(lx + ll, ly - 2.0 * slant * ll / w), Color(_col, 0.35 * a), 2.0, true)
	# the fighter's eyes
	var tex := UI.avatar(_fighter)
	var strip := Rect2(70.0 + slide, h * 0.5 - 96.0, 470.0, 192.0)
	if tex != null:
		var ts := tex.get_size()
		c.draw_texture_rect_region(tex, strip, Rect2(0.0, ts.y * 0.16, ts.x, ts.y * 0.46), Color(1.0, 1.0, 1.0, a))
	else:
		c.draw_rect(strip, Color(_col, 0.3 * a))
	c.draw_rect(strip, Color(_col, a), false, 4.0)
	# technique name
	var f := UI.display_font()
	var tag := "FINISHING BLOW" if _kind == "finisher" else ("AWAKENING   ·   DOUBLE DAMAGE, SPEED AND ARMOR" if _kind == "mantle" else "ULTIMATE TECHNIQUE")
	c.draw_string_outline(f, Vector2(590.0 + slide, h * 0.5 - 34.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(UI.INK, a))
	c.draw_string(f, Vector2(590.0 + slide, h * 0.5 - 34.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(_col, a))
	c.draw_string_outline(f, Vector2(590.0 + slide, h * 0.5 + 44.0), _title, HORIZONTAL_ALIGNMENT_LEFT, w - 620.0, 70, 12, Color(UI.INK, a))
	c.draw_string(f, Vector2(590.0 + slide, h * 0.5 + 44.0), _title, HORIZONTAL_ALIGNMENT_LEFT, w - 620.0, 70, Color.WHITE)
	if _t < 0.14:
		c.draw_rect(Rect2(0.0, 0.0, w, h), Color(1.0, 1.0, 1.0, 0.5 * (1.0 - _t / 0.14)))


func _draw_versus(c: Control) -> void:
	var w := c.size.x
	var h := c.size.y
	var out := clampf((_dur - _t) / 0.25, 0.0, 1.0)
	c.draw_rect(Rect2(0.0, 0.0, w, h), Color(0.02, 0.01, 0.04, 0.95))
	var k := clampf(_t / 0.4, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	var s := h * 0.52
	var cy := h * 0.5 - s * 0.5 - 20.0
	var lp := Rect2(lerpf(-s, w * 0.5 - s - 110.0, e), cy, s, s)
	var rp := Rect2(lerpf(w, w * 0.5 + 110.0, e), cy, s, s)
	UI.draw_avatar(c, _fighter, lp, G.hero["color"])
	UI.draw_avatar(c, _boss, rp, G.C_RED)
	var f := UI.display_font()
	var left_name: String = G.hero["name"]
	var right_name := G.boss_name(_boss)
	c.draw_string_outline(f, Vector2(lp.position.x, lp.end.y + 44.0), left_name, HORIZONTAL_ALIGNMENT_CENTER, s, 40, 8, UI.INK)
	c.draw_string(f, Vector2(lp.position.x, lp.end.y + 44.0), left_name, HORIZONTAL_ALIGNMENT_CENTER, s, 40, G.hero["color"])
	c.draw_string_outline(f, Vector2(rp.position.x, rp.end.y + 44.0), right_name, HORIZONTAL_ALIGNMENT_CENTER, s, 40, 8, UI.INK)
	c.draw_string(f, Vector2(rp.position.x, rp.end.y + 44.0), right_name, HORIZONTAL_ALIGNMENT_CENTER, s, 40, G.C_RED)
	if _t > 0.45:
		var pop := 1.0 + clampf(1.0 - (_t - 0.45) / 0.18, 0.0, 1.0) * 1.4
		var jx := sin(_t * 90.0) * 5.0 * clampf(1.0 - (_t - 0.45) / 0.5, 0.0, 1.0)
		c.draw_set_transform(Vector2(w * 0.5 + jx, h * 0.5 - 6.0), -0.08, Vector2(pop, pop))
		c.draw_string_outline(f, Vector2(-200.0, 46.0), "VS", HORIZONTAL_ALIGNMENT_CENTER, 400, 150, 22, UI.INK)
		c.draw_string(f, Vector2(-200.0, 46.0), "VS", HORIZONTAL_ALIGNMENT_CENTER, 400, 150, G.C_GOLD)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if out < 1.0:
		c.draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.0, 1.0 - out))
