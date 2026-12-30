extends "res://scripts/actors/actor.gd"
## The player-controlled shinobi: movement, combo strikes, jutsu, the dash
## and the Storm Mantle.

const Looks = preload("res://scripts/render/looks.gd")

const BASE_SPEED := 430.0
const JUMP_V := -1050.0
const JUMP2_V := -940.0
const DASH_SPEED := 1180.0
const DASH_TIME := 0.17
const ORB_COST := 35.0
const CLONE_COST := 45.0
const SWAP_COST := 15.0
const MANTLE_TIME := 10.0

var chakra := 100.0
var max_chakra := 100.0
var storm := 0.0
var mantle := false
var mantle_t := 0.0
var stats := {}
var boons := {}
var input_enabled := true

var atk_t := 0.0
var combo := 0
var combo_win := 0.0
var atk_buf := 0.0
var pend_t := -1.0
var pend_c := 0
var kunai_cd := 0.0
var throw_t := 0.0
var orb_t := 0.0
var orb_hit := {}
var dash_t := 0.0
var dash_cd_t := 0.0
var dash_dir := 1
var air_dash := false
var swap_cd_t := 0.0
var clone_cd_t := 0.0
var focusing := false
var hurt_t := 0.0
var jumps := 0
var coyote := 0.0
var jump_buf := 0.0
var ult_t := 0.0
var ult_tick := 0.0
var revive_ready := false
## Id of the hero being played and the signature jutsu in flight.
var hero_id := "shigure"
var orb_kind := "gale"
## Weapon table of the current fighter (see G.WEAPONS).
var weapon: Dictionary = {}
## Heavy attack, dive, guard and parry.
var heavy_t := 0.0
var heavy_cd := 0.0
var pend_ht := -1.0
var pend_t2 := -1.0
var dive_t := 0.0
var blocking := false
var block_t := 9.0
var guard_hp := 30.0

var _orb_prev_x := 0.0
var _perfect_used := false
var _zap_t := 0.0
var _charge_fx_t := 0.0
var _ghost_t := 0.0
var _latched := {}

## Actions that are read with "just pressed" and can be buffered.
const PRESS_ACTIONS: Array = ["jump", "dash", "strike", "heavy", "kunai", "orb", "clones", "swap", "mantle", "ultimate", "block"]


func setup(p_world: Node2D) -> void:
	world = p_world
	setup_body(40.0, 110.0, G.LAYER_PLAYER, G.LAYER_WORLD | G.LAYER_PLATFORM)
	rig.setup(Looks.hero())
	reset()


func reset() -> void:
	var h: Dictionary = G.hero
	hero_id = h["id"]
	weapon = G.weapon_def(h["weapon"])
	stats = G.DEFAULT_STATS.duplicate()
	stats["max_hp"] = float(h["hp"]) + 8.0 * int(Save.mastery.get("vitality", 0)) + Save.gear_bonus("max_hp")
	stats["max_chakra"] = float(h["chakra"]) + 8.0 * int(Save.mastery.get("chakra", 0)) + Save.gear_bonus("max_chakra")
	stats["speed"] = float(h["speed"]) + Save.gear_bonus("speed")
	stats["dmg"] = float(h["dmg"]) * (1.0 + 0.05 * int(Save.mastery.get("focus", 0))) + Save.gear_bonus("dmg")
	stats["chakra_regen"] = float(h["regen"]) * (1.0 + 0.08 * int(Save.mastery.get("regen", 0))) + Save.gear_bonus("chakra_regen")
	stats["storm_gain"] = 1.0 + 0.1 * int(Save.mastery.get("storm", 0)) + Save.gear_bonus("storm_gain")
	stats["reach"] = 1.0 + Save.gear_bonus("reach")
	stats["guard"] = 30.0 + Save.gear_bonus("guard")
	boons.clear()
	max_hp = stats["max_hp"]
	hp = max_hp
	max_chakra = stats["max_chakra"]
	chakra = max_chakra
	storm = 0.0
	mantle = false
	mantle_t = 0.0
	dead = false
	inv = 0.0
	stun = 0.0
	hurt_t = 0.0
	hurt_flash = 0.0
	atk_t = 0.0
	combo = 0
	combo_win = 0.0
	atk_buf = 0.0
	pend_t = -1.0
	kunai_cd = 0.0
	throw_t = 0.0
	orb_t = 0.0
	dash_t = 0.0
	dash_cd_t = 0.0
	swap_cd_t = 0.0
	clone_cd_t = 0.0
	ult_t = 0.0
	jumps = 0
	heavy_t = 0.0
	heavy_cd = 0.0
	pend_ht = -1.0
	pend_t2 = -1.0
	dive_t = 0.0
	blocking = false
	block_t = 9.0
	guard_hp = float(stats["guard"])
	velocity = Vector2.ZERO
	face = 1
	_perfect_used = false
	global_position = Vector2(G.ARENA_W * 0.5, 0.0)
	refresh_revive()
	if rig != null:
		rig.setup(Looks.hero(hero_id))
		rig.dead_rot = 0.0


## Second Wind is granted anew by every cleared wave.
func refresh_revive() -> void:
	revive_ready = float(stats["revive"]) > 0.0 or int(Save.mastery.get("wind", 0)) > 0


