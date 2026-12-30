extends Node2D
## Every flying object: kunai, shuriken, feathers, talismans, fire, paper
## blades and ground-hugging fire waves.

var world: Node2D = null
var kind := "kunai"
var own := "p"
var vel := Vector2.ZERO
var r := 10.0
var life := 1.0
var dmg := 5.0
var pierce := 0
var grav := 0.0
var homing := 0.0
var rot := 0.0
var spin := 0.0
var ground := false
var hit_set := {}

var _t := 0.0


func setup(p_world: Node2D, d: Dictionary) -> void:
	world = p_world
	kind = d.get("kind", "kunai")
	own = d.get("own", "p")
	global_position = d.get("pos", Vector2.ZERO)
	vel = d.get("vel", Vector2.ZERO)
	r = d.get("r", 10.0)
	life = d.get("life", 1.0)
	dmg = d.get("dmg", 5.0)
	pierce = d.get("pierce", 0)
	grav = d.get("grav", 0.0)
	homing = d.get("homing", 0.0)
	ground = d.get("ground", false)
	match kind:
		"kunai", "feather":
			rot = vel.angle()
		"shuriken":
			spin = 24.0
		"talisman":
			spin = 5.0
	z_index = 6


func tick(dt: float) -> void:
	life -= dt
	_t += dt
	if life <= 0.0:
		queue_free()
		return
	if homing > 0.0 and own == "e" and not world.player.dead:
		var want: Vector2 = (world.player.center() - global_position).normalized()
		vel = vel.lerp(want * vel.length(), clampf(homing * dt, 0.0, 1.0))
	vel.y += grav * dt
	global_position += vel * dt
	rot += spin * dt
	if kind == "kunai" or kind == "feather":
		rot = vel.angle()
	match kind:
		"fire":
			world.fx_add.flame(global_position.x + randf_range(-10.0, 10.0), global_position.y + randf_range(-10.0, 10.0),
				-vel.x * 0.2 + randf_range(-40.0, 40.0), randf_range(-90.0, 20.0), randf_range(0.25, 0.45), randf_range(9.0, 16.0),
				Color("ff5a00") if randf() < 0.5 else Color("ffb13b"))
		"firewave":
			world.fx_add.flame(global_position.x + randf_range(-16.0, 16.0), global_position.y - randf_range(0.0, 60.0),
				-vel.x * 0.1, randf_range(-260.0, -80.0), randf_range(0.25, 0.45), randf_range(10.0, 18.0),
				Color("ff5a00") if randf() < 0.5 else Color("ffd23a"))
		"talisman":
			if randf() < 0.3:
				world.fx_add.glow(global_position.x, global_position.y, 14.0, Color("ff6a6a"), 0.2)
	if global_position.x < -80.0 or global_position.x > G.ARENA_W + 80.0:
		queue_free()
		return
	if not ground and global_position.y >= 0.0:
		if kind == "fire":
			world.explode(global_position, 80.0, dmg * 0.6, 0.0, null, false)
		else:
			world.fx.sparks(global_position.x, 0.0, 4, Color("fff6c2"), Color("cfd6de"), 300.0)
		queue_free()
		return
	if own == "p":
		_hit_enemies()
	else:
		_hit_player()
	queue_redraw()


func _hit_enemies() -> void:
	for e in world.enemies:
		if e.dead or not e.targetable or hit_set.has(e):
			continue
		var eb: Rect2 = e.hurtbox()
		if global_position.x > eb.position.x - r and global_position.x < eb.end.x + r and global_position.y > eb.position.y - r and global_position.y < eb.end.y + r:
			var dir := 1.0 if vel.x >= 0.0 else -1.0
			if world.hit_enemy(e, dmg, Vector2(dir * 170.0, -50.0), 0.25, false, kind):
				Sfx.play("hit", -9.0, 1.3)
			if pierce > 0:
				pierce -= 1
				hit_set[e] = true
			else:
				queue_free()
				return


