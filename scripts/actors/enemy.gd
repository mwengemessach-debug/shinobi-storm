extends "res://scripts/actors/actor.gd"
## Enemies of the Ashen Hand: six regular types and three bosses.
##
## Every enemy is a small state machine. Regular enemies share the
## chase -> windup -> strike -> recover loop; bosses mix several attack
## patterns and enrage at half health.

const Looks = preload("res://scripts/render/looks.gd")

var kind := "rogue"
var def: Dictionary = {}
var is_boss := false
var targetable := true
var state := "drop"
var t := 0.0
var atk_cd := 1.0
var jump_cd := 1.0
var next := ""
var enraged := false
var summoned := false
var hit_once := false
var guard := 3.0
var guard_broken := 0.0
var primed := false
var dmg_scale := 1.0
var spd_scale := 1.0
var boss_name := ""
var boss_title := ""
var boss_kanji := ""
var wave := 1
var grav_scale := 1.0
## Seconds of burning left (Ember Burst).
var burn_t := 0.0
## Seconds of ice left (Frost Wave).
var frozen_t := 0.0
## True once the boss has been brought to the brink (it then waits for a finisher).
var finishable_used := false

var _burn_tick := 0.0
var _summon_t := 14.0
var _breath_t := 0.0
var _anim_t := 0.0


func setup(p_world: Node2D, p_kind: String, p_wave: int) -> void:
	world = p_world
	kind = p_kind
	wave = p_wave
	is_boss = kind in G.BOSS_ORDER
	def = G.BOSSES[kind] if is_boss else G.ENEMIES[kind]
	setup_body(float(def["w"]), float(def["h"]), G.LAYER_ENEMY, G.LAYER_WORLD | G.LAYER_PLATFORM)
	rig.setup(Looks.enemy(kind))
	rig.scale = Vector2.ONE * float(def["sc"])
	var hs := 1.0 + (wave - 1) * (0.12 if is_boss else 0.08)
	max_hp = roundf(float(def["hp"]) * hs)
	hp = max_hp
	dmg_scale = 1.0 + (wave - 1) * 0.04
	spd_scale = 1.0 + minf(0.3, wave * 0.015)
	atk_cd = randf_range(0.8, 1.8)
	jump_cd = randf_range(1.0, 2.0)
	if is_boss:
		boss_name = def["name"]
		boss_title = def["title"]
		boss_kanji = def["kanji"]


func freeze(dur: float) -> void:
	if is_boss:
		dur *= 0.3
	frozen_t = maxf(frozen_t, dur)


func ignite(dur: float) -> void:
	burn_t = maxf(burn_t, dur)
	_burn_tick = 0.25


func dmg() -> float:
	return float(def["dmg"]) * dmg_scale


func speed() -> float:
	return float(def["spd"]) * spd_scale * (1.3 if enraged else 1.0)


