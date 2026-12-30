extends Node2D
## The playable arena: ground, walls, one-way platforms and all scenery that
## sits at world depth (torii gates, lantern posts, trees).

const GLOW_SIZE := 64
const X_MIN := -200.0
const X_MAX := 3400.0
const CHUNK_W := 480.0

var biome: Dictionary = {}
var _glow: Node2D
var _glow_tex: GradientTexture2D
var _t := 0.0
var _lanterns: Array = []
var _chunks: Array = []
var _ground: Node2D
const LANTERN_X: Array = [250.0, 880.0, 1620.0, 2300.0, 2950.0]
const TREE_X: Array = [160.0, 800.0, 1290.0, 1770.0, 2330.0, 3020.0]


func _ready() -> void:
	z_index = -5
	_build_physics()
	_glow_tex = _make_glow_tex()
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.z_index = 3
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	for i in int(ceil((X_MAX - X_MIN) / CHUNK_W)):
		var chunk := Node2D.new()
		chunk.draw.connect(_draw_chunk.bind(chunk, i))
		add_child(chunk)
		_chunks.append(chunk)
	_ground = Node2D.new()
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	for x in LANTERN_X:
		_lanterns.append(Vector2(x, -128.0))
	for p in G.PLATFORMS:
		_lanterns.append(Vector2(float(p["x"]) + float(p["w"]) * 0.5, float(p["y"]) + 46.0))


static func _make_glow_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	g.add_point(0.35, Color(1.0, 1.0, 1.0, 0.4))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = GLOW_SIZE
	t.height = GLOW_SIZE
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


func _build_physics() -> void:
	var ground := StaticBody2D.new()
	ground.collision_layer = G.LAYER_WORLD
	ground.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(G.ARENA_W + 2000.0, 400.0)
	cs.shape = rect
	cs.position = Vector2(G.ARENA_W * 0.5, 200.0)
	ground.add_child(cs)
	for cx in [-100.0, G.ARENA_W + 100.0]:
		var ws := CollisionShape2D.new()
		var wr := RectangleShape2D.new()
		wr.size = Vector2(200.0, 3000.0)
		ws.shape = wr
		ws.position = Vector2(cx, -1000.0)
		ground.add_child(ws)
	add_child(ground)
	for p in G.PLATFORMS:
		var body := StaticBody2D.new()
		body.collision_layer = G.LAYER_PLATFORM
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(float(p["w"]), 16.0)
		shape.shape = r
		shape.position = Vector2(float(p["x"]) + float(p["w"]) * 0.5, float(p["y"]) + 8.0)
		shape.one_way_collision = true
		body.add_child(shape)
		add_child(body)


func set_biome(b: Dictionary) -> void:
	biome = b
	queue_redraw()
	for chunk in _chunks:
		chunk.queue_redraw()
	_ground.queue_redraw()


func _process(dt: float) -> void:
	_t += dt
	_glow.queue_redraw()


func _draw() -> void:
	pass


## Soil, grass and gates. A child of the arena so it paints over the tree
## trunks, exactly as when everything was drawn by one node.
func _draw_ground() -> void:
	if biome.is_empty():
		return
	var x0 := X_MIN
	var x1 := X_MAX
	var soil: Color = biome["soil"]
	var deep: Color = biome["soil_deep"]
	var grass: Color = biome["grass"]
	var grass_hi: Color = biome["grass_hi"]
	draw_rect(Rect2(x0, 0.0, x1 - x0, 1600.0), soil)
	draw_rect(Rect2(x0, 58.0, x1 - x0, 1542.0), soil.lerp(deep, 0.5))
	draw_rect(Rect2(x0, 150.0, x1 - x0, 1450.0), deep)
	draw_rect(Rect2(x0, -2.0, x1 - x0, 13.0), grass)
	draw_rect(Rect2(x0, -2.0, x1 - x0, 4.0), grass_hi)
	_draw_torii(96.0)
	_draw_torii(G.ARENA_W - 96.0)