## Adds one stack of a boon. Returns false when the boon is already maxed.
func apply_boon(id: String) -> bool:
	for b in G.BOONS:
		if b["id"] != id:
			continue
		var stacks: int = boons.get(id, 0)
		if stacks >= int(b["max"]):
			return false
		boons[id] = stacks + 1
		var stat: String = b["stat"]
		stats[stat] = float(stats[stat]) + float(b["add"])
		if stat == "max_hp":
			max_hp = stats["max_hp"]
			hp = minf(max_hp, hp + float(b["add"]))
		elif stat == "max_chakra":
			max_chakra = stats["max_chakra"]
			chakra = minf(max_chakra, chakra + float(b["add"]))
		elif stat == "revive":
			revive_ready = true
		return true
	return false


func boon_stacks(id: String) -> int:
	return int(boons.get(id, 0))


func heal(v: float) -> void:
	hp = minf(max_hp, hp + v)


func orb_cost() -> float:
	return 0.0 if mantle else ORB_COST * float(stats["orb_cost"])


# ---------------------------------------------------------------------------
# simulation (driven by World)
# ---------------------------------------------------------------------------
## Remembers presses that arrive while the world is frozen by hit-stop, so
## they are still honoured by the first simulation tick afterwards.
func latch_input() -> void:
	for a in PRESS_ACTIONS:
		if Input.is_action_just_pressed(a):
			_latched[a] = true


func _just(action: String) -> bool:
	return _latched.has(action) or Input.is_action_just_pressed(action)


func tick(dt: float) -> void:
	_tick(dt)
	_latched.clear()


func _tick(dt: float) -> void:
	var was_ground := on_ground
	_tick_timers(dt)
	if dead:
		velocity.x = move_toward(velocity.x, 0.0, (1400.0 if on_ground else 200.0) * dt)
		physics_step(dt)
		return
	if mantle:
		mantle_t -= dt
		if randf() < 0.7:
			world.fx_add.flame(global_position.x + randf_range(-18.0, 18.0), global_position.y - randf_range(0.0, 90.0),
				randf_range(-40.0, 40.0), randf_range(-200.0, -70.0), randf_range(0.25, 0.5), randf_range(7.0, 13.0),
				Color("59c8ff") if randf() < 0.5 else Color("c8f0ff"))
		if mantle_t <= 0.0:
			_end_mantle()
	var ctl := input_enabled and ult_t <= 0.0
	var mv := 0.0
	if ctl and hurt_t <= 0.0 and orb_t <= 0.0 and dash_t <= 0.0:
		mv = Input.get_axis("move_left", "move_right")

	focusing = ctl and Input.is_action_pressed("focus") and on_ground and orb_t <= 0.0 and hurt_t <= 0.0 and atk_t <= 0.0 and dash_t <= 0.0
	if focusing:
		chakra = minf(max_chakra, chakra + 48.0 * dt)
		velocity.x = move_toward(velocity.x, 0.0, 3200.0 * dt)
		_charge_fx_t -= dt
		if _charge_fx_t <= 0.0:
			_charge_fx_t = 0.05
			world.fx_add.flame(global_position.x + randf_range(-26.0, 26.0), global_position.y - randf_range(0.0, 20.0),
				randf_range(-20.0, 20.0), randf_range(-300.0, -140.0), randf_range(0.25, 0.5), randf_range(4.0, 8.0),
				G.hero["color"] if randf() < 0.5 else Color(G.hero["color"]).lightened(0.5))
		if float(stats["focus_zap"]) > 0.0:
			_focus_zap(dt)
	elif not world.mod_no_regen:
		chakra = minf(max_chakra, chakra + (30.0 if mantle else 5.0) * float(stats["chakra_regen"]) * dt)

	if ult_t > 0.0:
		_tick_ult(dt)
	elif orb_t > 0.0:
		_tick_orb(dt)
	elif hurt_t > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, (1800.0 if on_ground else 300.0) * dt)
		physics_step(dt)
	elif dash_t > 0.0:
		_tick_dash(dt)
	elif dive_t > 0.0:
		_tick_dive(dt)
	else:
		_tick_control(dt, mv, ctl)
		physics_step(dt)
	_post_move(was_ground)


func _tick_timers(dt: float) -> void:
	inv -= dt
	hurt_t -= dt
	hurt_flash -= dt
	kunai_cd -= dt
	throw_t -= dt
	combo_win -= dt
	atk_buf -= dt
	dash_cd_t -= dt
	swap_cd_t -= dt
	clone_cd_t -= dt
	coyote -= dt
	jump_buf -= dt
	heavy_cd -= dt
	block_t += dt
	if heavy_t > 0.0:
		heavy_t -= dt
	if pend_ht >= 0.0:
		pend_ht -= dt
		if pend_ht < 0.0:
			_resolve_heavy()
	if pend_t2 >= 0.0:
		pend_t2 -= dt
		if pend_t2 < 0.0:
			_resolve_melee(0.6)
	if not blocking and guard_hp < float(stats["guard"]):
		guard_hp = minf(float(stats["guard"]), guard_hp + 8.0 * dt)
	if atk_t > 0.0:
		atk_t -= dt
	if pend_t >= 0.0:
		pend_t -= dt
		if pend_t < 0.0:
			_resolve_melee(1.0)