# ---------------------------------------------------------------------------
# simulation (driven by World)
# ---------------------------------------------------------------------------
func tick(dt: float) -> void:
	_anim_t += dt
	hurt_flash -= dt
	atk_cd -= dt
	jump_cd -= dt
	guard_broken -= dt
	_summon_t -= dt
	grav_scale = 1.0
	if burn_t > 0.0:
		burn_t -= dt
		_burn_tick -= dt
		if int(_anim_t * 30.0) % 2 == 0:
			world.fx_add.flame(global_position.x + randf_range(-14.0, 14.0), global_position.y - randf_range(10.0, 90.0),
				randf_range(-30.0, 30.0), randf_range(-160.0, -60.0), 0.3, randf_range(6.0, 10.0),
				Color("ff7b1c") if randf() < 0.5 else Color("ffd23a"))
		if _burn_tick <= 0.0:
			_burn_tick = 0.4
			world.hit_enemy(self, 4.0, Vector2.ZERO, 0.0, false, "burn")
	var p: Node2D = world.player
	var dx: float = p.global_position.x - global_position.x
	var adx := absf(dx)
	var py: float = p.global_position.y
	if state == "drop":
		targetable = false
		physics_step(dt)
		if on_ground:
			_landed()
		return
	if primed:
		t -= dt
		hurt_flash = 0.06 if int(_anim_t * 20.0) % 2 == 0 else 0.0
		physics_step(dt)
		if t <= 0.0:
			_explode()
		return
	if frozen_t > 0.0:
		frozen_t -= dt
		_brake(dt)
		physics_step(dt)
		return
	if state == "finishable":
		_brake(dt)
		t -= dt
		hurt_flash = 0.06 if int(_anim_t * 12.0) % 2 == 0 else 0.0
		physics_step(dt)
		if t <= 0.0:
			state = "chase"
			hp = max_hp * 0.12
			atk_cd = 1.0
		return
	if stun > 0.0:
		stun -= dt
		velocity.x = move_toward(velocity.x, 0.0, 1600.0 * dt)
		physics_step(dt)
		return
	match kind:
		"rogue":
			_ai_rogue(dt, dx, adx, py)
		"slinger":
			_ai_slinger(dt, dx, adx, py)
		"crusher":
			_ai_crusher(dt, dx, adx, py)
		"bomber":
			_ai_bomber(dt, dx, adx, py)
		"wraith":
			_ai_wraith(dt, dx, adx, py)
		"bulwark":
			_ai_bulwark(dt, dx, adx, py)
		"crow":
			_ai_crow(dt, dx, adx, py)
		"witch":
			_ai_witch(dt, dx, adx, py)
		"demon":
			_ai_demon(dt, dx, adx, py)
	physics_step(dt, grav_scale)


func _landed() -> void:
	state = "chase"
	targetable = true
	world.fx.puff(global_position.x, global_position.y, 10)
	if is_boss:
		world.shake(16.0)
		Sfx.play("slam", 0.0)
		world.boss_arrived(self)
		world.fx_add.ring(global_position.x, global_position.y - 4.0, 30.0, 300.0, G.C_RED, 0.5, 8.0)
	else:
		Sfx.play("poof", -10.0)


func _face(dx: float) -> void:
	if dx != 0.0:
		face = 1 if dx > 0.0 else -1


func _brake(dt: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 2400.0 * dt)


func _chase(dt: float, dx: float, spd: float, stop: float, accel := 1500.0) -> void:
	_face(dx)
	if absf(dx) > stop:
		velocity.x = move_toward(velocity.x, face * spd, accel * dt)
	else:
		_brake(dt)


## Lets ground enemies follow the player onto and off the platforms.
func _reach_platforms(dx: float, py: float) -> void:
	if state != "chase" or not on_ground or jump_cd > 0.0:
		return
	if py < global_position.y - 100.0 and absf(dx) < 240.0:
		velocity.y = -minf(1500.0, sqrt(2.0 * G.GRAVITY * (global_position.y - py + 70.0)))
		velocity.x = signf(dx) * 260.0
		jump_cd = randf_range(1.6, 2.8)
		on_ground = false
	elif py > global_position.y + 60.0 and global_position.y < -5.0:
		drop_t = 0.3
		jump_cd = 1.0


# --- regular enemies -------------------------------------------------------
func _ai_rogue(dt: float, dx: float, adx: float, py: float) -> void:
	var reach := float(def["range"]) - 14.0
	match state:
		"chase":
			_reach_platforms(dx, py)
			if world.player.dead:
				_brake(dt)
				return
			_chase(dt, dx, speed(), reach)
			if adx <= reach and atk_cd <= 0.0 and absf(py - global_position.y) < 90.0:
				state = "windup"
				t = 0.42
		"windup":
			_brake(dt)
			t -= dt
			if t <= 0.0:
				world.enemy_strike(self, float(def["range"]) + 16.0, 96.0, dmg(), 420.0)
				Sfx.play("swing", -8.0, 0.85)
				state = "recover"
				t = 0.42
				atk_cd = randf_range(0.8, 1.9)
		_:
			_brake(dt)
			t -= dt
			if t <= 0.0:
				state = "chase"