func _hit_player() -> void:
	var p: Node2D = world.player
	var pb: Rect2 = p.hurtbox()
	if not p.dead and global_position.x > pb.position.x - r and global_position.x < pb.end.x + r and global_position.y > pb.position.y - r and global_position.y < pb.end.y + r:
		var dir := 1.0 if vel.x >= 0.0 else -1.0
		if world.hurt_player(dmg, dir * (620.0 if kind == "fire" or kind == "firewave" else 300.0), self):
			if kind == "fire":
				world.explode(global_position, 80.0, 0.0, 0.0, null, false)
			queue_free()
			return
	for c in world.clones:
		if c.life > 0.0 and absf(c.global_position.x - global_position.x) < 22.0 + r and global_position.y > c.global_position.y - 108.0 and global_position.y < c.global_position.y:
			c.pop()
			if kind != "fire" and kind != "firewave":
				queue_free()
				return


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, rot, Vector2.ONE)
	var ink := Color("140c1c")
	match kind:
		"kunai":
			draw_line(Vector2(-46.0, 0.0), Vector2(-12.0, 0.0), Color(1.0, 1.0, 1.0, 0.3), 2.0, true)
			draw_line(Vector2(-12.0, 0.0), Vector2(2.0, 0.0), Color("2a2a30"), 3.5, true)
			draw_arc(Vector2(-15.0, 0.0), 3.0, 0.0, TAU, 12, Color("2a2a30"), 1.6, true)
			draw_colored_polygon(PackedVector2Array([Vector2(2.0, -5.0), Vector2(19.0, 0.0), Vector2(2.0, 5.0)]), Color("e6ecf3"))
			draw_polyline(PackedVector2Array([Vector2(2.0, -5.0), Vector2(19.0, 0.0), Vector2(2.0, 5.0), Vector2(2.0, -5.0)]), ink, 1.4, true)
		"shuriken":
			var pts := PackedVector2Array()
			for i in 4:
				var a := i * PI * 0.5
				pts.append(Vector2(cos(a), sin(a)) * 13.0)
				pts.append(Vector2(cos(a + PI * 0.25), sin(a + PI * 0.25)) * 4.5)
			draw_colored_polygon(pts, Color("9fe8ff") if own == "p" else Color("c6ccd6"))
			draw_polyline(pts, ink, 1.5, true)
			draw_circle(Vector2.ZERO, 2.4, ink)
		"feather":
			var fpts := PackedVector2Array([Vector2(-18.0, 0.0), Vector2(-2.0, -4.5), Vector2(18.0, 0.0), Vector2(-2.0, 3.5)])
			draw_colored_polygon(fpts, Color("1a1420"))
			draw_polyline(PackedVector2Array([Vector2(-18.0, 0.0), Vector2(18.0, 0.0)]), Color("ff3b3b"), 1.4, true)
			draw_line(Vector2(-40.0, 0.0), Vector2(-18.0, 0.0), Color(1.0, 0.3, 0.3, 0.35), 2.0, true)
		"talisman":
			draw_circle(Vector2.ZERO, 20.0, Color(1.0, 0.3, 0.3, 0.18))
			draw_rect(Rect2(-7.0, -13.0, 14.0, 26.0), Color("f4ead8"))
			draw_rect(Rect2(-7.0, -13.0, 14.0, 26.0), ink, false, 1.5)
			draw_line(Vector2(0.0, -9.0), Vector2(0.0, 9.0), Color("c9262e"), 2.5, true)
			draw_line(Vector2(-4.0, -3.0), Vector2(4.0, -3.0), Color("c9262e"), 2.0, true)
			draw_line(Vector2(-4.0, 4.0), Vector2(4.0, 4.0), Color("c9262e"), 2.0, true)
		"fire":
			var pulse := sin(_t * 30.0) * 3.0
			draw_circle(Vector2.ZERO, r * 1.45 + pulse, Color(1.0, 0.3, 0.0, 0.3))
			draw_circle(Vector2.ZERO, r + pulse * 0.5, Color(1.0, 0.55, 0.1, 0.75))
			draw_circle(Vector2.ZERO, r * 0.6, Color(1.0, 0.95, 0.7))
		"firewave":
			var h := 86.0 + sin(_t * 24.0) * 10.0
			var dir := 1.0 if vel.x >= 0.0 else -1.0
			draw_colored_polygon(PackedVector2Array([Vector2(-34.0 * dir, 0.0), Vector2(-14.0 * dir, -h * 0.55), Vector2(8.0 * dir, -h), Vector2(34.0 * dir, -h * 0.4), Vector2(40.0 * dir, 0.0)]), Color(1.0, 0.35, 0.0, 0.75))
			draw_colored_polygon(PackedVector2Array([Vector2(-20.0 * dir, 0.0), Vector2(-4.0 * dir, -h * 0.4), Vector2(10.0 * dir, -h * 0.7), Vector2(26.0 * dir, 0.0)]), Color(1.0, 0.85, 0.4, 0.9))
		"blade":
			var bpts := PackedVector2Array([Vector2(-5.0, -20.0), Vector2(5.0, -20.0), Vector2(0.0, 24.0)])
			draw_colored_polygon(bpts, Color("f4ead8"))
			draw_polyline(PackedVector2Array([bpts[0], bpts[1], bpts[2], bpts[0]]), Color("c9262e"), 1.6, true)
			draw_line(Vector2(0.0, -60.0), Vector2(0.0, -22.0), Color(1.0, 0.3, 0.3, 0.3), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