func _post_move(was_ground: bool) -> void:
	if on_ground and not was_ground:
		jumps = 0
		air_dash = false
		rig.squash = Vector2(1.16, 0.86)
		world.fx.dust(global_position.x, global_position.y, 5)
		Sfx.play("land", -12.0)
	elif not on_ground and was_ground and jumps == 0 and velocity.y >= 0.0:
		coyote = 0.1
		jumps = 1


func _tick_control(dt: float, mv: float, ctl: bool) -> void:
	if not ctl:
		velocity.x = move_toward(velocity.x, 0.0, (2600.0 if on_ground else 700.0) * dt)
		blocking = false
		return
	# --- guard: hold to block, press just before a hit to parry ---
	if _just("block"):
		block_t = 0.0
	blocking = Input.is_action_pressed("block") and on_ground and atk_t <= 0.0 and heavy_t <= 0.0 and orb_t <= 0.0 and not focusing
	if blocking:
		velocity.x = move_toward(velocity.x, 0.0, 3600.0 * dt)
		if int(block_t * 20.0) != int((block_t - dt) * 20.0):
			world.fx_add.glow(global_position.x + face * 30.0, global_position.y - 66.0, 46.0, G.hero["color"], 0.09)
		return
	# --- jump / double jump / drop through ---
	if _just("jump"):
		jump_buf = 0.13
	if jump_buf > 0.0 and (on_ground or coyote > 0.0 or jumps < 2):
		if Input.is_action_pressed("down") and on_ground and global_position.y < -10.0:
			drop_t = 0.26
			jump_buf = 0.0
			velocity.y = 60.0
		else:
			if on_ground or coyote > 0.0:
				jumps = 1
				velocity.y = JUMP_V
				Sfx.play("jump", -6.0)
				world.fx.dust(global_position.x, global_position.y, 4)
			else:
				jumps = 2
				velocity.y = JUMP2_V
				Sfx.play("jump", -5.0, 1.25)
				world.fx_add.ring(global_position.x, global_position.y, 10.0, 50.0, Color(1.0, 1.0, 1.0, 0.7), 0.28, 3.0)
			rig.squash = Vector2(0.88, 1.14)
			jump_buf = 0.0
			coyote = 0.0
	if velocity.y < 0.0 and not Input.is_action_pressed("jump"):
		velocity.y += G.GRAVITY * 0.9 * dt

	# --- dash ---
	if _just("dash") and dash_cd_t <= 0.0 and (on_ground or not air_dash):
		_start_dash(mv)
		return

	# --- actions ---
	if _just("heavy") and heavy_cd <= 0.0 and atk_t <= 0.08 and not focusing:
		_start_heavy()
		if heavy_t > 0.0 or dive_t > 0.0:
			return
	if _just("strike"):
		atk_buf = 0.22
	if atk_buf > 0.0 and atk_t <= 0.07:
		_do_attack()
	if _just("kunai") and kunai_cd <= 0.0 and not focusing:
		_throw_kunai()
	if _just("orb"):
		_try_orb()
	if _just("clones"):
		_try_clones()
	if _just("swap"):
		_try_swap()
	if _just("mantle"):
		_try_mantle()
	if _just("ultimate"):
		_try_ultimate()

	# --- horizontal movement ---
	var spd: float = BASE_SPEED * (1.2 if mantle else 1.0) * float(stats["speed"]) * float(world.mod_speed)
	if atk_t > 0.0 and on_ground:
		mv *= 0.35
	if focusing:
		mv = 0.0
	if mv != 0.0:
		velocity.x = move_toward(velocity.x, mv * spd, (3000.0 if on_ground else 2000.0) * dt)
		if atk_t <= 0.0:
			face = 1 if mv > 0.0 else -1
	else:
		velocity.x = move_toward(velocity.x, 0.0, (2600.0 if on_ground else 700.0) * dt)


func _do_attack() -> void:
	atk_buf = 0.0
	combo = (combo + 1) % 3 if combo_win > 0.0 else 0
	var ws := float(weapon["speed"])
	var dur := (0.34 if combo == 2 else 0.24) * ws
	atk_t = dur
	combo_win = dur + 0.40
	pend_c = combo
	pend_t = 0.07 * ws
	if int(weapon["hits"]) > 1:
		pend_t2 = pend_t + 0.08
	Sfx.play("swing", -5.0, 0.9 + combo * 0.12)
	if not on_ground:
		velocity.y = minf(velocity.y, -140.0)
	velocity.x += face * (220.0 if combo == 2 else 90.0)
	var col := Color("bfe8ff") if mantle else Color(G.hero["color"]).lightened(0.45)
	col.a = 0.9
	var c := global_position + Vector2(face * 18.0, -70.0)
	var reach := float(stats["reach"]) * float(weapon["reach"])
	match combo:
		0:
			_slash_fx(c, 76.0 * reach, -0.4, 0.4, col, 0.14, 24.0)
		1:
			_slash_fx(c, 84.0 * reach, 0.95, -1.05, col, 0.16, 30.0)
		_:
			_slash_fx(c, 108.0 * reach, 1.25, -1.35, col, 0.2, 44.0)


func _slash_fx(c: Vector2, r: float, a0: float, a1: float, col: Color, life: float, w: float) -> void:
	if face > 0:
		world.fx_add.slash(c.x, c.y, r, a0, a1, col, life, w)
	else:
		world.fx_add.slash(c.x, c.y, r, PI - a0, PI - a1, col, life, w)