func _ai_slinger(dt: float, dx: float, adx: float, py: float) -> void:
	match state:
		"chase":
			_reach_platforms(dx, py)
			_face(dx)
			var mv := 0.0
			if adx < 320.0:
				mv = -face
			elif adx > 600.0:
				mv = face
			if mv != 0.0 and on_ground:
				velocity.x = move_toward(velocity.x, mv * speed(), 1500.0 * dt)
			else:
				_brake(dt)
			if atk_cd <= 0.0 and adx < 860.0 and not world.player.dead:
				state = "windup"
				t = 0.4
		"windup":
			_brake(dt)
			_face(dx)
			t -= dt
			if t <= 0.0:
				var count := 1 if wave < 4 else (2 if wave < 8 else 3)
				_fan("shuriken", count, 0.17, 760.0, dmg(), 10.0, 0.0, 2.4)
				Sfx.play("kunai", -6.0, 0.9)
				state = "recover"
				t = 0.35
				atk_cd = randf_range(1.5, 2.5)
		_:
			_brake(dt)
			t -= dt
			if t <= 0.0:
				state = "chase"


func _fan(p_kind: String, count: int, spread: float, spd: float, p_dmg: float, r: float, homing: float, life: float) -> void:
	var from := global_position + Vector2(face * 22.0, -74.0)
	var aim: Vector2 = (world.player.center() - from).normalized()
	for i in count:
		var off := (i - (count - 1) * 0.5) * spread
		world.spawn_projectile({"kind": p_kind, "own": "e", "pos": from, "vel": aim.rotated(off) * spd, "r": r, "life": life, "dmg": p_dmg, "homing": homing})


func _ai_crusher(dt: float, dx: float, adx: float, py: float) -> void:
	var reach := float(def["range"]) - 16.0
	match state:
		"chase":
			_reach_platforms(dx, py)
			if world.player.dead:
				_brake(dt)
				return
			_chase(dt, dx, speed(), reach, 1000.0)
			if adx <= reach and atk_cd <= 0.0 and absf(py - global_position.y) < 100.0:
				state = "windup"
				t = 0.7
				Sfx.play("charge", -6.0, 0.8)
				world.fx_add.ring(global_position.x + face * 60.0, global_position.y - 4.0, 20.0, 200.0, Color("ffb13b"), 0.7, 5.0)
		"windup":
			_brake(dt)
			t -= dt
			if t <= 0.0:
				var ix := global_position.x + face * 60.0
				world.shake(12.0)
				Sfx.play("slam", -1.0)
				world.fx_add.ring(ix, global_position.y - 4.0, 30.0, 190.0, Color("e8c07a"), 0.45, 8.0)
				world.fx.dust(ix, global_position.y, 10, Color(0.6, 0.5, 0.4, 0.8))
				world.fx.debris(ix, global_position.y, 8, Color("6b5440"))
				if absf(py - global_position.y) < 70.0 and absf(world.player.global_position.x - ix) < 215.0:
					world.hurt_player(dmg(), face * 640.0, self)
				for c in world.clones:
					if absf(c.global_position.x - ix) < 215.0 and absf(c.global_position.y - global_position.y) < 70.0:
						c.pop()
				state = "recover"
				t = 0.8
				atk_cd = randf_range(1.2, 2.2)
		_:
			_brake(dt)
			t -= dt
			if t <= 0.0:
				state = "chase"


func _ai_bomber(dt: float, dx: float, adx: float, py: float) -> void:
	match state:
		"chase":
			if world.player.dead:
				_brake(dt)
				return
			_chase(dt, dx, speed(), 80.0, 2000.0)
			if adx < 104.0 and absf(py - global_position.y) < 90.0:
				state = "fuse"
				t = 0.6
				Sfx.play("fuse", -4.0)
		_:
			_brake(dt)
			t -= dt
			hurt_flash = 0.05 if int(_anim_t * 20.0) % 2 == 0 else 0.0
			if t <= 0.0:
				_explode()


## Killed bombers do not vanish: they fly off and blow up a moment later.
func arm(knock: Vector2) -> void:
	primed = true
	state = "primed"
	t = 0.5
	targetable = false
	hp = 1.0
	velocity = Vector2(knock.x * 0.9, minf(knock.y, -320.0))


func _explode() -> void:
	dead = true
	world.explode(center(), 160.0, dmg(), 45.0, self, true)