## Scenery of one horizontal slice. Each slice is its own canvas item, so the
## renderer skips the parts of the arena that are off screen.
func _draw_chunk(ci: Node2D, idx: int) -> void:
	if biome.is_empty():
		return
	var lo := X_MIN + idx * CHUNK_W
	var hi := lo + CHUNK_W
	var wood: Color = biome["wood"]
	var wood_hi: Color = biome["wood_hi"]
	var wood_d: Color = biome["wood_dark"]
	var light: Color = biome["light"]
	var stormy: bool = String(biome["id"]) == "storm"
	var grass: Color = biome["grass"]
	var grass_hi: Color = biome["grass_hi"]

	# --- trees behind everything ---
	for i in TREE_X.size():
		var tx := float(TREE_X[i])
		if tx + 220.0 >= lo and tx - 220.0 <= hi:
			_draw_tree(ci, tx, i, stormy)

	# --- soil marks and grass ---
	var n := int((X_MAX - X_MIN) / 64.0)
	for i in n:
		var px := X_MIN + i * 64.0 + G.hashf(i) * 36.0
		if px < lo or px >= hi:
			continue
		var py := 20.0 + G.hashf(i + 0.5) * 70.0
		if stormy:
			ci.draw_rect(Rect2(px, py, 54.0, 26.0), Color(1.0, 1.0, 1.0, 0.05))
			ci.draw_rect(Rect2(px, py + 26.0, 54.0, 2.0), Color(0.0, 0.0, 0.0, 0.25))
		else:
			ci.draw_rect(Rect2(px, py, 24.0 + G.hashf(i + 2.0) * 34.0, 4.0), Color(0.0, 0.0, 0.0, 0.18))
	if not stormy:
		var m := int((X_MAX - X_MIN) / 19.0)
		for i in m:
			var gx := X_MIN + i * 19.0 + G.hashf(i * 1.7) * 10.0
			if gx < lo or gx >= hi:
				continue
			var gh := 6.0 + G.hashf(i * 2.3) * 10.0
			ci.draw_colored_polygon(PackedVector2Array([Vector2(gx - 4.0, -1.0), Vector2(gx, -1.0 - gh), Vector2(gx + 4.0, -1.0)]), grass_hi if i % 3 == 0 else grass)
	else:
		var m2 := int((X_MAX - X_MIN) / 90.0)
		for i in m2:
			var tx2 := X_MIN + i * 90.0
			if tx2 < lo or tx2 >= hi:
				continue
			ci.draw_rect(Rect2(tx2, -2.0, 2.0, 13.0), Color(0.0, 0.0, 0.0, 0.3))

	# --- platforms ---
	for p in G.PLATFORMS:
		var px2: float = p["x"]
		var py: float = p["y"]
		var pw: float = p["w"]
		if px2 + pw + 10.0 < lo or px2 - 10.0 > hi:
			continue
		ci.draw_rect(Rect2(px2 + 18.0, py + 10.0, 11.0, -py - 10.0), wood_d)
		ci.draw_rect(Rect2(px2 + pw - 29.0, py + 10.0, 11.0, -py - 10.0), wood_d)
		ci.draw_line(Vector2(px2 + 23.0, py + 44.0), Vector2(px2 + pw - 23.0, py + 44.0), wood_d, 5.0)
		ci.draw_rect(Rect2(px2 - 6.0, py, pw + 12.0, 15.0), wood)
		ci.draw_rect(Rect2(px2 - 6.0, py, pw + 12.0, 4.0), wood_hi)
		ci.draw_rect(Rect2(px2 - 6.0, py + 11.0, pw + 12.0, 4.0), wood_d)
		var k := int(px2) + 16
		while k < int(px2 + pw):
			ci.draw_rect(Rect2(k, py + 5.0, 2.0, 6.0), Color(0.0, 0.0, 0.0, 0.25))
			k += 30
		var rl := Vector2(px2 + 10.0, py - 24.0)
		var rr := Vector2(px2 + pw - 10.0, py - 24.0)
		ci.draw_rect(Rect2(rl.x - 3.0, py - 26.0, 6.0, 26.0), wood_d)
		ci.draw_rect(Rect2(rr.x - 3.0, py - 26.0, 6.0, 26.0), wood_d)
		var rope := PackedVector2Array()
		for i in 13:
			var u := float(i) / 12.0
			rope.append(rl.lerp(rr, u) + Vector2(0.0, sin(u * PI) * 13.0))
		ci.draw_polyline(rope, Color("c9a46a"), 2.0, true)
		# hanging lantern
		var lx := px2 + pw * 0.5
		ci.draw_line(Vector2(lx, py + 14.0), Vector2(lx, py + 32.0), Color(0.0, 0.0, 0.0, 0.6), 2.0)
		ci.draw_rect(Rect2(lx - 9.0, py + 32.0, 18.0, 24.0), light.darkened(0.25))
		ci.draw_rect(Rect2(lx - 9.0, py + 32.0, 18.0, 24.0), Color(0.07, 0.04, 0.1), false, 2.0)
		ci.draw_rect(Rect2(lx - 11.0, py + 30.0, 22.0, 4.0), Color(0.07, 0.04, 0.1))
		ci.draw_rect(Rect2(lx - 11.0, py + 54.0, 22.0, 4.0), Color(0.07, 0.04, 0.1))

	# --- lantern posts ---
	for lx2 in LANTERN_X:
		if lx2 + 40.0 < lo or lx2 - 6.0 > hi:
			continue
		ci.draw_rect(Rect2(lx2 - 4.0, -150.0, 8.0, 150.0), wood_d)
		ci.draw_rect(Rect2(lx2 - 4.0, -150.0, 30.0, 6.0), wood_d)
		ci.draw_line(Vector2(lx2 + 22.0, -144.0), Vector2(lx2 + 22.0, -138.0), Color(0.0, 0.0, 0.0, 0.6), 2.0)
		ci.draw_rect(Rect2(lx2 + 12.0, -138.0, 20.0, 26.0), light.darkened(0.2))
		ci.draw_rect(Rect2(lx2 + 12.0, -138.0, 20.0, 26.0), Color(0.07, 0.04, 0.1), false, 2.0)
		ci.draw_rect(Rect2(lx2 + 10.0, -141.0, 24.0, 4.0), Color(0.07, 0.04, 0.1))
		ci.draw_rect(Rect2(lx2 + 10.0, -112.0, 24.0, 4.0), Color(0.07, 0.04, 0.1))


