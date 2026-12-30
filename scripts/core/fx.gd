extends Node2D
## Particle and effect renderer.
##
## Two instances of this node live in the world: one drawn with normal
## blending (smoke, debris, leaves) and one with additive blending (flames,
## sparks, glows, slashes, lightning). Every effect is a plain dictionary in
## `parts`, updated in `tick` and drawn in `_draw`.

const MAX_PARTS := 900

var additive := false
var parts: Array = []
var _glow_tex: GradientTexture2D


func _ready() -> void:
	if additive:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat
	_glow_tex = _make_glow()


static func _make_glow() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	g.add_point(0.35, Color(1.0, 1.0, 1.0, 0.45))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 64
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


func clear() -> void:
	parts.clear()
	queue_redraw()


func add(d: Dictionary) -> void:
	if parts.size() >= MAX_PARTS:
		parts.pop_front()
	var p := {"t": "dot", "x": 0.0, "y": 0.0, "vx": 0.0, "vy": 0.0, "g": 0.0, "drag": 0.0, "life": 0.5,
		"size": 4.0, "col": Color.WHITE, "rot": 0.0, "vr": 0.0, "w": 3.0, "add": additive, "grow": 90.0}
	for k in d.keys():
		p[k] = d[k]
	p["max"] = p["life"]
	parts.append(p)