func _ai_wraith(dt: float, dx: float, adx: float, py: float) -> void:
	match state:
		"chase":
			if world.player.dead:
				_brake(dt)
				return
			_chase(dt, dx, speed(), 300.0, 2200.0)
			if atk_cd <= 0.0 and adx < 470.0 and absf(py - global_position.y) < 170.0:
				state = "vanish"
				t = 0.3
				targetable = false
				Sfx.play("blink", -4.0)
				world.fx.puff(global_position.x, global_position.y, 10, Color(0.54, 0.36, 1.0, 0.7))
		"vanish":
			_brake(dt)
			t -= dt
			if t <= 0.0:
				var pl: Node2D = world.player
				var side: int = -int(pl.face)
				global_position = Vector2(clampf(pl.global_position.x + side * 98.0, 40.0, G.ARENA_W - 40.0), pl.global_position.y)
				_face(pl.global_position.x - global_position.x)
				state = "appear"
				t = 0.28
				targetable = true
				rig.reset_cloth()
				Sfx.play("blink", -6.0, 1.3)
				world.fx.puff(global_position.x, global_position.y, 8, Color(0.54, 0.36, 1.0, 0.7))
				world.fx_add.ring(global_position.x, global_position.y - 60.0, 10.0, 90.0, Color("c58bff"), 0.28, 4.0)
		"appear":
			_brake(dt)
			t -= dt
			if t <= 0.0:
				world.enemy_strike(self, float(def["range"]) + 20.0, 100.0, dmg(), 380.0)
				Sfx.play("swing", -6.0, 1.3)
				state = "recover"
				t = 0.35
		"recover":
			_brake(dt)
			t -= dt
			if t <= 0.0:
				state = "flee"
				t = 0.45
		"flee":
			velocity.x = move_toward(velocity.x, -face * 540.0, 4000.0 * dt)
			t -= dt
			if t <= 0.0:
				state = "chase"
				atk_cd = randf_range(1.6, 2.8)


func _ai_bulwark(dt: float, dx: float, adx: float, py: float) -> void:
	var reach := float(def["range"]) - 16.0
	if guard_broken > 0.0:
		_brake(dt)
		return
	match state:
		"chase":
			_reach_platforms(dx, py)
			if world.player.dead:
				_brake(dt)
				return
			_chase(dt, dx, speed(), reach, 1100.0)
			if adx <= reach and atk_cd <= 0.0 and absf(py - global_position.y) < 100.0:
				state = "windup"
				t = 0.5
		"windup":
			_brake(dt)
			t -= dt
			if t <= 0.0:
				world.enemy_strike(self, float(def["range"]) + 20.0, 100.0, dmg(), 620.0)
				Sfx.play("heavy", -5.0, 1.1)
				state = "recover"
				t = 0.6
				atk_cd = randf_range(1.5, 2.4)
		_:
			_brake(dt)
			t -= dt
			if t <= 0.0:
				state = "chase"


func break_guard() -> void:
	guard_broken = 3.5
	guard = 3.0
	stun = 1.0
	state = "chase"
	world.text.add(global_position.x, global_position.y - 170.0, "GUARD BREAK!", G.C_GOLD, 28.0, 1.0)
	world.fx.sparks(global_position.x + face * 20.0, global_position.y - 60.0, 14, Color("fff6c2"), Color("b8c4d4"), 700.0)
	world.fx.debris(global_position.x + face * 20.0, global_position.y - 60.0, 6, Color("7a4a26"))
	Sfx.play("guard_break", -1.0)
	world.shake(8.0)


# --- bosses ----------------------------------------------------------------
func _enrage_check() -> void:
	if not finishable_used and hp <= max_hp * 0.12 and hp > 0.0 and state != "finishable":
		finishable_used = true
		state = "finishable"
		stun = 0.0
		t = 4.0
		Sfx.play("boss_warning", -2.0, 1.3)
		return
	if enraged or hp > max_hp * 0.5:
		return
	enraged = true
	world.text.add(global_position.x, global_position.y - 200.0, '"Enough games."', G.C_RED, 34.0, 1.6)
	world.flash(G.C_RED, 0.3)
	world.shake(14.0)
	Sfx.play("roar", 0.0)
	world.fx_add.ring(global_position.x, global_position.y - 60.0, 30.0, 320.0, G.C_RED, 0.6, 9.0)
	if not summoned:
		summoned = true
		var add := "rogue"
		if kind == "witch":
			add = "slinger"
		elif kind == "demon":
			add = "bomber"
		for i in 2:
			world.spawn_enemy(add, global_position.x + (i * 2 - 1) * 240.0)