func _resolve_melee(scale := 1.0) -> void:
	var heavy := pend_c == 2
	var reach := (104.0 if heavy else 84.0) * float(stats["reach"]) * float(weapon["reach"]) * (1.25 if mantle else 1.0)
	var x0 := global_position.x - 14.0 if face > 0 else global_position.x - reach
	var rect := Rect2(x0, global_position.y - 124.0, reach + 14.0, 130.0)
	var dmg := (20.0 if heavy else (11.0 if pend_c == 1 else 10.0)) * float(stats["dmg"]) * float(weapon["dmg"]) * scale
	var knock := Vector2(face * (640.0 if heavy else 230.0), -560.0 if heavy else -110.0)
	world.melee_sweep(rect, dmg, knock, 0.75 if heavy else 0.38, heavy)
	if scale < 1.0:
		# second blade of the twin swords
		var col := Color(G.hero["color"]).lightened(0.45)
		col.a = 0.8
		_slash_fx(global_position + Vector2(face * 18.0, -70.0), 70.0 * reach, 0.7, -0.8, col, 0.12, 20.0)
		Sfx.play("swing2", -6.0, 1.1)


## Heavy attack: a big overhead swing that launches and breaks guards. With a
## great axe it also cracks the ground. In the air it becomes a dive slam.
func _start_heavy() -> void:
	heavy_cd = 0.7
	if not on_ground:
		dive_t = 0.7
		velocity = Vector2(face * 140.0, 700.0)
		Sfx.play("swing", -3.0, 0.7)
		return
	heavy_t = 0.5 * float(weapon["speed"])
	pend_ht = 0.2 * float(weapon["speed"])
	atk_t = 0.0
	pend_t = -1.0
	pend_t2 = -1.0
	Sfx.play("charge", -6.0, 1.3)


func _resolve_heavy() -> void:
	var reach := 132.0 * float(stats["reach"]) * float(weapon["reach"])
	var x0 := global_position.x - 20.0 if face > 0 else global_position.x - reach
	var rect := Rect2(x0, global_position.y - 150.0, reach + 20.0, 160.0)
	var dmg := 26.0 * float(stats["dmg"]) * float(weapon["dmg"])
	world.melee_sweep(rect, dmg, Vector2(face * 520.0, -780.0), 0.9, true)
	var col := Color(G.hero["color"]).lightened(0.3)
	col.a = 0.95
	var c := global_position + Vector2(face * 20.0, -78.0)
	world.fx_add.slash(c.x, c.y, reach * 0.95, 1.9 if face > 0 else PI - 1.9, -1.2 if face > 0 else PI + 1.2, col, 0.24, 46.0)
	Sfx.play("heavy", -1.0, 0.8)
	world.shake(8.0)
	if float(weapon["slam"]) > 0.0:
		world.slam(global_position.x + face * reach * 0.6, float(weapon["slam"]), dmg * 0.6)
	velocity.x += face * 120.0


func _tick_dive(dt: float) -> void:
	dive_t -= dt
	velocity = Vector2(face * 140.0, 1750.0)
	_ghost_t -= dt
	if _ghost_t <= 0.0:
		_ghost_t = 0.03
		world.spawn_ghost(rig, G.hero["color"])
	physics_step(dt)
	if on_ground or dive_t <= 0.0:
		dive_t = 0.0
		if on_ground:
			world.slam(global_position.x + face * 40.0, 170.0, 22.0 * float(stats["dmg"]) * float(weapon["dmg"]))
			velocity.x = 0.0


func _throw_kunai() -> void:
	kunai_cd = (0.2 if mantle else 0.3) * float(stats["cdr"])
	throw_t = 0.18
	Sfx.play("kunai", -4.0)
	var vs: Array = [0.0]
	if mantle or int(stats["kunai_fan"]) >= 2:
		vs = [-130.0, 0.0, 130.0]
	for v in vs:
		world.spawn_projectile({"kind": "kunai", "own": "p", "pos": global_position + Vector2(face * 30.0, -72.0),
			"vel": Vector2(face * 1400.0, v), "r": 10.0, "life": 0.8,
			"dmg": 7.0 * float(stats["dmg"]) * (1.3 if mantle else 1.0), "pierce": int(stats["kunai_pierce"])})


## A quick hand-seal flash whenever a jutsu is cast.
func _seal() -> void:
	var col: Color = G.hero["color"]
	Sfx.play("seal", -9.0)
	world.fx_add.ring(global_position.x, global_position.y - 70.0, 8.0, 70.0, col, 0.22, 4.0)
	world.fx_add.glow(global_position.x, global_position.y - 70.0, 60.0, col, 0.14)


func _fail(msg: String) -> void:
	Sfx.play("fail", -6.0)
	world.text.add(global_position.x, global_position.y - 140.0, msg, G.C_CYAN, 22.0, 0.7)