func _draw_tree(ci: Node2D, x: float, i: int, stormy: bool) -> void:
	var near: Color = biome["near"]
	var accent: Color = biome["accent"]
	var h := 190.0 + G.hashf(i * 4.1) * 120.0
	var bid: String = biome["id"]
	if bid == "night":
		for j in 5:
			var bx := x + (j - 2) * 26.0 + G.hashf(i * 9.0 + j) * 12.0
			var bh := h + 60.0 + G.hashf(i * 3.0 + j * 7.0) * 160.0
			var lean := (G.hashf(i + j * 13.0) - 0.5) * 30.0
			ci.draw_colored_polygon(PackedVector2Array([Vector2(bx - 6.0, 0.0), Vector2(bx - 5.0 + lean, -bh), Vector2(bx + 5.0 + lean, -bh), Vector2(bx + 6.0, 0.0)]), near)
			for k in 4:
				var ly := -bh + 30.0 + k * 46.0
				var dir := 1.0 if (k + j) % 2 == 0 else -1.0
				ci.draw_colored_polygon(PackedVector2Array([Vector2(bx + lean * 0.8, ly), Vector2(bx + lean * 0.8 + dir * 34.0, ly + 16.0), Vector2(bx + lean * 0.8 + dir * 6.0, ly + 20.0)]), near)
		return
	ci.draw_rect(Rect2(x - 9.0, -h, 18.0, h), near)
	if stormy:
		for k in 5:
			var ang := -PI * 0.5 + (k - 2) * 0.42
			var tip := Vector2(x, -h + 20.0) + Vector2(cos(ang), sin(ang)) * (90.0 + G.hashf(i + k) * 60.0)
			ci.draw_line(Vector2(x, -h + 20.0), tip, near, 6.0, true)
			ci.draw_line(tip, tip + Vector2(cos(ang + 0.5), sin(ang + 0.5)) * 40.0, near, 3.0, true)
		# banner pole
		ci.draw_rect(Rect2(x + 40.0, -210.0, 6.0, 210.0), near)
		var sway := sin(_t * 3.0 + i) * 6.0
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x + 46.0, -206.0), Vector2(x + 96.0 + sway, -196.0), Vector2(x + 90.0 + sway, -160.0), Vector2(x + 46.0, -166.0)]), accent.darkened(0.35))
		return
	for j in 5:
		var cx := x + (j - 2) * 34.0 + G.hashf(i * 5.0 + j) * 18.0
		var cy := -h - 10.0 + G.hashf(i * 2.0 + j * 3.0) * 60.0 - (2 - absi(j - 2)) * 22.0
		var cr := 44.0 + G.hashf(i + j * 11.0) * 26.0
		ci.draw_circle(Vector2(cx, cy), cr, near)
		ci.draw_circle(Vector2(cx - cr * 0.25, cy - cr * 0.3), cr * 0.55, near.lerp(accent.darkened(0.45), 0.35))


func _draw_torii(x: float) -> void:
	var red := Color("b3261e")
	var dark := Color("1a0d0d")
	draw_rect(Rect2(x - 64.0, -214.0, 15.0, 214.0), red)
	draw_rect(Rect2(x + 49.0, -214.0, 15.0, 214.0), red)
	draw_rect(Rect2(x - 76.0, -178.0, 152.0, 13.0), red)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 100.0, -208.0), Vector2(x - 94.0, -226.0), Vector2(x + 94.0, -226.0), Vector2(x + 100.0, -208.0)]), dark)
	draw_rect(Rect2(x - 88.0, -211.0, 176.0, 8.0), red)


func _draw_glow() -> void:
	if biome.is_empty():
		return
	var light: Color = biome["light"]
	for i in _lanterns.size():
		var lp: Vector2 = _lanterns[i]
		var flick := 0.85 + sin(_t * 7.0 + i * 1.7) * 0.08 + sin(_t * 17.0 + i) * 0.05
		var r := 74.0 * flick
		_glow.draw_texture_rect(_glow_tex, Rect2(lp.x - r, lp.y - r, r * 2.0, r * 2.0), false, Color(light, 0.34 * flick))