func _boss_cd() -> float:
	return (0.5 if enraged else 1.0) + randf() * 0.8


func _slam(radius: float, p_dmg: float) -> void:
	world.shake(18.0)
	Sfx.play("slam", 0.0)
	world.fx_add.ring(global_position.x, global_position.y - 4.0, 40.0, radius * 1.4, G.C_RED, 0.5, 9.0)
	world.fx.debris(global_position.x, global_position.y, 12, Color("6b5440"), 700.0)
	world.fx.dust(global_position.x, global_position.y, 12, Color(0.6, 0.5, 0.45, 0.8))
	var p: Node2D = world.player
	if absf(p.global_position.x - global_position.x) < radius and absf(p.global_position.y - global_position.y) < 90.0:
		world.hurt_player(p_dmg * dmg_scale, (1.0 if p.global_position.x > global_position.x else -1.0) * 620.0, self)
	for c in world.clones:
		if absf(c.global_position.x - global_position.x) < radius:
			c.pop()


func _ai_crow(dt: float, dx: float, adx: float, py: float) -> void:
	_enrage_check()
	match state:
		"chase":
			_reach_platforms(dx, py)
			if world.player.dead:
				_brake(dt)
				return
			_chase(dt, dx, speed(), 110.0, 1700.0)
			if atk_cd <= 0.0:
				var r := randf()
				if adx < 140.0 and absf(py - global_position.y) < 110.0:
					state = "windup"
					t = 0.36
					next = "slash"
				elif r < 0.34 and adx < 780.0:
					state = "windup"
					t = 0.46
					next = "dash"
					Sfx.play("charge", -6.0, 1.3)
				elif r < 0.64:
					state = "cast"
					t = 0.55
				elif r < 0.86 or (enraged and r < 0.94):
					_feather_poof()
					var pl: Node2D = world.player
					global_position.x = clampf(pl.global_position.x - pl.face * 106.0, 40.0, G.ARENA_W - 40.0)
					global_position.y = pl.global_position.y if pl.on_ground else 0.0
					_face(pl.global_position.x - global_position.x)
					rig.reset_cloth()
					state = "windup"
					t = 0.44
					next = "slash"
				else:
					state = "leap"
					t = 0.8
					velocity = Vector2(0.0, -1300.0)
					on_ground = false
					world.add_hazard({"kind": "mark", "x": world.player.global_position.x, "y": 0.0, "r": 170.0, "delay": 1.25, "dmg": 0.0, "col": G.C_RED})
		"windup":
			_brake(dt)
			t -= dt
			if t <= 0.0:
				if next == "dash":
					state = "dash"
					t = 0.34
					hit_once = false
					_face(dx)
					Sfx.play("swing", -3.0, 0.8)
				else:
					world.enemy_strike(self, 132.0, 124.0, dmg() + 3.0, 560.0)
					Sfx.play("heavy", -3.0)
					world.fx_add.slash(global_position.x + face * 30.0, global_position.y - 76.0, 120.0, 1.0 if face > 0 else PI - 1.0, -1.1 if face > 0 else PI + 1.1, Color("ff6a6a"), 0.2, 38.0)
					state = "recover"
					t = 0.45
					atk_cd = _boss_cd()
		"dash":
			grav_scale = 0.0
			velocity = Vector2(face * 1250.0, 0.0)
			t -= dt
			world.fx.add({"t": "smoke", "x": global_position.x - face * 12.0, "y": global_position.y - 60.0, "vx": -face * 80.0, "life": 0.3, "size": 16.0, "col": Color(0.13, 0.09, 0.17, 0.8), "add": false})
			var hb := Rect2(global_position.x - body_w * 0.8, global_position.y - body_h, body_w * 1.6, body_h)
			if not hit_once and hb.intersects(world.player.hurtbox()):
				if world.hurt_player(18.0 * dmg_scale, face * 640.0, self):
					hit_once = true
			for c in world.clones:
				if hb.intersects(c.hurtbox()):
					c.pop()
			if t <= 0.0 or global_position.x <= 30.0 or global_position.x >= G.ARENA_W - 30.0:
				state = "recover"
				t = 0.5
				velocity.x = face * 260.0
				atk_cd = _boss_cd()
		"cast":
			_brake(dt)
			_face(dx)
			t -= dt
			if randf() < 0.3:
				Sfx.play("seal", -12.0)
			if t <= 0.0:
				_fan("feather", 7 if enraged else 5, 0.16, 980.0, 8.0 * dmg_scale, 10.0, 0.0, 2.2)
				Sfx.play("kunai", -2.0, 0.7)
				state = "recover"
				t = 0.5
				atk_cd = _boss_cd()
		"leap":
			t -= dt
			if velocity.y < 0.0:
				velocity.x = move_toward(velocity.x, clampf(dx / maxf(t, 0.25), -700.0, 700.0), 4000.0 * dt)
			if t <= 0.0:
				state = "dive"
				velocity = Vector2(0.0, 2100.0)
		"dive":
			velocity.x = 0.0
			if on_ground:
				_slam(190.0, 20.0)
				state = "recover"
				t = 0.7
				atk_cd = _boss_cd()
		_:
			_brake(dt)
			t -= dt
			if t <= 0.0:
				state = "chase"