func _try_orb() -> void:
	if orb_t > 0.0 or hurt_t > 0.0:
		return
	var cost := orb_cost()
	if chakra < cost:
		_fail("Need chakra!")
		return
	chakra -= cost
	orb_kind = G.hero["orb"]
	orb_t = {"gale": 0.44, "ember": 0.52, "thunder": 0.15, "frost": 0.55, "quake": 0.34, "shadow": 0.14}.get(orb_kind, 0.44)
	orb_hit.clear()
	atk_t = 0.0
	pend_t = -1.0
	dash_t = 0.0
	_orb_prev_x = global_position.x
	if orb_kind == "thunder" or orb_kind == "shadow":
		inv = maxf(inv, 0.3)
		Sfx.play("tstep" if orb_kind == "thunder" else "blink", -1.0)
	elif orb_kind == "quake":
		inv = maxf(inv, 0.4)
		Sfx.play("charge", -2.0, 0.8)
	else:
		Sfx.play("orb", -2.0)
	var col: Color = G.hero["color"]
	_seal()
	world.text.add(global_position.x, global_position.y - 150.0, String(G.hero["skill_name"]) + "!", col, 32.0, 1.0)
	world.fx_add.ring(global_position.x + face * 40.0, global_position.y - 72.0, 20.0, 70.0, col, 0.35, 5.0)


## Signature jutsu. Each hero carries a different one: a rushing gale orb, an
## exploding ember or a lightning step that chains to nearby foes.
func _tick_orb(dt: float) -> void:
	orb_t -= dt
	var big := mantle
	var dm := float(stats["dmg"])
	var col: Color = G.hero["color"]
	if orb_kind == "frost":
		velocity = Vector2(face * (900.0 if big else 780.0), 0.0)
		var fr := 62.0 if big else 54.0
		var fo := global_position + Vector2(face * (66.0 if big else 56.0), -74.0)
		for i in 3:
			world.fx_add.flame(fo.x + randf_range(-16.0, 16.0), fo.y + randf_range(-16.0, 16.0), -face * randf_range(100.0, 260.0),
				randf_range(-40.0, 40.0), randf_range(0.3, 0.5), randf_range(8.0, 14.0), Color("9fe8ff") if randf() < 0.5 else Color("ffffff"))
		world.fx_add.glow(fo.x, fo.y, 90.0, Color("bfe8ff"), 0.12)
		for e in world.enemies:
			if e.dead or not e.targetable or orb_hit.has(e):
				continue
			var fb: Rect2 = e.hurtbox()
			if fo.x + fr > fb.position.x and fo.x - fr < fb.end.x and fo.y + fr > fb.position.y and fo.y - fr < fb.end.y:
				orb_hit[e] = true
				world.hit_enemy(e, (30.0 if big else 24.0) * dm, Vector2(face * 240.0, -120.0), 0.2, false, "orb")
				e.freeze(2.4)
				Sfx.play("block", -4.0, 1.4)
				world.fx_add.ring(fo.x, fo.y, fr, 100.0, Color("ffffff"), 0.35, 5.0)
		if orb_t <= 0.0:
			velocity.x = face * 180.0
			world.fx_add.ring(fo.x, fo.y, fr, 160.0, Color("9fe8ff"), 0.4, 6.0)
		physics_step(dt, 0.0)
		return
	if orb_kind == "quake":
		velocity = Vector2.ZERO
		inv = maxf(inv, 0.2)
		if orb_t <= 0.0:
			world.slam(global_position.x + face * 70.0, 240.0, 40.0 * dm)
			world.shake(18.0)
			world.flash(Color("ffd27a"), 0.25)
			Sfx.play("boom", 0.0)
		physics_step(dt, 0.0)
		return
	if orb_kind == "thunder" or orb_kind == "shadow":
		velocity = Vector2(face * (3400.0 if orb_kind == "thunder" else 3000.0), 0.0)
		_ghost_t -= dt
		if _ghost_t <= 0.0:
			_ghost_t = 0.02
			world.spawn_ghost(rig, col)
		var x0 := minf(_orb_prev_x, global_position.x) - 34.0
		var x1 := maxf(_orb_prev_x, global_position.x) + 34.0
		var swept := Rect2(x0, global_position.y - 130.0, x1 - x0, 140.0)
		for e in world.enemies:
			if e.dead or not e.targetable or orb_hit.has(e):
				continue
			if swept.intersects(e.hurtbox()):
				orb_hit[e] = true
				world.hit_enemy(e, (36.0 if big else 28.0) * dm, Vector2(face * 420.0, -380.0), 0.6, true, "orb")
				world.fx_add.bolt(center(), e.center(), col, 5.0, 0.16)
				Sfx.play("zap", -3.0)
		_orb_prev_x = global_position.x
		if orb_t <= 0.0:
			velocity.x = 0.0
			var chained := 0
			for e in world.enemies:
				if chained >= 5:
					break
				if e.dead or not e.targetable or orb_kind != "thunder":
					continue
				if e.center().distance_to(center()) < 340.0:
					world.fx_add.bolt(center(), e.center(), col, 5.0, 0.2)
					world.hit_enemy(e, 14.0 * dm, Vector2.ZERO, 0.3, false, "zap")
					chained += 1
			if chained > 0:
				Sfx.play("thunder", -3.0)
			if orb_kind == "shadow":
				for i in 2:
					var echo: Node2D = world.spawn_clone(global_position + Vector2((i * 2 - 1) * 60.0, 0.0), face)
					echo.life = 4.0
					echo.max_life = 4.0
			world.fx_add.ring(global_position.x, global_position.y - 60.0, 20.0, 150.0, col, 0.3, 5.0)
		physics_step(dt, 0.0)
		return
	if orb_kind == "ember":
		velocity = Vector2(face * (980.0 if big else 860.0), 0.0)
		var er := 60.0 if big else 50.0
		var eo := global_position + Vector2(face * (66.0 if big else 54.0), -74.0)
		for i in 3:
			world.fx_add.flame(eo.x + randf_range(-14.0, 14.0), eo.y + randf_range(-14.0, 14.0), -face * randf_range(120.0, 320.0),
				randf_range(-60.0, 60.0), randf_range(0.28, 0.45), randf_range(9.0, 16.0), Color("ff5a00") if randf() < 0.5 else Color("ffd23a"))
		world.fx_add.glow(eo.x, eo.y, 80.0, Color("ff9b1a"), 0.12)
		for e in world.enemies:
			if e.dead or not e.targetable or orb_hit.has(e):
				continue
			var eb: Rect2 = e.hurtbox()
			if eo.x + er > eb.position.x and eo.x - er < eb.end.x and eo.y + er > eb.position.y and eo.y - er < eb.end.y:
				orb_hit[e] = true
				world.hit_enemy(e, (40.0 if big else 30.0) * dm, Vector2(face * 760.0, -480.0), 0.8, true, "orb")
				e.ignite(3.0)
				Sfx.play("boom", -4.0)
				world.fx_add.ring(eo.x, eo.y, er, 120.0, Color("ffd27a"), 0.4, 7.0)
		if orb_t <= 0.0:
			velocity.x = face * 200.0
			world.explode(eo, 170.0, 0.0, (44.0 if big else 32.0) * dm, null, false)
		physics_step(dt, 0.0)
		return
	velocity = Vector2(face * (1300.0 if big else 1080.0), 0.0)
	var r := 58.0 if big else 40.0
	var o := global_position + Vector2(face * (64.0 if big else 50.0), -74.0)
	world.fx_add.flame(o.x + randf_range(-10.0, 10.0), o.y + randf_range(-10.0, 10.0), -face * randf_range(120.0, 320.0),
		randf_range(-60.0, 60.0), 0.28, randf_range(6.0, 11.0), col)
	for e in world.enemies:
		if e.dead or not e.targetable or orb_hit.has(e):
			continue
		var eb2: Rect2 = e.hurtbox()
		if o.x + r > eb2.position.x and o.x - r < eb2.end.x and o.y + r > eb2.position.y and o.y - r < eb2.end.y:
			orb_hit[e] = true
			world.hit_enemy(e, (48.0 if big else 40.0) * dm, Vector2(face * 980.0, -620.0), 1.0, true, "orb")
			Sfx.play("boom", -3.0)
			world.fx_add.ring(o.x, o.y, r, 120.0, Color("bfe8ff"), 0.4, 7.0)
			for i in 10:
				world.fx_add.flame(o.x, o.y, randf_range(-500.0, 500.0), randf_range(-500.0, 500.0), 0.4, randf_range(6.0, 12.0), Color("9fe8ff"))
	if orb_t <= 0.0:
		velocity.x = face * 260.0
		world.fx_add.ring(o.x, o.y, r * 0.8, 60.0, Color.WHITE, 0.3, 4.0)
	physics_step(dt, 0.0)


