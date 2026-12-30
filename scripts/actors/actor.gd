extends CharacterBody2D
## Shared base for the player and enemies: collision body, hurtbox and the
## common physics step against the ground, walls and one-way platforms.

const NinjaRig = preload("res://scripts/render/ninja_rig.gd")

var world: Node2D = null
var body_w := 40.0
var body_h := 110.0
var face := 1
var hp := 100.0
var max_hp := 100.0
var dead := false
var stun := 0.0
var hurt_flash := 0.0
var inv := 0.0
var drop_t := 0.0
var on_ground := false
var rig: NinjaRig = null


func setup_body(w: float, h: float, layer: int, mask: int) -> void:
	body_w = w
	body_h = h
	collision_layer = layer
	collision_mask = mask
	floor_snap_length = 8.0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(w, h)
	cs.shape = rect
	cs.position = Vector2(0.0, -h * 0.5)
	add_child(cs)
	rig = NinjaRig.new()
	add_child(rig)


func hurtbox() -> Rect2:
	return Rect2(global_position.x - body_w * 0.5, global_position.y - body_h, body_w, body_h)


func center() -> Vector2:
	return global_position + Vector2(0.0, -body_h * 0.5)


## Applies gravity and moves against the world. `grav_scale` of 0 suspends the
## body in the air (used by dashes and the Gale Sphere).
func physics_step(dt: float, grav_scale := 1.0) -> void:
	if drop_t > 0.0:
		drop_t -= dt
		collision_mask = G.LAYER_WORLD
	else:
		collision_mask = G.LAYER_WORLD | G.LAYER_PLATFORM
	if grav_scale != 0.0:
		velocity.y += G.GRAVITY * grav_scale * dt
	move_and_slide()
	on_ground = is_on_floor()
	global_position.x = clampf(global_position.x, 24.0, G.ARENA_W - 24.0)


func update_rig(_dt: float) -> void:
	rig.face = face
	rig.flash = clampf(hurt_flash / 0.12, 0.0, 1.0)
	rig.speed = velocity.x
	if world != null:
		rig.ground_y = world.ground_below(global_position)