func _feather_poof() -> void:
	for i in 18:
		world.fx.add({"t": "leaf", "x": global_position.x + randf_range(-40.0, 40.0), "y": global_position.y - randf_range(10.0, 120.0),
			"vx": randf_range(-220.0, 220.0), "vy": randf_range(-260.0, 40.0), "g": 160.0, "life": randf_range(0.6, 1.1),
			"size": randf_range(5.0, 9.0), "col": Color("0b0a10"), "rot": randf() * TAU, "vr": randf_range(-9.0, 9.0), "add": false})
	world.fx.puff(global_position.x, global_position.y, 10, Color(0.23, 0.2, 0.28, 0.9))
	Sfx.play("poof", -3.0, 0.8)


func _paper_poof() -> void:
	for i in 16:
		world.fx.add({"t": "debris", "x": global_position.x + randf_range(-30.0, 30.0), "y": global_position.y - randf_range(20.0, 120.0),
			"vx": randf_range(-260.0, 260.0), "vy": randf_range(-320.0, -40.0), "g": 500.0, "life": randf_range(0.5, 0.9),
			"size": randf_range(4.0, 7.0), "col": Color("f4ead8"), "rot": randf() * TAU, "vr": randf_range(-12.0, 12.0), "add": false})
	Sfx.play("poof", -3.0, 1.2)