func _try_clones() -> void:
	if clone_cd_t > 0.0:
		return
	if chakra < CLONE_COST:
		_fail("Need chakra!")
		return
	chakra -= CLONE_COST
	clone_cd_t = 1.2 * float(stats["cdr"])
	_seal()
	Sfx.play("clones", -2.0)
	world.text.add(global_position.x, global_position.y - 150.0, "Echo Clone Jutsu!", G.C_GOLD, 30.0, 1.0)
	var n := int(stats["clone_count"])
	for i in n:
		var side := -1.0 if i % 2 == 0 else 1.0
		@warning_ignore("integer_division")
		var ox := side * (54.0 + 34.0 * (i / 2))
		world.spawn_clone(global_position + Vector2(ox, 0.0), face)


func _try_swap() -> void:
	if swap_cd_t > 0.0:
		return
	if chakra < SWAP_COST:
		_fail("Need chakra!")
		return
	chakra -= SWAP_COST
	swap_cd_t = 0.8 * float(stats["cdr"])
	world.spawn_log(global_position, face)
	world.fx.puff(global_position.x, global_position.y, 14)
	Sfx.play("swap", -2.0)
	var tgt: Node2D = null
	var bd := 720.0
	for e in world.enemies:
		if e.dead or not e.targetable:
			continue
		var d := absf(e.global_position.x - global_position.x)
		if d < bd:
			bd = d
			tgt = e
	if tgt != null:
		var tx: float = tgt.global_position.x - float(tgt.face) * 92.0
		global_position = Vector2(clampf(tx, 30.0, G.ARENA_W - 30.0), tgt.global_position.y)
		face = 1 if tgt.global_position.x > global_position.x else -1
	else:
		global_position.x = clampf(global_position.x - face * 260.0, 30.0, G.ARENA_W - 30.0)
	velocity = Vector2(0.0, -240.0)
	inv = maxf(inv, 0.6)
	hurt_t = 0.0
	focusing = false
	orb_t = 0.0
	dash_t = 0.0
	rig.reset_cloth()
	world.fx.puff(global_position.x, global_position.y, 10)
	world.text.add(global_position.x, global_position.y - 140.0, "Decoy Swap!", Color("c9e0ff"), 24.0, 0.8)


