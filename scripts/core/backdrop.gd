extends Node2D
## Parallax backdrop, drawn in screen space inside its own CanvasLayer.
##
## The sky is a painted texture; everything in front of it (ridges, village,
## bamboo, castle walls, trees) is generated procedurally per biome and cached
## as simple polygons, so the whole scene scrolls at different depths.

var biome: Dictionary = {}
var cam_x := 0.0
var view_w := 1280.0
var view_h := 720.0
var ground_screen_y := 630.0

var _t := 0.0
var _flash := 0.0
var _sky: Texture2D
var _layers: Array = []
const FACTORS: Array = [0.08, 0.2, 0.38, 0.72]


func set_biome(b: Dictionary) -> void:
	biome = b
	_sky = null
	var path: String = b.get("sky", "")
	if path != "" and ResourceLoader.exists(path):
		_sky = load(path)
	_build()
	queue_redraw()


func flash(v := 1.0) -> void:
	_flash = maxf(_flash, v)


func _process(dt: float) -> void:
	_t += dt
	_flash = maxf(0.0, _flash - dt * 3.2)
	queue_redraw()


func _draw() -> void:
	if biome.is_empty():
		return
	var fog: Color = biome["light"].lerp(biome["far"], 0.55)
	if _sky != null:
		var aspect := float(_sky.get_width()) / float(_sky.get_height())
		var sh := view_h * 1.06
		var sw := sh * aspect
		if sw < view_w + 120.0:
			sw = view_w + 120.0
			sh = sw / aspect
		var sx := (view_w - sw) * 0.5 - cam_x * 0.02
		var sy := -ground_screen_y - (sh - view_h) * 0.6
		draw_texture_rect(_sky, Rect2(sx, sy, sw, sh), false)
	else:
		draw_rect(Rect2(0.0, -ground_screen_y, view_w, view_h), biome["far"])
	if _flash > 0.0:
		draw_rect(Rect2(0.0, -ground_screen_y, view_w, view_h), Color(0.86, 0.86, 1.0, _flash * 0.42))
	for li in _layers.size():
		var layer: Array = _layers[li]
		_draw_layer(layer, float(FACTORS[li]))
		if li == 1 or li == 2:
			_fog(-70.0 - li * 16.0, 0.10 if li == 1 else 0.13, 9.0 + li * 5.0, fog)