func _ai_witch(dt: float, dx: float, adx: float, py: float) -> void:
	_enrage_check()
	match state:
		"chase":
			if world.player.dead:
				_brake(dt)
				return
			_face(dx)
			var mv := 0.0
			if adx < 260.0:
				mv = -face
			elif adx > 520.0:
				mv = face
			velocity.x = move_toward(velocity.x, mv * speed(), 1300.0 * dt)
			if _summon_t <= 0.0 and world.enemies.size() < 5:
				_summon_t = 20.0
				for i in 2:
					world.spawn_enemy("slinger", global_position.x + (i * 2 - 1) * 260.0)
				world.text.add(global_position.x, global_position.y - 190.0, '"Rise, my paper dolls."', Color("ff9aa8"), 26.0, 1.4)
			if atk_cd <= 0.0:
				var r := randf()
				if adx < 130.0 and absf(py - global_position.y) < 110.0:
					state = "windup"
					t = 0.34
				elif r < 0.3:
					state = "cast"
					t = 0.5
					next = "talismans"
				elif r < 0.6:
					state = "cast"
					t = 0.6
					next = "pillars"
				elif r < 0.82:
					state = "cast"
					t = 0.5
					next = "blades"
				else:
					_paper_poof()
					var pl: Node2D = world.player
					if randf() < 0.5:
						var p: Dictionary = G.PLATFORMS[randi() % G.PLATFORMS.size()]
						global_position = Vector2(float(p["x"]) + float(p["w"]) * randf_range(0.25, 0.75), float(p["y"]))
					else:
						global_position = Vector2(clampf(pl.global_position.x - pl.face * 300.0, 60.0, G.ARENA_W - 60.0), 0.0)
					velocity = Vector2.ZERO
					rig.reset_cloth()
					_paper_poof()
					atk_cd = 0.5
		"windup":
			_brake(dt)
			t -= dt
			if t <= 0.0:
				world.enemy_strike(self, 122.0, 120.0, dmg() + 2.0, 560.0)
				Sfx.play("swing", -4.0, 1.2)
				state = "recover"
				t = 0.5
				atk_cd = _boss_cd()
		"cast":
			_brake(dt)
			_face(dx)
			t -= dt
			if randf() < 0.5:
				world.fx.add({"t": "debris", "x": global_position.x + randf_range(-50.0, 50.0), "y": global_position.y - randf_range(20.0, 130.0),
					"vx": randf_range(-60.0, 60.0), "vy": randf_range(-180.0, -60.0), "g": 200.0, "life": 0.5, "size": 4.0, "col": Color("f4ead8"), "rot": randf() * TAU, "vr": 8.0, "add": false})
			if t <= 0.0:
				var pl2: Node2D = world.player
				match next:
					"talismans":
						_fan("talisman", 7 if enraged else 5, 0.22, 560.0, 9.0 * dmg_scale, 12.0, 1.1, 4.0)
						Sfx.play("seal", -3.0, 0.8)
					"pillars":
						var n := 9 if enraged else 6
						for i in n:
							var off := (i - (n - 1) * 0.5) * 150.0
							var hx := clampf(pl2.global_position.x + off, 60.0, G.ARENA_W - 60.0)
							world.add_hazard({"kind": "pillar", "x": hx, "y": 0.0, "r": 62.0, "delay": 0.85 + i * 0.06, "dmg": 14.0 * dmg_scale, "col": Color("ff6a6a")})
						Sfx.play("seal", -3.0, 0.6)
					"blades":
						for i in 12:
							var bx := randf_range(world.view_left(), world.view_left() + world.view_width())
							world.spawn_projectile({"kind": "blade", "own": "e", "pos": Vector2(bx, -660.0 - i * 85.0), "vel": Vector2(0.0, 920.0), "r": 14.0, "life": 3.0, "dmg": 10.0 * dmg_scale})
						Sfx.play("kunai", -3.0, 0.6)
				state = "recover"
				t = 0.55
				atk_cd = _boss_cd()
		_:
			_brake(dt)
			t -= dt
			if t <= 0.0:
				state = "chase"


