extends Node2D
## Collectible drops: ramen (health), scroll (chakra) and storm shards.

var world: Node2D = null
var kind := "ramen"
var vel := Vector2(0.0, -380.0)
var life := 12.0
var on_ground := false
var _t := 0.0


func setup(p_world: Node2D, p_kind: String, pos: Vector2, p_life := 12.0) -> void:
	world = p_world
	kind = p_kind
	global_position = pos
	life = p_life
	_t = randf() * 6.0
	z_index = 4


func tick(dt: float) -> void:
	life -= dt
	_t += dt
	if life <= 0.0:
		queue_free()
		return
	if not on_ground:
		var prev_y := global_position.y
		vel.y += G.GRAVITY * 0.6 * dt
		global_position += vel * dt
		var sy: float = world.surface_at(global_position.x, prev_y, global_position.y, true)
		if sy != INF:
			global_position.y = sy
			vel = Vector2.ZERO
			on_ground = true
	var p: Node2D = world.player
	if not p.dead and absf(p.global_position.x - global_position.x) < 46.0 and absf(p.global_position.y - 50.0 - (global_position.y - 20.0)) < 76.0:
		world.collect_pickup(kind)
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if life < 3.0 and int(life * 8.0) % 2 == 1:
		return
	var bob := sin(_t * 4.0) * 4.0
	draw_set_transform(Vector2(0.0, -16.0 + bob), 0.0, Vector2.ONE)
	var ink := Color("140c1c")
	match kind:
		"ramen":
			draw_circle(Vector2(0.0, -6.0), 30.0, Color(0.5, 1.0, 0.55, 0.14))
			draw_colored_polygon(PackedVector2Array([Vector2(-20.0, -8.0), Vector2(-13.0, 12.0), Vector2(13.0, 12.0), Vector2(20.0, -8.0)]), Color("d42a1e"))
			draw_polyline(PackedVector2Array([Vector2(-20.0, -8.0), Vector2(-13.0, 12.0), Vector2(13.0, 12.0), Vector2(20.0, -8.0), Vector2(-20.0, -8.0)]), ink, 2.0, true)
			draw_rect(Rect2(-7.0, 1.0, 14.0, 3.0), Color.WHITE)
			draw_colored_polygon(PackedVector2Array([Vector2(-22.0, -8.0), Vector2(0.0, -13.0), Vector2(22.0, -8.0), Vector2(0.0, -4.0)]), Color("f2c85a"))
			for i in range(-1, 2):
				draw_arc(Vector2(i * 7.0, -18.0 - sin(_t * 5.0 + i) * 2.0), 4.0, PI * 0.6, PI * 1.4, 8, Color(1.0, 1.0, 1.0, 0.6), 1.6, true)
			draw_line(Vector2(6.0, -10.0), Vector2(20.0, -30.0), Color("5a3218"), 2.5, true)
			draw_line(Vector2(10.0, -10.0), Vector2(24.0, -27.0), Color("5a3218"), 2.5, true)
		"scroll":
			draw_circle(Vector2(0.0, -6.0), 30.0, Color(0.4, 0.75, 1.0, 0.16))
			draw_rect(Rect2(-16.0, -16.0, 32.0, 16.0), Color("e8dcb8"))
			draw_rect(Rect2(-16.0, -16.0, 32.0, 16.0), ink, false, 2.0)
			draw_rect(Rect2(-20.0, -19.0, 7.0, 22.0), Color("2a6fd6"))
			draw_rect(Rect2(13.0, -19.0, 7.0, 22.0), Color("2a6fd6"))
			draw_rect(Rect2(-3.0, -16.0, 6.0, 16.0), Color("b3261e"))
		"shard":
			draw_circle(Vector2(0.0, -6.0), 32.0, Color(1.0, 0.75, 0.2, 0.18))
			var pts := PackedVector2Array([Vector2(0.0, -26.0), Vector2(11.0, -8.0), Vector2(0.0, 10.0), Vector2(-11.0, -8.0)])
			draw_colored_polygon(pts, Color("ffd23a"))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), ink, 2.0, true)
			draw_colored_polygon(PackedVector2Array([Vector2(0.0, -26.0), Vector2(5.0, -8.0), Vector2(0.0, 10.0)]), Color("fff3c2"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