func tick(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var p: Dictionary = parts[i]
		var life: float = float(p["life"]) - dt
		p["life"] = life
		if life <= 0.0:
			parts.remove_at(i)
		else:
			var dr: float = p["drag"]
			if dr > 0.0:
				var k := maxf(0.0, 1.0 - dr * dt)
				p["vx"] = float(p["vx"]) * k
				p["vy"] = float(p["vy"]) * k
			p["vy"] = float(p["vy"]) + float(p["g"]) * dt
			p["x"] = float(p["x"]) + float(p["vx"]) * dt
			p["y"] = float(p["y"]) + float(p["vy"]) * dt
			p["rot"] = float(p["rot"]) + float(p["vr"]) * dt
			if p["t"] == "leaf":
				p["vx"] = float(p["vx"]) + sin(float(p["rot"]) * 2.0 + float(p["x"]) * 0.01) * 60.0 * dt
				if float(p["y"]) > 6.0 and float(p["g"]) > 0.0:
					p["y"] = 6.0
					p["vx"] = 0.0
					p["vy"] = 0.0
					p["vr"] = 0.0
					p["g"] = 0.0
					p["life"] = minf(life, 1.5)
					p["max"] = maxf(float(p["max"]), 1.5)
			elif p["t"] == "debris" and float(p["y"]) > 0.0 and float(p["vy"]) > 0.0:
				p["y"] = 0.0
				p["vy"] = float(p["vy"]) * -0.35
				p["vx"] = float(p["vx"]) * 0.6
		i -= 1
	queue_redraw()


func _draw() -> void:
	for p in parts:
		if bool(p["add"]) != additive:
			continue
		var a := clampf(float(p["life"]) / float(p["max"]), 0.0, 1.0)
		var col: Color = p["col"]
		var x: float = p["x"]
		var y: float = p["y"]
		var s: float = p["size"]
		var w: float = p["w"]
		match String(p["t"]):
			"smoke":
				draw_circle(Vector2(x, y), s * (1.0 + (1.0 - a) * 1.4), Color(col, col.a * a * 0.7), true, -1.0, true)
			"dot":
				draw_circle(Vector2(x, y), s * (0.4 + a * 0.6), Color(col, col.a * a), true, -1.0, true)
			"spark":
				draw_line(Vector2(x, y), Vector2(x - float(p["vx"]) * 0.035, y - float(p["vy"]) * 0.035), Color(col, a), s, true)
			"flame":
				var fs := s * (0.5 + a * 0.7) * 2.2
				draw_texture_rect(_glow_tex, Rect2(x - fs, y - fs, fs * 2.0, fs * 2.0), false, Color(col, a))
			"glow":
				draw_texture_rect(_glow_tex, Rect2(x - s, y - s, s * 2.0, s * 2.0), false, Color(col, a))
			"ring":
				draw_arc(Vector2(x, y), s + (1.0 - a) * float(p["grow"]), 0.0, TAU, 48, Color(col, a), maxf(1.0, w * a), true)
			"slash":
				_slash(Vector2(x, y), s, float(p["a0"]), float(p["a1"]), w, Color(col, a))
			"leaf":
				draw_set_transform(Vector2(x, y), float(p["rot"]), Vector2(1.0, 0.5))
				draw_circle(Vector2.ZERO, s, Color(col, minf(1.0, a * 3.0)), true, -1.0, true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"bolt":
				var pts: PackedVector2Array = p["pts"]
				if pts.size() > 1:
					draw_polyline(pts, Color(col, a), w, true)
					draw_polyline(pts, Color(1.0, 1.0, 1.0, a), maxf(1.0, w * 0.35), true)
			"debris":
				draw_set_transform(Vector2(x, y), float(p["rot"]), Vector2.ONE)
				draw_rect(Rect2(-s, -s * 0.6, s * 2.0, s * 1.2), Color(col, minf(1.0, a * 2.0)))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"streak":
				draw_line(Vector2(x, y), Vector2(x + float(p["vx"]) * 0.035, y + float(p["vy"]) * 0.035), Color(col, col.a * a), s, true)


func _slash(c: Vector2, r: float, a0: float, a1: float, w: float, col: Color) -> void:
	var n := 14
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in range(n + 1):
		var t := float(i) / float(n)
		var ang := lerpf(a0, a1, t)
		var dir := Vector2(cos(ang), sin(ang))
		var thick := w * sin(PI * t)
		outer.append(c + dir * (r + thick * 0.5))
		inner.append(c + dir * (r - thick * 0.5))
	var pts := outer.duplicate()
	for i in range(n, -1, -1):
		pts.append(inner[i])
	if Geometry2D.triangulate_polygon(pts).is_empty():
		return
	draw_colored_polygon(pts, col)
	draw_polyline(outer, Color(1.0, 1.0, 1.0, col.a), 2.5, true)


# ---------------------------------------------------------------------------
# effect helpers
# ---------------------------------------------------------------------------
func puff(x: float, y: float, n := 12, col := Color(0.92, 0.9, 0.96), spread := 1.0) -> void:
	for i in n:
		add({"t": "smoke", "x": x + randf_range(-16.0, 16.0) * spread, "y": y + randf_range(-34.0, 4.0) * spread,
			"vx": randf_range(-170.0, 170.0) * spread, "vy": randf_range(-210.0, 20.0), "drag": 3.2,
			"life": randf_range(0.35, 0.75), "size": randf_range(11.0, 22.0) * spread, "col": col, "add": false})


func dust(x: float, y: float, n := 6, col := Color(0.8, 0.75, 0.72, 0.8)) -> void:
	for i in n:
		add({"t": "smoke", "x": x + randf_range(-10.0, 10.0), "y": y - 3.0, "vx": randf_range(-120.0, 120.0), "vy": randf_range(-50.0, -10.0),
			"drag": 3.5, "life": randf_range(0.25, 0.5), "size": randf_range(6.0, 11.0), "col": col, "add": false})


func sparks(x: float, y: float, n: int, col_a := Color("fff6c2"), col_b := Color("ffb13b"), speed := 600.0) -> void:
	for i in n:
		var a := randf() * TAU
		var sp := randf_range(0.3, 1.0) * speed
		add({"t": "spark", "x": x, "y": y, "vx": cos(a) * sp, "vy": sin(a) * sp, "drag": 5.0,
			"life": randf_range(0.14, 0.34), "size": randf_range(2.0, 3.6), "col": col_a if randf() < 0.5 else col_b, "add": true})


func ring(x: float, y: float, r: float, grow: float, col: Color, life := 0.4, w := 5.0, add := true) -> void:
	add({"t": "ring", "x": x, "y": y, "size": r, "grow": grow, "col": col, "life": life, "w": w, "add": add})


func flame(x: float, y: float, vx: float, vy: float, life: float, size: float, col: Color) -> void:
	add({"t": "flame", "x": x, "y": y, "vx": vx, "vy": vy, "life": life, "size": size, "col": col, "add": true})


func glow(x: float, y: float, r: float, col: Color, life := 0.25) -> void:
	add({"t": "glow", "x": x, "y": y, "size": r, "col": col, "life": life, "add": true})


func slash(x: float, y: float, r: float, a0: float, a1: float, col: Color, life := 0.16, w := 28.0) -> void:
	add({"t": "slash", "x": x, "y": y, "size": r, "a0": a0, "a1": a1, "w": w, "col": col, "life": life, "add": true})


func bolt(a: Vector2, b: Vector2, col: Color, w := 5.0, life := 0.16) -> void:
	var pts := PackedVector2Array([a])
	var segs := maxi(3, int(a.distance_to(b) / 46.0))
	var dir := (b - a).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	for i in range(1, segs):
		var t := float(i) / float(segs)
		pts.append(a.lerp(b, t) + nrm * randf_range(-22.0, 22.0))
	pts.append(b)
	add({"t": "bolt", "x": 0.0, "y": 0.0, "pts": pts, "col": col, "w": w, "life": life, "add": true})


func debris(x: float, y: float, n: int, col: Color, speed := 500.0) -> void:
	for i in n:
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		var sp := randf_range(0.35, 1.0) * speed
		add({"t": "debris", "x": x, "y": y, "vx": cos(a) * sp, "vy": sin(a) * sp, "g": 2200.0, "life": randf_range(0.5, 1.0),
			"size": randf_range(3.0, 7.0), "col": col, "rot": randf() * TAU, "vr": randf_range(-14.0, 14.0), "add": false})


func leaf(x: float, y: float, vx: float, vy: float, col: Color, size: float, life: float) -> void:
	add({"t": "leaf", "x": x, "y": y, "vx": vx, "vy": vy, "g": 30.0, "life": life, "size": size, "col": col,
		"rot": randf() * TAU, "vr": randf_range(-3.0, 3.0), "add": false})