func _ai_demon(dt: float, dx: float, adx: float, py: float) -> void:
	_enrage_check()
	match state:
		"chase":
			_reach_platforms(dx, py)
			if world.player.dead:
				_brake(dt)
				return
			_chase(dt, dx, speed(), 150.0, 1100.0)
			if atk_cd <= 0.0:
				var r := randf()
				if adx < 320.0 and r < 0.32:
					state = "windup"
					t = 0.45
					next = "breath"
					Sfx.play("charge", -5.0, 0.7)
				elif r < 0.52:
					state = "windup"
					t = 0.6
					next = "waves"
				elif r < 0.78:
					state = "cast"
					t = 0.7
					next = "pillars"
				else:
					state = "leap_air"
					velocity = Vector2(clampf(dx / 0.85, -700.0, 700.0), -1380.0)
					on_ground = false
					Sfx.play("roar", -6.0, 1.3)
		"windup":
			_brake(dt)
			_face(dx)
			t -= dt
			if t <= 0.0:
				if next == "waves":
					world.shake(14.0)
					Sfx.play("slam", 0.0)
					Sfx.play("fire", -2.0)
					world.fx_add.ring(global_position.x, global_position.y - 4.0, 40.0, 260.0, Color("ff9b1a"), 0.45, 8.0)
					for dir in [-1.0, 1.0]:
						world.spawn_projectile({"kind": "firewave", "own": "e", "pos": Vector2(global_position.x + dir * 70.0, 0.0), "vel": Vector2(dir * 640.0, 0.0), "r": 34.0, "life": 3.4, "dmg": 16.0 * dmg_scale, "ground": true})
					state = "recover"
					t = 0.7
					atk_cd = _boss_cd()
				else:
					state = "breath"
					t = 0.9
					_breath_t = 0.0
					Sfx.play("fire", 0.0)
		"breath":
			_brake(dt)
			t -= dt
			_breath_t -= dt
			for i in 3:
				world.fx_add.flame(global_position.x + face * 60.0, global_position.y - 96.0, face * randf_range(500.0, 900.0), randf_range(-60.0, 120.0), randf_range(0.3, 0.5), randf_range(12.0, 22.0), Color("ff5a00") if randf() < 0.5 else Color("ffd23a"))
			if _breath_t <= 0.0:
				_breath_t = 0.15
				var pl: Node2D = world.player
				var rel: float = (pl.global_position.x - global_position.x) * face
				if rel > 0.0 and rel < 340.0 and absf(pl.global_position.y - global_position.y) < 140.0:
					world.hurt_player(5.0 * dmg_scale, face * 140.0, self)
			if t <= 0.0:
				state = "recover"
				t = 0.6
				atk_cd = _boss_cd()
		"cast":
			_brake(dt)
			_face(dx)
			t -= dt
			if randf() < 0.3:
				Sfx.play("seal", -12.0, 0.7)
			if t <= 0.0:
				var n := 8 if enraged else 5
				var pl2: Node2D = world.player
				for i in n:
					var off := (i - (n - 1) * 0.5) * 160.0
					var hx := clampf(pl2.global_position.x + off, 60.0, G.ARENA_W - 60.0)
					world.add_hazard({"kind": "bolt", "x": hx, "y": 0.0, "r": 64.0, "delay": 0.75 + (i % 2) * 0.25, "dmg": 16.0 * dmg_scale, "col": Color("ffe14a")})
				Sfx.play("thunder", -4.0)
				state = "recover"
				t = 0.6
				atk_cd = _boss_cd()
		"leap_air":
			if on_ground and velocity.y >= 0.0:
				_slam(210.0, 20.0)
				state = "recover"
				t = 0.8
				atk_cd = _boss_cd()
		_:
			_brake(dt)
			t -= dt
			if t <= 0.0:
				state = "chase"


# ---------------------------------------------------------------------------
# visuals
# ---------------------------------------------------------------------------
func _pick_pose() -> String:
	if state == "drop":
		return "fall"
	if primed or state == "fuse":
		return "fuse"
	if stun > 0.0 or hurt_flash > 0.05 or state == "finishable":
		return "hurt"
	match state:
		"windup":
			if kind == "crusher":
				return "slamup"
			if kind == "bulwark":
				return "guard"
			return "windup"
		"cast":
			return "cast"
		"dash":
			return "dash"
		"breath":
			return "breath"
		"leap", "leap_air", "dive":
			return "jump" if velocity.y < 0.0 else "slamup"
		"appear":
			return "windup"
		"recover":
			if t > 0.2:
				if kind == "slinger":
					return "throw"
				if kind in ["rogue", "crow", "bulwark", "wraith", "witch"]:
					return "atk1"
				return "atk0"
	if kind == "witch":
		return "hover"
	if kind == "bulwark" and guard_broken <= 0.0 and absf(velocity.x) < 40.0:
		return "guard"
	if not on_ground:
		return "fall"
	return "run" if absf(velocity.x) > 40.0 else "idle"


func _process(dt: float) -> void:
	if world == null or rig == null:
		return
	rig.pose = "stagger" if frozen_t > 0.0 else _pick_pose()
	rig.shield_up = kind == "bulwark" and guard_broken <= 0.0
	rig.eye_glow = 1.0 if enraged else float(rig.look.get("eye_glow", 0.0))
	rig.outline_col = Color("ff6a6a") if enraged and randf() < 0.4 else NinjaRig.INK
	var a := 0.84 if kind == "wraith" else 1.0
	if state == "vanish":
		a = clampf(t / 0.3, 0.0, 1.0) * 0.5
	rig.modulate = Color(0.62, 0.86, 1.0, a) if frozen_t > 0.0 else Color(1.0, 1.0, 1.0, a)
	update_rig(dt)