func _draw_layer(items: Array, f: float) -> void:
	draw_set_transform(Vector2(-cam_x * f, 0.0), 0.0, Vector2.ONE)
	var lo := cam_x * f - 80.0
	var hi := cam_x * f + view_w + 80.0
	for it in items:
		if float(it["x1"]) < lo or float(it["x0"]) > hi or not bool(it["ok"]):
			continue
		if bool(it["lit"]):
			var c: Color = it["col"]
			draw_rect(it["rect"], Color(c, 0.72 + 0.2 * sin(_t * 2.6 + float(it["x0"]) * 0.05)))
		elif bool(it.get("circle", false)):
			draw_circle(it["c"], float(it["r"]), it["col"])
		else:
			draw_colored_polygon(it["pts"], it["col"])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _fog(y: float, alpha: float, speed: float, col: Color) -> void:
	for i in 5:
		var fx := fposmod(i * 520.0 + _t * speed - cam_x * 0.3, view_w + 900.0) - 450.0
		draw_set_transform(Vector2(fx, y + sin(_t * 0.7 + i) * 9.0), 0.0, Vector2(4.6, 0.3))
		draw_circle(Vector2.ZERO, 110.0, Color(col, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------------------
# procedural generation
# ---------------------------------------------------------------------------
func _build() -> void:
	_layers.clear()
	var far: Color = biome["far"]
	var mid: Color = biome["mid"]
	var near: Color = biome["near"]
	var light: Color = biome["light"]
	var accent: Color = biome["accent"]
	var stormy: bool = String(biome["id"]) == "storm"
	_layers.append(_ridge(0.08, 70.0, 120.0, 0.004, 1.0, far))
	_layers.append(_ridge(0.2, 24.0, 86.0, 0.008, 5.0, far.lerp(mid, 0.55), stormy))
	match String(biome["id"]):
		"dusk":
			_layers.append(_village(0.38, mid, light))
			_layers.append(_trees(0.72, near, light, accent))
		"night":
			_layers.append(_bamboo(0.38, mid, light, 0.78))
			_layers.append(_bamboo(0.72, near, light, 1.3))
		_:
			_layers.append(_castle(0.38, mid, light, accent))
			_layers.append(_roofs(0.72, near, light, accent))


func _poly_item(pts: PackedVector2Array, col: Color) -> Dictionary:
	var x0 := INF
	var x1 := -INF
	for p in pts:
		x0 = minf(x0, p.x)
		x1 = maxf(x1, p.x)
	return {"pts": pts, "col": col, "x0": x0, "x1": x1, "lit": false, "circle": false, "ok": not Geometry2D.triangulate_polygon(pts).is_empty()}


func _rect_item(x: float, y: float, w: float, h: float, col: Color) -> Dictionary:
	return _poly_item(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), col)


func _circle_item(c: Vector2, r: float, col: Color) -> Dictionary:
	return {"c": c, "r": r, "col": col, "x0": c.x - r, "x1": c.x + r, "lit": false, "circle": true, "ok": true}


func _lit_item(rect: Rect2, col: Color) -> Dictionary:
	return {"rect": rect, "col": col, "x0": rect.position.x, "x1": rect.end.x, "lit": true, "circle": false, "ok": true}


func _roof_item(cx: float, y: float, w: float, rise: float, col: Color) -> Dictionary:
	return _poly_item(PackedVector2Array([
		Vector2(cx - w * 0.5 - 7.0, y - 3.0), Vector2(cx - w * 0.25, y - rise * 0.5), Vector2(cx, y - rise),
		Vector2(cx + w * 0.25, y - rise * 0.5), Vector2(cx + w * 0.5 + 7.0, y - 3.0),
		Vector2(cx + w * 0.5, y + 6.0), Vector2(cx - w * 0.5, y + 6.0)]), col)


func _torii_item(x: float, s: float, col: Color) -> Array:
	var out: Array = []
	out.append(_rect_item(x - 52.0 * s, -150.0 * s, 12.0 * s, 150.0 * s, col))
	out.append(_rect_item(x + 40.0 * s, -150.0 * s, 12.0 * s, 150.0 * s, col))
	out.append(_rect_item(x - 62.0 * s, -124.0 * s, 124.0 * s, 10.0 * s, col))
	out.append(_rect_item(x - 80.0 * s, -158.0 * s, 160.0 * s, 12.0 * s, col))
	return out


func _ridge(f: float, base: float, amp: float, freq: float, seed: float, col: Color, jagged := false) -> Array:
	var pts := PackedVector2Array()
	var xmax := G.ARENA_W * f + 1900.0
	var x := -500.0
	while x <= xmax:
		var h := amp * (0.55 + 0.3 * sin(x * freq + seed) + 0.15 * sin(x * freq * 3.1 + seed * 2.0))
		if jagged:
			h += (G.hashf(x * 0.37 + seed) - 0.5) * amp * 0.5
		pts.append(Vector2(x, -base - h))
		x += 36.0 if not jagged else 30.0
	pts.append(Vector2(xmax, 200.0))
	pts.append(Vector2(-500.0, 200.0))
	return [_poly_item(pts, col)]


func _village(f: float, col: Color, light: Color) -> Array:
	var items: Array = []
	var x := -320.0
	var i := 0
	var xmax := G.ARENA_W * f + 1800.0
	while x < xmax:
		var h1 := G.hashf(i * 3.1 + 1.0)
		var h2 := G.hashf(i * 5.7 + 2.0)
		var h3 := G.hashf(i * 7.3 + 3.0)
		if i % 6 == 3:
			var pw := 116.0
			var ph := 200.0 + h1 * 60.0
			items.append(_rect_item(x, -ph, pw, ph, col))
			for tier in 3:
				items.append(_roof_item(x + pw * 0.5, -ph + tier * 62.0 + 4.0, pw + 62.0 - tier * 22.0, 22.0, col))
			items.append(_rect_item(x + pw * 0.5 - 3.0, -ph - 44.0, 6.0, 30.0, col))
			items.append(_lit_item(Rect2(x + pw * 0.5 - 9.0, -ph + 30.0, 18.0, 24.0), light))
			items.append(_lit_item(Rect2(x + pw * 0.5 - 9.0, -ph + 92.0, 18.0, 24.0), light))
			x += pw + 40.0
		elif i % 7 == 5:
			items.append_array(_torii_item(x + 70.0, 1.0, col))
			x += 170.0
		else:
			var w := 86.0 + h1 * 64.0
			var hh := 56.0 + h2 * 84.0
			items.append(_rect_item(x, -hh, w, hh, col))
			items.append(_roof_item(x + w * 0.5, -hh, w + 34.0, 26.0, col))
			if h3 > 0.42:
				items.append(_lit_item(Rect2(x + w * 0.22, -hh * 0.64, 13.0, 16.0), light))
			if h3 > 0.78:
				items.append(_lit_item(Rect2(x + w * 0.62, -hh * 0.64, 13.0, 16.0), light))
			x += w + 8.0 + h3 * 40.0
		i += 1
	return items


func _trees(f: float, col: Color, light: Color, accent: Color) -> Array:
	var items: Array = []
	var x := -280.0
	var i := 0
	var xmax := G.ARENA_W * f + 1800.0
	while x < xmax:
		var h := 170.0 + G.hashf(i * 4.1) * 130.0
		items.append(_rect_item(x - 8.0, -h, 16.0, h, col))
		for j in 5:
			var c := Vector2(x + (j - 2) * 32.0 + G.hashf(i * 5.0 + j) * 18.0, -h - 6.0 + G.hashf(i * 2.0 + j * 3.0) * 54.0 - (2 - absi(j - 2)) * 20.0)
			var r := 40.0 + G.hashf(i + j * 11.0) * 24.0
			items.append(_circle_item(c, r, col))
			items.append(_circle_item(c + Vector2(-r * 0.25, -r * 0.3), r * 0.5, col.lerp(accent.darkened(0.5), 0.3)))
		if i % 3 == 1:
			var lx := x + 120.0
			items.append(_rect_item(lx - 5.0, -62.0, 10.0, 62.0, col))
			items.append(_rect_item(lx - 14.0, -84.0, 28.0, 26.0, col))
			items.append(_roof_item(lx, -84.0, 40.0, 16.0, col))
			items.append(_lit_item(Rect2(lx - 6.0, -78.0, 12.0, 14.0), light))
		x += 250.0 + G.hashf(i * 1.9) * 110.0
		i += 1
	return items


func _bamboo(f: float, col: Color, light: Color, s: float) -> Array:
	var items: Array = []
	var x := -300.0
	var i := 0
	var xmax := G.ARENA_W * f + 1800.0
	while x < xmax:
		if i % 9 == 4:
			items.append_array(_torii_item(x + 60.0, 1.1 * s, col))
			x += 190.0 * s
			i += 1
			continue
		if i % 7 == 2:
			var lx := x
			items.append(_rect_item(lx - 6.0 * s, -70.0 * s, 12.0 * s, 70.0 * s, col))
			items.append(_rect_item(lx - 16.0 * s, -96.0 * s, 32.0 * s, 30.0 * s, col))
			items.append(_roof_item(lx, -96.0 * s, 46.0 * s, 18.0 * s, col))
			items.append(_lit_item(Rect2(lx - 7.0 * s, -90.0 * s, 14.0 * s, 16.0 * s), light))
			x += 80.0 * s
			i += 1
			continue
		var bh := (360.0 + G.hashf(i * 3.0) * 240.0) * s
		var lean := (G.hashf(i * 7.0) - 0.5) * 46.0 * s
		var w := (7.0 + G.hashf(i * 5.0) * 5.0) * s
		items.append(_poly_item(PackedVector2Array([Vector2(x - w, 0.0), Vector2(x - w * 0.8 + lean, -bh), Vector2(x + w * 0.8 + lean, -bh), Vector2(x + w, 0.0)]), col))
		for k in 5:
			var ly := -bh + (20.0 + k * 52.0) * s
			var dir := 1.0 if (k + i) % 2 == 0 else -1.0
			var lx2 := x + lean * (1.0 - (20.0 + k * 52.0) * s / bh)
			items.append(_poly_item(PackedVector2Array([Vector2(lx2, ly), Vector2(lx2 + dir * 40.0 * s, ly + 20.0 * s), Vector2(lx2 + dir * 8.0 * s, ly + 26.0 * s)]), col))
		x += (38.0 + G.hashf(i * 2.2) * 30.0) * s
		i += 1
	return items


func _castle(f: float, col: Color, light: Color, accent: Color) -> Array:
	var items: Array = []
	var xmax := G.ARENA_W * f + 1800.0
	items.append(_rect_item(-400.0, -78.0, xmax + 800.0, 78.0, col))
	var cx := -400.0
	while cx < xmax:
		items.append(_rect_item(cx, -98.0, 28.0, 22.0, col))
		cx += 56.0
	var x := -300.0
	var i := 0
	while x < xmax:
		var h := 210.0 + G.hashf(i * 4.1) * 110.0
		if i % 5 == 2:
			var kw := 300.0
			items.append(_rect_item(x, -150.0, kw, 150.0, col))
			items.append(_roof_item(x + kw * 0.5, -150.0, kw + 60.0, 30.0, col))
			items.append(_rect_item(x + 50.0, -250.0, kw - 100.0, 100.0, col))
			items.append(_roof_item(x + kw * 0.5, -250.0, kw - 50.0, 30.0, col))
			items.append(_rect_item(x + 100.0, -330.0, kw - 200.0, 80.0, col))
			items.append(_roof_item(x + kw * 0.5, -330.0, kw - 130.0, 40.0, col))
			for k in 3:
				items.append(_lit_item(Rect2(x + 46.0 + k * 100.0, -110.0, 16.0, 26.0), light))
			for k in 2:
				items.append(_lit_item(Rect2(x + 96.0 + k * 96.0, -214.0, 14.0, 22.0), light))
			x += kw + 60.0
		else:
			var tw := 92.0
			items.append(_rect_item(x, -h, tw, h, col))
			items.append(_roof_item(x + tw * 0.5, -h, tw + 40.0, 34.0, col))
			items.append(_lit_item(Rect2(x + tw * 0.5 - 7.0, -h + 46.0, 14.0, 24.0), light))
			items.append(_rect_item(x + tw + 30.0, -200.0, 5.0, 200.0, col))
			items.append(_poly_item(PackedVector2Array([Vector2(x + tw + 35.0, -198.0), Vector2(x + tw + 82.0, -188.0), Vector2(x + tw + 35.0, -168.0)]), accent.darkened(0.4)))
			x += tw + 150.0 + G.hashf(i * 2.7) * 160.0
		i += 1
	return items


func _roofs(f: float, col: Color, light: Color, accent: Color) -> Array:
	var items: Array = []
	var x := -340.0
	var i := 0
	var xmax := G.ARENA_W * f + 1800.0
	while x < xmax:
		var w := 230.0 + G.hashf(i * 3.3) * 130.0
		var rise := 62.0 + G.hashf(i * 5.1) * 46.0
		var body := 40.0 + G.hashf(i * 6.7) * 60.0
		items.append(_rect_item(x, -body, w, body, col))
		items.append(_roof_item(x + w * 0.5, -body, w + 50.0, rise, col))
		items.append(_poly_item(PackedVector2Array([Vector2(x - 16.0, -body - 6.0), Vector2(x - 30.0, -body - 34.0), Vector2(x + 4.0, -body - 14.0)]), col))
		items.append(_poly_item(PackedVector2Array([Vector2(x + w + 16.0, -body - 6.0), Vector2(x + w + 30.0, -body - 34.0), Vector2(x + w - 4.0, -body - 14.0)]), col))
		if i % 2 == 0:
			items.append(_lit_item(Rect2(x + w * 0.3, -body * 0.7, 18.0, 16.0), light))
		if i % 3 == 1:
			var bx := x + w + 60.0
			items.append(_rect_item(bx - 3.0, -150.0, 6.0, 150.0, col))
			items.append(_poly_item(PackedVector2Array([Vector2(bx + 3.0, -148.0), Vector2(bx + 70.0, -136.0), Vector2(bx + 3.0, -112.0)]), accent.darkened(0.35)))
		if i % 3 == 2:
			var fx := x - 50.0
			items.append(_rect_item(fx - 4.0, -46.0, 8.0, 46.0, col))
			items.append(_poly_item(PackedVector2Array([Vector2(fx - 20.0, -58.0), Vector2(fx + 20.0, -58.0), Vector2(fx + 12.0, -44.0), Vector2(fx - 12.0, -44.0)]), col))
			items.append(_lit_item(Rect2(fx - 11.0, -76.0, 22.0, 18.0), light))
		x += w + 40.0 + G.hashf(i * 1.3) * 90.0
		i += 1
	return items