func _try_mantle() -> void:
	if mantle:
		return
	if storm < 100.0:
		Sfx.play("fail", -8.0)
		return
	mantle = true
	mantle_t = MANTLE_TIME
	world.mission_add("ult")
	world.feat("mantle")
	world.cut_in.emit("mantle", "STORM MANTLE")
	world.haptic(30)
	_seal()
	storm = 0.0
	chakra = max_chakra
	heal(max_hp * 0.15)
	Sfx.play("mantle", 0.0)
	world.shake(22.0)
	world.flash(Color("59c8ff"), 0.5)
	world.fx_add.ring(global_position.x, global_position.y - 60.0, 30.0, 260.0, Color("59c8ff"), 0.6, 12.0)
	world.fx_add.ring(global_position.x, global_position.y - 60.0, 10.0, 160.0, Color.WHITE, 0.8, 7.0)
	for e in world.enemies:
		if e.dead or not e.targetable:
			continue
		if absf(e.global_position.x - global_position.x) < 380.0 and absf(e.global_position.y - global_position.y) < 260.0:
			var dir := 1.0 if e.global_position.x > global_position.x else -1.0
			world.hit_enemy(e, 18.0, Vector2(dir * 800.0, -600.0), 0.9, true, "mantle")


func _end_mantle() -> void:
	mantle = false
	world.fx_add.ring(global_position.x, global_position.y - 60.0, 20.0, 180.0, Color("bfe8ff"), 0.5, 8.0)
	world.text.add(global_position.x, global_position.y - 140.0, "Mantle faded", Color("bfe8ff"), 22.0, 0.8)


func _try_ultimate() -> void:
	# A staggered boss at the brink of defeat asks for a finishing blow.
	var fin: Node2D = world.finish_target()
	if fin != null:
		world.finisher(fin)
		return
	if chakra < max_chakra - 0.5:
		_fail("Chakra not full!")
		return
	if world.enemies.is_empty():
		_fail("No targets!")
		return
	chakra = 0.0
	ult_t = 1.35
	ult_tick = 0.12
	inv = 2.2
	atk_t = 0.0
	pend_t = -1.0
	orb_t = 0.0
	dash_t = 0.0
	velocity = Vector2.ZERO
	Sfx.play("ult", 0.0)
	world.cut_in.emit("ult", G.hero["ult"])
	world.mission_add("ult")
	world.feat("ult")
	world.haptic(30)
	_seal()
	world.dim(0.55)
	world.hitstop(0.22)
	world.fx_add.ring(global_position.x, global_position.y - 60.0, 20.0, 420.0, Color.WHITE, 0.5, 10.0)


func _tick_ult(dt: float) -> void:
	ult_t -= dt
	ult_tick -= dt
	velocity = Vector2.ZERO
	if ult_tick <= 0.0:
		ult_tick = 0.075
		var targets: Array = []
		for e in world.enemies:
			if not e.dead and e.targetable and absf(e.global_position.x - global_position.x) < 900.0:
				targets.append(e)
		if targets.size() > 0:
			var e: Node2D = targets[randi() % targets.size()]
			var c: Vector2 = e.center()
			var a := randf() * TAU
			world.fx_add.slash(c.x, c.y, randf_range(60.0, 110.0), a, a + randf_range(1.6, 2.8) * (1.0 if randf() < 0.5 else -1.0), G.hero["color"], 0.2, 22.0)
			world.fx_add.bolt(Vector2(c.x + randf_range(-140.0, 140.0), c.y - 240.0), c, G.hero["color"], 3.0, 0.12)
			world.hit_enemy(e, 13.0 * float(stats["dmg"]), Vector2(randf_range(-80.0, 80.0), -60.0), 0.3, false, "ult")
			Sfx.play("swing", -7.0, randf_range(1.2, 1.6))
	if ult_t <= 0.0:
		world.dim(0.0)
		for e in world.enemies:
			if e.dead or not e.targetable or absf(e.global_position.x - global_position.x) > 950.0:
				continue
			var dir := 1.0 if e.global_position.x > global_position.x else -1.0
			world.hit_enemy(e, (90.0 if e.is_boss else 42.0) * float(stats["dmg"]), Vector2(dir * 700.0, -700.0), 1.2, true, "ult")
		world.shake(26.0)
		world.flash(Color.WHITE, 0.6)
		Sfx.play("boom", 0.0)
		world.fx_add.ring(global_position.x, global_position.y - 60.0, 40.0, 700.0, G.hero["color"], 0.7, 14.0)
		inv = 0.8
	physics_step(dt, 0.0)


func _start_dash(mv: float) -> void:
	dash_dir = (1 if mv > 0.0 else -1) if mv != 0.0 else face
	face = dash_dir
	dash_t = DASH_TIME
	dash_cd_t = float(stats["dash_cd"]) * float(stats["cdr"])
	_perfect_used = false
	if not on_ground:
		air_dash = true
	inv = maxf(inv, 0.28)
	atk_t = 0.0
	pend_t = -1.0
	_ghost_t = 0.0
	Sfx.play("dash", -4.0)
	world.fx.dust(global_position.x, global_position.y, 5)


func _tick_dash(dt: float) -> void:
	dash_t -= dt
	velocity = Vector2(dash_dir * DASH_SPEED, 0.0)
	_ghost_t -= dt
	if _ghost_t <= 0.0:
		_ghost_t = 0.035
		world.spawn_ghost(rig, G.hero["color"])
	if dash_t <= 0.0:
		velocity.x = dash_dir * BASE_SPEED * 0.8
	physics_step(dt, 0.0)


