extends Node2D
## Echo Clone: a temporary ally that chases and strikes enemies.

const NinjaRig = preload("res://scripts/render/ninja_rig.gd")
const Looks = preload("res://scripts/render/looks.gd")

var world: Node2D = null
var rig: NinjaRig = null
var vel := Vector2.ZERO
var life := 9.0
var max_life := 9.0
var face := 1
var atk_cd := 0.0
var atk_t := 0.0
var combo := 0
var on_ground := false
var drop_t := 0.0


func setup(p_world: Node2D, pos: Vector2, p_face: int, life_time: float) -> void:
	world = p_world
	global_position = pos
	face = p_face
	life = life_time
	max_life = life_time
	vel = Vector2(0.0, -260.0)
	rig = NinjaRig.new()
	rig.setup(Looks.clone(world.player.hero_id))
	rig.modulate.a = 0.85
	add_child(rig)


func hurtbox() -> Rect2:
	return Rect2(global_position.x - 18.0, global_position.y - 108.0, 36.0, 108.0)


func pop() -> void:
	life = 0.0


func tick(dt: float) -> void:
	life -= dt
	atk_cd -= dt
	atk_t -= dt
	drop_t -= dt
	if life <= 0.0:
		return
	var tgt: Node2D = null
	var bd := 1.0e9
	for e in world.enemies:
		if e.dead or not e.targetable:
			continue
		var d := absf(e.global_position.x - global_position.x) + absf(e.global_position.y - global_position.y) * 0.5
		if d < bd:
			bd = d
			tgt = e
	var tx: float = tgt.global_position.x if tgt != null else world.player.global_position.x - world.player.face * 80.0
	var dx := tx - global_position.x
	if absf(dx) > 4.0:
		face = 1 if dx > 0.0 else -1
	if absf(dx) > (62.0 if tgt != null else 44.0):
		vel.x = move_toward(vel.x, face * 410.0, 3000.0 * dt)
	else:
		vel.x = move_toward(vel.x, 0.0, 3200.0 * dt)
		if tgt != null and atk_cd <= 0.0 and absf(tgt.global_position.y - global_position.y) < 100.0:
			atk_cd = 0.5
			atk_t = 0.22
			combo = (combo + 1) % 3
			world.hit_enemy(tgt, 6.0 * float(world.player.stats["dmg"]), Vector2(face * 240.0, -80.0), 0.3, false, "clone")
			Sfx.play("hit", -11.0, 1.25)
			world.fx_add.slash(global_position.x + face * 20.0, global_position.y - 66.0, 62.0, -0.6 if face > 0 else PI + 0.6, 0.6 if face > 0 else PI - 0.6, Color(0.6, 0.9, 1.0, 0.7), 0.14, 18.0)
	if tgt != null and tgt.global_position.y < global_position.y - 90.0 and on_ground:
		vel.y = -minf(1450.0, sqrt(2.0 * G.GRAVITY * (global_position.y - tgt.global_position.y + 70.0)))
		on_ground = false
	var prev_y := global_position.y
	if not on_ground:
		vel.y += G.GRAVITY * dt
	global_position += vel * dt
	var sy: float = world.surface_at(global_position.x, prev_y, global_position.y, drop_t <= 0.0)
	if sy != INF:
		global_position.y = sy
		vel.y = 0.0
		on_ground = true
	else:
		on_ground = false
	global_position.x = clampf(global_position.x, 24.0, G.ARENA_W - 24.0)


func _process(_dt: float) -> void:
	if rig == null:
		return
	if atk_t > 0.0:
		rig.pose = "atk%d" % combo
	elif not on_ground:
		rig.pose = "jump" if vel.y < 0.0 else "fall"
	elif absf(vel.x) > 40.0:
		rig.pose = "run"
	else:
		rig.pose = "idle"
	rig.face = face
	rig.speed = vel.x
	rig.ground_y = world.ground_below(global_position)
	rig.modulate.a = (0.85 if life > 1.0 else 0.85 * life) if life > 0.0 else 0.0