func _focus_zap(dt: float) -> void:
	_zap_t -= dt
	if _zap_t > 0.0:
		return
	_zap_t = 0.5
	for e in world.enemies:
		if e.dead or not e.targetable:
			continue
		if absf(e.global_position.x - global_position.x) < 280.0 and absf(e.global_position.y - global_position.y) < 160.0:
			world.fx_add.bolt(center(), e.center(), Color("d0b0ff"), 4.0, 0.14)
			world.hit_enemy(e, 8.0, Vector2.ZERO, 0.25, false, "zap")
			Sfx.play("zap", -8.0)


## Called by World when an enemy attack connects. Returns true on a real hit.
func take_damage(dmg: float, kx: float, _src: Node2D = null) -> bool:
	if dead or ult_t > 0.0:
		return false
	if inv > 0.0:
		# Dashing through an attack at the last moment is a perfect dodge.
		if dash_t > 0.0 and not _perfect_used:
			_perfect_used = true
			world.perfect_dodge()
		return false
	dmg *= world.mod_dmg_in
	if blocking and kx * face < 0.0:
		if block_t <= 0.18:
			world.parry(_src)
			return false
		guard_hp -= dmg
		hp -= maxf(1.0, roundf(dmg * 0.15))
		velocity.x = kx * 0.45
		inv = maxf(inv, 0.12)
		world.on_player_block(dmg)
		if guard_hp <= 0.0:
			guard_hp = float(stats["guard"])
			blocking = false
			hurt_t = 0.7
			world.text.add(global_position.x, global_position.y - 150.0, "GUARD BREAK!", G.C_RED, 30.0, 1.0)
			Sfx.play("guard_break", -1.0)
		if hp <= 0.0:
			hp = 0.0
			dead = true
			velocity = Vector2(kx, -500.0)
			world.on_player_died()
		return false
	if mantle:
		dmg *= 0.5
	dmg = roundf(dmg)
	hp -= dmg
	inv = 0.8
	hurt_t = 0.3
	hurt_flash = 0.12
	velocity = Vector2(kx, -340.0)
	focusing = false
	orb_t = 0.0
	atk_t = 0.0
	pend_t = -1.0
	pend_t2 = -1.0
	dash_t = 0.0
	dive_t = 0.0
	heavy_t = 0.0
	pend_ht = -1.0
	blocking = false
	world.on_player_hurt(dmg)
	world.haptic(45)
	if hp <= 0.0:
		if revive_ready:
			_revive()
		else:
			hp = 0.0
			dead = true
			velocity = Vector2(kx * 1.4, -700.0)
			world.on_player_died()
	return true


func _revive() -> void:
	revive_ready = false
	hp = max_hp * (0.4 + 0.1 * int(Save.mastery.get("wind", 0)))
	inv = 2.0
	world.text.add(global_position.x, global_position.y - 160.0, "SECOND WIND!", G.C_GOLD, 40.0, 1.4)
	world.fx_add.ring(global_position.x, global_position.y - 60.0, 30.0, 400.0, G.C_GOLD, 0.7, 12.0)
	world.flash(G.C_GOLD, 0.5)
	world.shake(18.0)
	Sfx.play("mantle", -2.0, 1.2)
	for e in world.enemies:
		if e.dead or not e.targetable:
			continue
		if absf(e.global_position.x - global_position.x) < 420.0:
			var dir := 1.0 if e.global_position.x > global_position.x else -1.0
			world.hit_enemy(e, 20.0, Vector2(dir * 800.0, -500.0), 1.0, true, "revive")


# ---------------------------------------------------------------------------
# visuals
# ---------------------------------------------------------------------------
func _process(dt: float) -> void:
	if world == null or rig == null:
		return
	if dead:
		rig.pose = "hurt"
		rig.dead_rot = move_toward(rig.dead_rot, 1.0, dt * 3.0)
	else:
		rig.dead_rot = 0.0
		if ult_t > 0.0:
			rig.pose = "atk%d" % (int(ult_t * 20.0) % 3)
		elif hurt_t > 0.0:
			rig.pose = "hurt"
		elif focusing:
			rig.pose = "charge"
		elif dive_t > 0.0:
			rig.pose = "dive"
		elif blocking:
			rig.pose = "guard"
		elif heavy_t > 0.0:
			rig.pose = "heavy_wind" if pend_ht > 0.0 else "heavy"
		elif orb_t > 0.0 or dash_t > 0.0:
			rig.pose = "dash"
		elif atk_t > 0.0:
			rig.pose = "atk%d" % combo
		elif throw_t > 0.0:
			rig.pose = "throw"
		elif not on_ground:
			rig.pose = "jump" if velocity.y < 0.0 else "fall"
		elif absf(velocity.x) > 50.0:
			rig.pose = "run"
		else:
			rig.pose = "idle"
	rig.weapon_shown = throw_t > 0.0
	rig.eye_glow = 1.0 if mantle else 0.0
	rig.outline_col = Color("bfe8ff") if mantle and randf() < 0.45 else NinjaRig.INK
	var blink := inv > 0.0 and not dead and ult_t <= 0.0 and dash_t <= 0.0 and int(inv * 20.0) % 2 == 0
	rig.modulate.a = 0.45 if blink else 1.0
	rig.squash = rig.squash.lerp(Vector2.ONE, 1.0 - exp(-14.0 * dt))
	update_rig(dt)
