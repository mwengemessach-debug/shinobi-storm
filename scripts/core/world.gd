extends Node2D
## The gameplay world: owns the arena, backdrop, entities, effects and camera,
## resolves combat and runs the wave loop.

signal wave_started(wave: int)
signal wave_cleared(wave: int, bonus: int)
signal boon_offered(options: Array)
signal run_ended(stats: Dictionary)
signal boss_changed(boss: Node2D)
signal banner_requested(title: String, sub: String, style: String)
signal biome_changed(index: int)
signal mission_completed(mission: Dictionary)
signal feat_earned(feat: Dictionary)
signal cut_in(kind: String, title: String)
signal boss_intro(boss: Node2D)
signal run_won(stats: Dictionary)

const Player = preload("res://scripts/actors/player.gd")
const Enemy = preload("res://scripts/actors/enemy.gd")
const Projectile = preload("res://scripts/actors/projectile.gd")
const Clone = preload("res://scripts/actors/clone.gd")
const Pickup = preload("res://scripts/actors/pickup.gd")
const Fx = preload("res://scripts/core/fx.gd")
const FxText = preload("res://scripts/core/fx_text.gd")
const Arena = preload("res://scripts/core/arena.gd")
const Backdrop = preload("res://scripts/core/backdrop.gd")
const Foreground = preload("res://scripts/core/foreground.gd")
const CameraRig = preload("res://scripts/core/camera_rig.gd")
const Ghost = preload("res://scripts/render/ghost.gd")

const SPAWN_CAP_BASE := 4

var post: Node = null
var backdrop: Backdrop
var arena: Arena
var foreground: Foreground
var cam: CameraRig
var fx: Fx
var fx_add: Fx
var text: FxText
var player: Player
var entities: Node2D

var enemies: Array = []
var clones: Array = []
var projectiles: Array = []
var pickups: Array = []
var hazards: Array = []
var logs: Array = []
var boss: Node2D = null

var running := false
var state := "idle"
var wave := 0
var wave_queue: Array = []
var score := 0
var combo := 0
var combo_t := 0.0
var max_combo := 0
var kills := 0
var run_time := 0.0
var biome: Dictionary = {}
var biome_index := 0
## Per-wave and per-run records used by ranks, missions and the run summary.
var wave_dmg := 0.0
var wave_time := 0.0
var scrolls_earned := 0
var missions: Array = []
var ranks := {"S": 0, "A": 0, "B": 0, "C": 0}
## "story" (waves with a boss every fifth), "rush" (bosses only) or "daily".
var mode := "story"
## Waves to play in order; empty means endless.
var wave_plan: Array = []
var wave_index := 0
## Run configuration from the caller (mode, chapter, tower, modifier).
var config := {}
var modifier := ""
var mod_dmg_out := 1.0
var mod_dmg_in := 1.0
var mod_speed := 1.0
var mod_no_regen := false
var mod_titan := false
var mod_swarm := false

var _spawn_t := 0.0
var _timer := 0.0
var _hitstop_t := 0.0
var _slow_t := 0.0
var _death_t := 0.0
var _fade_phase := 0
var _fade_t := 0.0
var _pending_biome := 0
var _lightning_t := 6.0
var _time := 0.0
var _kill_streak := 0
var _kill_streak_t := 0.0
var _counters := 0
var _perfects := 0
var _overlay: Node2D
var _tint: CanvasModulate


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	backdrop = Backdrop.new()
	layer.add_child(backdrop)

	arena = Arena.new()
	add_child(arena)
	entities = Node2D.new()
	entities.y_sort_enabled = true
	add_child(entities)
	_tint = CanvasModulate.new()
	add_child(_tint)

	_overlay = Node2D.new()
	_overlay.z_index = 8
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	fx = Fx.new()
	fx.z_index = 9
	add_child(fx)
	fx_add = Fx.new()
	fx_add.additive = true
	fx_add.z_index = 10
	add_child(fx_add)
	text = FxText.new()
	text.z_index = 11
	add_child(text)
	foreground = Foreground.new()
	foreground.z_index = 20
	add_child(foreground)
	cam = CameraRig.new()
	add_child(cam)

	player = Player.new()
	entities.add_child(player)
	player.setup(self)
	cam.target = player
	set_biome(0)
	attract()


func set_biome(index: int) -> void:
	biome_index = index
	biome = G.BIOMES[index]
	backdrop.set_biome(biome)
	arena.set_biome(biome)
	foreground.biome = biome
	_tint.color = biome["world_tint"]
	biome_changed.emit(index)


## Title-screen mode: the world idles while the camera drifts.
func attract() -> void:
	running = false
	state = "idle"
	Engine.time_scale = 1.0
	_clear_all()
	cam.target = null


func start_run(cfg := {}) -> void:
	config = cfg
	mode = String(cfg.get("mode", "story"))
	wave_plan = cfg.get("waves", [])
	wave_index = 0
	_apply_modifier(String(cfg.get("modifier", "")))
	_clear_all()
	Engine.time_scale = 1.0
	wave = 0
	score = 0
	combo = 0
	combo_t = 0.0
	max_combo = 0
	kills = 0
	run_time = 0.0
	wave_dmg = 0.0
	wave_time = 0.0
	scrolls_earned = 0
	missions = G.roll_missions()
	ranks = {"S": 0, "A": 0, "B": 0, "C": 0}
	_kill_streak = 0
	_kill_streak_t = 0.0
	_counters = 0
	_perfects = 0
	boss = null
	player.reset()
	player.input_enabled = true
	cam.target = player
	cam.snap_to(player.global_position.x)
	set_biome(G.biome_for_wave(int(wave_plan[0])) if wave_plan.size() > 0 else 0)
	running = true
	state = "cleared"
	_timer = 0.9
	_fade_phase = 0
	if post != null:
		post.fade = 0.0
		post.dim_target = 0.0
	boss_changed.emit(null)
	Sfx.music(_battle_track())
	banner(G.hero["name"], G.hero["title"], "wave")


## Drops projectiles and pickups that were freed or queued for deletion. Runs
## every tick, including while hit-stop freezes the simulation.
func _prune() -> void:
	var i := projectiles.size() - 1
	while i >= 0:
		var pr = projectiles[i]
		if not is_instance_valid(pr) or pr.is_queued_for_deletion():
			projectiles.remove_at(i)
		i -= 1
	i = pickups.size() - 1
	while i >= 0:
		var k = pickups[i]
		if not is_instance_valid(k) or k.is_queued_for_deletion():
			pickups.remove_at(i)
		i -= 1


func _apply_modifier(id: String) -> void:
	modifier = id
	mod_dmg_out = 2.0 if id == "glass" else 1.0
	mod_dmg_in = 2.0 if id == "glass" else 1.0
	mod_speed = 1.25 if id == "haste" else 1.0
	mod_no_regen = id == "drought"
	mod_titan = id == "titan"
	mod_swarm = id == "swarm"


## Battle theme of the current biome.
func _battle_track() -> String:
	return ["battle", "night", "storm"][biome_index % 3]


func _clear_all() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	for c in clones:
		if is_instance_valid(c):
			c.queue_free()
	clones.clear()
	for pr in projectiles:
		if is_instance_valid(pr):
			pr.queue_free()
	projectiles.clear()
	for k in pickups:
		if is_instance_valid(k):
			k.queue_free()
	pickups.clear()
	hazards.clear()
	logs.clear()
	fx.clear()
	fx_add.clear()
	text.clear()
	player.storm = 0.0
	player.mantle = false
	player.ult_t = 0.0


# ---------------------------------------------------------------------------
# helpers used by actors
# ---------------------------------------------------------------------------
func mult() -> float:
	return 1.0 + minf(4.0, floorf(combo / 10.0)) * 0.25


func shake(amount: float) -> void:
	cam.shake(amount)


func hitstop(t: float) -> void:
	_hitstop_t = maxf(_hitstop_t, t)


func slowmo(scale: float, dur: float) -> void:
	Engine.time_scale = scale
	_slow_t = dur


func flash(color: Color, alpha: float) -> void:
	if post != null:
		post.flash(color, alpha)


func dim(v: float) -> void:
	if post != null:
		post.dim_target = v


func banner(title: String, sub := "", style := "wave") -> void:
	banner_requested.emit(title, sub, style)


func view_left() -> float:
	return cam.get_screen_center_position().x - view_width() * 0.5


func view_width() -> float:
	return get_viewport_rect().size.x / maxf(cam.zoom.x, 0.01)


## Height of the surface directly under a point (platform top or ground).
func ground_below(pos: Vector2) -> float:
	var best := 0.0
	for p in G.PLATFORMS:
		var px: float = p["x"]
		var py: float = p["y"]
		var pw: float = p["w"]
		if pos.x >= px - 8.0 and pos.x <= px + pw + 8.0 and py >= pos.y - 4.0 and py < best:
			best = py
	return best


## Landing surface for simple kinematic bodies. Returns INF while airborne.
func surface_at(x: float, y_prev: float, y_new: float, allow_platforms: bool) -> float:
	if allow_platforms:
		for p in G.PLATFORMS:
			var px: float = p["x"]
			var py: float = p["y"]
			var pw: float = p["w"]
			if x >= px - 8.0 and x <= px + pw + 8.0 and y_prev <= py + 0.5 and y_new >= py:
				return py
	if y_new >= 0.0 and y_prev <= 0.5:
		return 0.0
	return INF


func spawn_enemy(kind: String, at_x := INF) -> Node2D:
	var e := Enemy.new()
	entities.add_child(e)
	e.setup(self, kind, maxi(wave, 1))
	if mod_titan:
		e.max_hp = roundf(e.max_hp * 1.5)
		e.hp = e.max_hp
	e.spd_scale *= mod_speed
	var side := -1.0 if randf() < 0.5 else 1.0
	var x := at_x
	if x == INF:
		x = clampf(player.global_position.x + side * randf_range(340.0, 640.0), 60.0, G.ARENA_W - 60.0)
		if absf(x - player.global_position.x) < 240.0:
			x = clampf(player.global_position.x - side * randf_range(340.0, 560.0), 60.0, G.ARENA_W - 60.0)
	e.global_position = Vector2(x, -520.0 if e.is_boss else -720.0)
	e.face = 1 if player.global_position.x > x else -1
	enemies.append(e)
	if e.is_boss:
		boss = e
		boss_changed.emit(e)
		boss_intro.emit(e)
		for i in 26:
			fx.add({"t": "leaf", "x": x + randf_range(-70.0, 70.0), "y": randf_range(-560.0, -380.0), "vx": randf_range(-260.0, 260.0),
				"vy": randf_range(-200.0, 60.0), "g": 110.0, "life": randf_range(0.8, 1.5), "size": randf_range(5.0, 9.0),
				"col": Color("0b0a10"), "rot": randf() * TAU, "vr": randf_range(-8.0, 8.0), "add": false})
	return e


func spawn_projectile(d: Dictionary) -> Node2D:
	var pr := Projectile.new()
	add_child(pr)
	pr.setup(self, d)
	projectiles.append(pr)
	return pr


func spawn_clone(pos: Vector2, p_face: int) -> Node2D:
	var c := Clone.new()
	entities.add_child(c)
	c.setup(self, pos, p_face, 9.0 + float(player.stats["clone_count"]) * 0.5 - 1.0)
	clones.append(c)
	fx.puff(pos.x, pos.y, 10)
	return c


func spawn_pickup(kind: String, pos: Vector2, life := 12.0) -> void:
	var k := Pickup.new()
	entities.add_child(k)
	k.setup(self, kind, pos, life)
	pickups.append(k)


func spawn_log(pos: Vector2, p_face: int) -> void:
	logs.append({"x": pos.x, "y": pos.y, "vy": -200.0, "t": 1.4, "face": p_face, "rot": 0.0})


func spawn_ghost(rig: Node2D, tint: Color) -> void:
	var g := Ghost.new()
	g.global_position = rig.global_position
	g.scale = rig.scale
	g.st = rig.snapshot()
	g.tint = tint
	entities.add_child(g)


func add_hazard(d: Dictionary) -> void:
	var h := d.duplicate()
	h["t"] = 0.0
	hazards.append(h)


# ---------------------------------------------------------------------------
# combat
# ---------------------------------------------------------------------------
func hurt_player(dmg: float, kx: float, src: Node2D = null) -> bool:
	return player.take_damage(dmg, kx, src)


func on_player_hurt(dmg: float) -> void:
	wave_dmg += dmg
	shake(10.0)
	Sfx.play("hurt", -1.0)
	text.add(player.global_position.x, player.global_position.y - 130.0, "-" + str(int(dmg)), G.C_RED, 28.0, 0.8)
	fx_add.sparks(player.global_position.x, player.global_position.y - 60.0, 8, Color("ff9a9a"), Color("ff5a5a"), 450.0)
	flash(G.C_RED, 0.24)
	combo = int(combo / 2)
	if not player.mantle:
		player.storm = minf(100.0, player.storm + dmg * 0.7 * float(player.stats["storm_gain"]))


func on_player_died() -> void:
	state = "dead"
	_death_t = 2.0
	slowmo(0.35, 2.0)
	Sfx.music("", 1.5)
	Sfx.play("game_over", 0.0)
	shake(20.0)
	flash(G.C_RED, 0.4)


## Applies a player attack to every enemy inside `rect`, and deflects
## enemy projectiles caught in the swing.
func melee_sweep(rect: Rect2, dmg: float, knock: Vector2, stun: float, heavy: bool) -> void:
	var any := false
	for e in enemies:
		if e.dead or not e.targetable:
			continue
		if rect.intersects(e.hurtbox()) and hit_enemy(e, dmg, knock, stun, heavy, "melee"):
			any = true
	var grown := rect.grow(12.0)
	for pr in projectiles:
		if not is_instance_valid(pr) or pr.own != "e" or not (pr.kind in ["shuriken", "feather", "talisman"]):
			continue
		if grown.has_point(pr.global_position):
			pr.vel = Vector2(-pr.vel.x * 1.3, -pr.vel.y * 0.5 - 60.0)
			pr.own = "p"
			pr.dmg = 14.0 * float(player.stats["deflect"])
			pr.homing = 0.0
			pr.life = 2.0
			Sfx.play("deflect", -2.0)
			fx_add.sparks(pr.global_position.x, pr.global_position.y, 7, Color("ffffff"), Color("9fe8ff"), 500.0)
			text.add(pr.global_position.x, pr.global_position.y - 24.0, "DEFLECT!", G.C_CYAN, 22.0, 0.7)
			mission_add("deflect")
	if any:
		Sfx.play("heavy" if heavy else "hit", -2.0)
	if heavy and float(player.stats["chain"]) > 0.0:
		_chain_lightning(int(player.stats["chain"]))


func _chain_lightning(count: int) -> void:
	var origin := player.center()
	var hits := 0
	for e in enemies:
		if hits >= count:
			break
		if e.dead or not e.targetable or e.hp <= 0.0:
			continue
		if e.center().distance_to(origin) < 460.0:
			fx_add.bolt(origin, e.center(), Color("b79bff"), 5.0, 0.18)
			hit_enemy(e, 9.0 * float(player.stats["dmg"]), Vector2.ZERO, 0.2, false, "zap")
			hits += 1
	if hits > 0:
		Sfx.play("zap", -4.0)


func hit_enemy(e: Node2D, dmg: float, knock: Vector2, stun: float, heavy: bool, src := "") -> bool:
	if e.dead or not e.targetable:
		return false
	var p := player
	if p.mantle:
		dmg *= 1.6
	dmg *= mod_dmg_out
	var burn := src == "burn"
	# Striking an enemy out of its wind-up is a counter hit.
	var counter: bool = src == "melee" and e.stun <= 0.0 and (e.state == "windup" or e.state == "appear")
	if counter:
		dmg *= 1.6
	if e.kind == "bulwark" and e.guard_broken <= 0.0 and knock.x * e.face < 0.0 and not (src in ["orb", "ult", "mantle", "explosion", "zap", "revive", "slam", "finisher"]):
		e.guard -= 3.0 if heavy else 1.0
		fx_add.sparks(e.global_position.x + e.face * 24.0, e.global_position.y - 62.0, 8, Color("ffffff"), Color("b8c4d4"), 520.0)
		Sfx.play("block", -3.0)
		text.add(e.global_position.x, e.global_position.y - 150.0, "GUARD", Color("b8c4d4"), 22.0, 0.6)
		if e.guard <= 0.0:
			e.break_guard()
		if not heavy:
			return false
		dmg *= 0.5
	if float(p.stats["execute"]) > 0.0 and e.hp < e.max_hp * 0.3:
		dmg *= 1.0 + float(p.stats["execute"])
	dmg = roundf(dmg * (1.0 + randf() * 0.15))
	e.hp -= dmg
	e.hurt_flash = 0.14
	var armor := 1.0
	if e.is_boss:
		armor = 0.55 if heavy else 0.12
	elif e.kind == "crusher":
		armor = 0.8 if heavy else 0.35
	e.velocity = Vector2(knock.x * armor, knock.y * armor if knock.y != 0.0 else e.velocity.y)
	if e.is_boss:
		if heavy and e.state in ["chase", "recover"]:
			e.stun = 0.25
			e.state = "chase"
	elif stun * armor > 0.15:
		e.stun = stun * armor
		if e.state != "drop":
			e.state = "chase"
	var c: Vector2 = e.center()
	if burn:
		fx_add.sparks(c.x, c.y, 4, Color("ffd23a"), Color("ff7b1c"), 300.0)
	else:
		fx_add.sparks(c.x, c.y, 16 if heavy else 9, Color("fff6c2"), Color("ffb13b"), 760.0 if heavy else 480.0)
	if heavy and not burn:
		fx_add.glow(c.x, c.y, 70.0, Color(1.0, 0.95, 0.8), 0.14)
	if not burn:
		text.add(c.x, e.global_position.y - e.body_h * float(e.def["sc"]) - 18.0, str(int(dmg)), G.C_GOLD if heavy else Color.WHITE, 34.0 if heavy else 26.0, 0.7)
	combo += 1
	combo_t = 2.3
	max_combo = maxi(max_combo, combo)
	score += roundi(dmg * mult())
	if not p.mantle:
		p.storm = minf(100.0, p.storm + dmg * 0.32 * float(p.stats["storm_gain"]))
	if not burn:
		hitstop(0.07 if heavy else 0.035)
		if heavy:
			shake(8.0)
			cam.punch(0.035)
			haptic(14)
	if counter:
		_counter(e)
	if e.hp <= 0.0:
		_kill_enemy(e, knock)
	return true


## A counter hit interrupts the attack that was about to land.
func _counter(e: Node2D) -> void:
	var c: Vector2 = e.center()
	text.add(c.x, e.global_position.y - e.body_h * float(e.def["sc"]) - 52.0, "COUNTER!", G.C_CYAN, 32.0, 0.9)
	_counters += 1
	if _counters >= 5:
		feat("counter")
	Sfx.play("counter", -1.0)
	hitstop(0.1)
	shake(10.0)
	if e.is_boss:
		e.stun = maxf(e.stun, 0.3)
		e.atk_cd = maxf(e.atk_cd, 1.0)
	else:
		e.stun = maxf(e.stun, 0.6)
		e.atk_cd = maxf(e.atk_cd, 0.8)
	e.state = "chase"


func _kill_enemy(e: Node2D, knock: Vector2) -> void:
	kills += 1
	var pts := roundi(float(e.def["score"]) * mult() * (1.0 + wave * 0.1))
	score += pts
	text.add(e.global_position.x, e.global_position.y - e.body_h * float(e.def["sc"]) - 52.0, "+" + str(pts), G.C_ORANGE, 24.0, 1.0)
	mission_add("kills")
	_kill_streak = _kill_streak + 1 if _kill_streak_t > 0.0 else 1
	_kill_streak_t = 1.8
	if _kill_streak in [3, 5, 8, 12]:
		var callout: String = {3: "TRIPLE!", 5: "RAMPAGE!", 8: "UNSTOPPABLE!", 12: "STORM GOD!"}[_kill_streak]
		text.add(player.global_position.x, player.global_position.y - 190.0, callout, G.C_GOLD, 42.0, 1.1)
		score += 100 * _kill_streak
		Sfx.play("rank", -3.0, 1.0 + _kill_streak * 0.03)
	feat("first_blood")
	if _kill_streak >= 5:
		feat("streak")
	if float(player.stats["lifesteal"]) > 0.0:
		player.heal(float(player.stats["lifesteal"]))
	if e.kind == "bomber" and not e.primed:
		e.arm(knock)
		Sfx.play("fuse", -6.0, 1.3)
		return
	e.dead = true
	fx.puff(e.global_position.x, e.global_position.y, 50 if e.is_boss else 18)
	Sfx.play("poof", -3.0)
	if e.is_boss:
		_boss_defeated(e, pts)
		return
	if state == "fight" and wave_queue.is_empty() and enemies.size() == 1:
		_finisher(e)
	var r := randf()
	if r < 0.13:
		spawn_pickup("ramen", e.global_position + Vector2(0.0, -50.0))
	elif r < 0.27:
		spawn_pickup("scroll", e.global_position + Vector2(0.0, -50.0))
	elif r < 0.31:
		spawn_pickup("shard", e.global_position + Vector2(0.0, -50.0))


## The last enemy of a wave goes down in slow motion.
func _finisher(e: Node2D) -> void:
	slowmo(0.2, 0.8)
	cam.punch(0.12)
	flash(Color.WHITE, 0.4)
	text.add(e.global_position.x, e.global_position.y - 170.0, "FINISH!", G.C_GOLD, 54.0, 1.3)
	Sfx.play("finish", 0.0)
	haptic(30)


func _boss_defeated(e: Node2D, pts: int) -> void:
	mission_add("boss")
	boss = null
	# The fight ends with the boss: the rest of the war band breaks and runs.
	for other in enemies:
		if other != e and not other.dead:
			fx.puff(other.global_position.x, other.global_position.y, 12)
			other.dead = true
	wave_queue.clear()
	hazards.clear()
	boss_changed.emit(null)
	Sfx.play("boom", 0.0)
	shake(26.0)
	flash(Color.WHITE, 0.7)
	slowmo(0.3, 0.9)
	for i in 6:
		fx_add.sparks(e.global_position.x + randf_range(-60.0, 60.0), e.global_position.y - randf_range(20.0, 130.0), 14, Color("fff6c2"), Color("ffb13b"), 900.0)
	var sub := "+%d  ·  The village is safe… for now" % pts
	if mode == "rush" and wave == 15:
		scrolls_earned += 10
		feat("rush")
		sub = "RUSH CLEARED   ·   +%d   ·   +10 scrolls" % pts
	banner("BOSS DEFEATED", sub, "boss")
	feat("boss")
	spawn_pickup("ramen", e.global_position + Vector2(-40.0, -70.0), 16.0)
	spawn_pickup("scroll", e.global_position + Vector2(40.0, -70.0), 16.0)
	spawn_pickup("shard", e.global_position + Vector2(0.0, -90.0), 16.0)
	Sfx.music(_battle_track(), 1.5)


## A melee swing from an enemy. Returns true when it connected.
func enemy_strike(e: Node2D, reach: float, height: float, dmg: float, kb: float) -> bool:
	var x0: float = e.global_position.x - 10.0 if e.face > 0 else e.global_position.x - reach
	var rect := Rect2(x0, e.global_position.y - height, reach + 10.0, height)
	var hit := false
	if not player.dead and rect.intersects(player.hurtbox()):
		hit = hurt_player(dmg, e.face * kb, e)
	for c in clones:
		if c.life > 0.0 and rect.intersects(c.hurtbox()):
			c.pop()
	return hit


func explode(pos: Vector2, radius: float, dmg_player: float, dmg_enemies: float, src: Node2D, hurt: bool) -> void:
	Sfx.play("boom", 0.0)
	shake(14.0)
	fx_add.ring(pos.x, pos.y, 20.0, radius * 1.6, Color("ff9b1a"), 0.45, 9.0)
	fx_add.glow(pos.x, pos.y, radius * 1.3, Color("ffd27a"), 0.2)
	for i in 22:
		fx_add.flame(pos.x, minf(pos.y, -6.0), randf_range(-420.0, 420.0), randf_range(-520.0, 80.0), randf_range(0.3, 0.6), randf_range(9.0, 18.0), Color("ff4a00") if randf() < 0.5 else Color("ffd23a"))
	fx.debris(pos.x, minf(pos.y, -4.0), 8, Color("4a3a30"))
	flash(Color("ffb13b"), 0.22)
	if dmg_enemies > 0.0:
		for e in enemies:
			if e == src or e.dead or not e.targetable:
				continue
			if e.center().distance_to(pos) < radius + 30.0:
				hit_enemy(e, dmg_enemies, Vector2((1.0 if e.global_position.x > pos.x else -1.0) * 520.0, -420.0), 0.6, true, "explosion")
	if dmg_player > 0.0 and hurt and not player.dead:
		if absf(player.global_position.x - pos.x) < radius and absf(player.center().y - pos.y) < radius + 30.0:
			hurt_player(dmg_player, (1.0 if player.global_position.x > pos.x else -1.0) * 460.0, src)


func collect_pickup(kind: String) -> void:
	var p := player
	var x := p.global_position.x
	var y := p.global_position.y - 150.0
	match kind:
		"ramen":
			p.heal(30.0)
			text.add(x, y, "+30 HP  ·  Ramen!", G.C_HP, 24.0, 1.0)
			Sfx.play("pickup", -2.0)
			fx_add.glow(x, y + 80.0, 70.0, G.C_HP, 0.3)
		"scroll":
			p.chakra = p.max_chakra
			p.storm = minf(100.0, p.storm + 15.0)
			text.add(x, y, "Chakra scroll!", G.C_CYAN, 24.0, 1.0)
			Sfx.play("pickup", -2.0, 1.2)
			fx_add.glow(x, y + 80.0, 70.0, G.C_CYAN, 0.3)
		"shard":
			p.storm = minf(100.0, p.storm + 35.0)
			text.add(x, y, "Storm shard!", G.C_STORM, 24.0, 1.0)
			Sfx.play("pickup", -2.0, 1.4)
			fx_add.glow(x, y + 80.0, 70.0, G.C_STORM, 0.3)


# ---------------------------------------------------------------------------
# wave loop
# ---------------------------------------------------------------------------
func _build_wave(w: int) -> Array:
	var q: Array = []
	var boss_wave := w % 5 == 0
	var budget := 2.5 + w * 1.5
	var pool: Array = [["rogue", 1.0]]
	if w >= 2:
		pool.append(["slinger", 1.5])
	if w >= 3:
		pool.append(["crusher", 3.0])
		pool.append(["bomber", 2.0])
	if w >= 4:
		pool.append(["wraith", 2.5])
	if w >= 6:
		pool.append(["bulwark", 2.5])
	if boss_wave:
		budget = 2.0 + w * 0.45
		pool = [["rogue", 1.0]]
		if w >= 10:
			pool.append(["slinger", 1.5])
	var guard := 0
	while budget > 0.5 and guard < 40:
		guard += 1
		var pick: Array = pool[randi() % pool.size()]
		if float(pick[1]) > budget + 0.5:
			pick = pool[0]
		q.append(pick[0])
		budget -= float(pick[1])
	if boss_wave:
		q.push_front(G.boss_for_wave(w))
	return q


func _begin_next_wave() -> void:
	if wave_plan.size() > 0:
		wave = int(wave_plan[wave_index])
		wave_index += 1
	else:
		wave += 1
	Sfx.music("boss" if wave % 5 == 0 else _battle_track())
	wave_queue = _build_wave(wave)
	if mod_swarm:
		for k in _build_wave(wave):
			if not (k in G.BOSS_ORDER):
				wave_queue.append(k)
	_spawn_t = 1.5
	state = "fight"
	if wave % 5 == 0:
		banner("WAVE %d" % wave, "A boss of the Ashen Hand approaches…", "boss")
		Sfx.play("boss_warning", 0.0)
		Sfx.music("boss", 0.6)
	else:
		banner("WAVE %d" % wave, G.WAVE_QUOTES[wave % G.WAVE_QUOTES.size()], "wave")
		Sfx.play("wave_start", -2.0)
	wave_started.emit(wave)


func _wave_clear() -> void:
	state = "cleared"
	_timer = 1.9
	var rank := _wave_rank()
	ranks[rank] += 1
	var bonus := roundi(wave * 250.0 * {"S": 1.5, "A": 1.25, "B": 1.0, "C": 0.8}[rank])
	var got: int = {"S": 3, "A": 2, "B": 1, "C": 0}[rank] * (2 if wave % 5 == 0 else 1)
	score += bonus
	scrolls_earned += got
	player.heal(20.0)
	player.chakra = player.max_chakra
	player.refresh_revive()
	if wave % 5 == 0:
		player.heal(player.max_hp * 0.4)
	if wave_dmg <= 0.0:
		mission_add("flawless")
		feat("flawless")
	if rank == "S" or rank == "A":
		mission_add("rank")
	if rank == "S":
		feat("rank_s")
	wave_dmg = 0.0
	wave_time = 0.0
	hazards.clear()
	banner("WAVE CLEAR", "RANK %s   ·   +%d bonus   ·   +%d scrolls" % [rank, bonus, got], "clear")
	Sfx.play("wave_clear", -1.0)
	if rank == "S":
		Sfx.play("rank", -2.0)
	wave_cleared.emit(wave, bonus)


## S needs a fast and untouched wave, A a quick one with little damage.
func _wave_rank() -> String:
	var par := 16.0 + wave * 2.0 + (14.0 if wave % 5 == 0 else 0.0)
	if wave_dmg <= 0.0 and wave_time <= par * 1.2:
		return "S"
	if wave_dmg <= 15.0 and wave_time <= par * 1.5:
		return "A"
	if wave_dmg <= 45.0:
		return "B"
	return "C"


# ---------------------------------------------------------------------------
# missions, bonuses and feedback
# ---------------------------------------------------------------------------
func mission_add(id: String, amount := 1) -> void:
	for m in missions:
		if m["id"] != id or m["done"]:
			continue
		m["progress"] = mini(int(m["n"]), int(m["progress"]) + amount)
		if int(m["progress"]) >= int(m["n"]):
			m["done"] = true
			scrolls_earned += int(m["scrolls"])
			score += 500
			Sfx.play("mission", 0.0)
			mission_completed.emit(m)


## For missions that track a peak (combo, wave reached) instead of a count.
func mission_max(id: String, value: int) -> void:
	for m in missions:
		if m["id"] == id or m["done"]:
			continue
		m["progress"] = mini(int(m["n"]), maxi(int(m["progress"]), value))
		if int(m["progress"]) >= int(m["n"]):
			mission_add(id, 0)


## Unlocks a feat the first time it is earned and announces it.
func feat(id: String) -> void:
	if Save.award_feat(id):
		feat_earned.emit(G.feat_def(id))


func perfect_dodge() -> void:
	_perfects += 1
	if _perfects >= 3:
		feat("perfect_dodge")
	slowmo(0.3, 0.5)
	flash(G.C_CYAN, 0.25)
	text.add(player.global_position.x, player.global_position.y - 170.0, "PERFECT DODGE!", G.C_CYAN, 36.0, 1.0)
	Sfx.play("perfect", 0.0)
	player.chakra = minf(player.max_chakra, player.chakra + 15.0)
	player.storm = minf(100.0, player.storm + 12.0)
	score += roundi(60.0 * mult())
	haptic(20)


func boss_arrived(b: Node2D) -> void:
	slowmo(0.45, 0.5)
	banner(String(b.boss_name), String(b.boss_title), "boss")
	Sfx.play("roar", -1.0)


## Short vibration pulses on phones.
func haptic(ms: int) -> void:
	if Save.settings["vibration"] and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


func roll_boons() -> Array:
	var pool: Array = []
	for b in G.BOONS:
		if player.boon_stacks(b["id"]) < int(b["max"]):
			pool.append(b)
	pool.shuffle()
	return pool.slice(0, 3)


func choose_boon(id: String) -> void:
	if state != "boon":
		return
	player.apply_boon(id)
	for b in G.BOONS:
		if b["id"] == id:
			text.add(player.global_position.x, player.global_position.y - 160.0, String(b["name"]) + " +1", b["color"], 30.0, 1.4)
			fx_add.ring(player.global_position.x, player.global_position.y - 60.0, 20.0, 200.0, b["color"], 0.6, 8.0)
	Sfx.play("pickup", -1.0, 0.9)
	player.input_enabled = true
	var next_biome := G.biome_for_wave(wave + 1)
	if next_biome != biome_index:
		_pending_biome = next_biome
		_fade_phase = 1
		_fade_t = 0.55
		state = "transition"
	else:
		_begin_next_wave()


func enemies_left() -> int:
	return wave_queue.size() + enemies.size()


# ---------------------------------------------------------------------------
# simulation
# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	if _slow_t > 0.0:
		_slow_t -= real
		if _slow_t <= 0.0:
			Engine.time_scale = 1.0
	_tick_fade(real)
	_prune()
	if _hitstop_t > 0.0:
		_hitstop_t -= real
		if running:
			player.latch_input()
		return
	var dt := delta
	_time += dt
	if running:
		run_time += dt
		wave_time += dt
		_kill_streak_t -= dt
		if _kill_streak_t <= 0.0:
			_kill_streak = 0
		mission_max("wave", wave)
		mission_max("combo", combo)
		if combo >= 30:
			feat("combo_30")
		if combo >= 60:
			feat("combo_60")
		if wave >= 10:
			feat("wave_10")
		if wave >= 20:
			feat("wave_20")
		player.tick(dt)
		for e in enemies:
			if not e.dead:
				e.tick(dt)
		var i := enemies.size() - 1
		while i >= 0:
			var e: Node2D = enemies[i]
			if e.dead:
				enemies.remove_at(i)
				e.queue_free()
			i -= 1
		for c in clones:
			c.tick(dt)
		i = clones.size() - 1
		while i >= 0:
			var c: Node2D = clones[i]
			if c.life <= 0.0:
				fx.puff(c.global_position.x, c.global_position.y, 10)
				Sfx.play("poof", -9.0, 1.3)
				clones.remove_at(i)
				c.queue_free()
			i -= 1
		for pr in projectiles:
			pr.tick(dt)
		for k in pickups:
			k.tick(dt)
		_tick_hazards(dt)
		_tick_logs(dt)
		_tick_wave(dt)
		combo_t -= dt
		if combo_t <= 0.0:
			combo = 0
	else:
		_tick_attract()
	_tick_ambient(dt)
	fx.tick(dt)
	fx_add.tick(dt)
	text.tick(dt)


func _tick_wave(dt: float) -> void:
	match state:
		"fight":
			if wave_queue.size() > 0:
				_spawn_t -= dt
				@warning_ignore("integer_division")
				var cap := mini(SPAWN_CAP_BASE + wave / 2, 9)
				if _spawn_t <= 0.0 and enemies.size() < cap:
					spawn_enemy(wave_queue.pop_front())
					_spawn_t = randf_range(0.6, 1.4)
			elif enemies.is_empty() and not player.dead:
				_wave_clear()
		"cleared":
			_timer -= dt
			if _timer <= 0.0 and not player.dead:
				if _is_final_wave():
					_win_run()
					return
				var opts := roll_boons() if wave > 0 else []
				if opts.is_empty():
					_begin_next_wave()
				else:
					state = "boon"
					player.input_enabled = false
					boon_offered.emit(opts)
		"transition":
			pass
		"dead":
			_death_t -= dt / maxf(Engine.time_scale, 0.01)
			if _death_t <= 0.0:
				Engine.time_scale = 1.0
				running = false
				state = "idle"
				run_ended.emit(_run_stats(false))


func _is_final_wave() -> bool:
	return wave_plan.size() > 0 and wave_index >= wave_plan.size()


func _run_stats(victory: bool) -> Dictionary:
	var done := 0
	for m in missions:
		if m["done"]:
			done += 1
	return {"score": score, "wave": wave, "kills": kills, "max_combo": max_combo, "time": run_time,
		"scrolls": scrolls_earned, "missions": done, "ranks": ranks, "victory": victory}


## The last planned wave is cleared: the run is won.
func _win_run() -> void:
	state = "idle"
	running = false
	Engine.time_scale = 1.0
	player.input_enabled = false
	run_won.emit(_run_stats(true))


## Ground shock from a heavy weapon or a dive: hurts and launches everything
## standing near `x`.
func slam(x: float, radius: float, dmg: float) -> void:
	shake(14.0)
	Sfx.play("slam", -1.0)
	fx_add.ring(x, -4.0, 30.0, radius * 1.5, G.hero["color"], 0.45, 8.0)
	fx.dust(x, 0.0, 10, Color(0.6, 0.5, 0.4, 0.8))
	fx.debris(x, 0.0, 10, Color("6b5440"), 700.0)
	for e in enemies:
		if e.dead or not e.targetable:
			continue
		if absf(e.global_position.x - x) < radius and e.global_position.y > -150.0:
			var dir := 1.0 if e.global_position.x >= x else -1.0
			hit_enemy(e, dmg, Vector2(dir * 320.0, -640.0), 0.7, true, "slam")


## A perfectly timed block: staggers the attacker and turns projectiles back.
func parry(src: Node2D) -> void:
	var p := player
	slowmo(0.3, 0.4)
	flash(G.C_CYAN, 0.2)
	Sfx.play("deflect", 0.0)
	text.add(p.global_position.x, p.global_position.y - 170.0, "PARRY!", G.C_CYAN, 36.0, 1.0)
	p.chakra = minf(p.max_chakra, p.chakra + 12.0)
	p.storm = minf(100.0, p.storm + 8.0)
	score += roundi(40.0 * mult())
	haptic(20)
	if src == null or not is_instance_valid(src):
		return
	if src is Enemy:
		src.stun = maxf(src.stun, 0.35 if src.is_boss else 1.0)
		if not src.is_boss:
			src.state = "chase"
			src.atk_cd = 1.0
	elif src is Projectile:
		src.vel = Vector2(-src.vel.x * 1.3, -src.vel.y * 0.5 - 60.0)
		src.own = "p"
		src.dmg = 16.0 * float(p.stats["deflect"])
		src.homing = 0.0
		src.life = 2.0
		mission_add("deflect")


func on_player_block(_dmg: float) -> void:
	var p := player
	Sfx.play("block", -3.0)
	fx_add.sparks(p.global_position.x + p.face * 28.0, p.global_position.y - 66.0, 8, Color("ffffff"), G.hero["color"], 480.0)
	shake(4.0)
	haptic(12)


## A boss that was brought to the brink and is waiting for a finishing blow.
func finish_target() -> Node2D:
	for e in enemies:
		if e.is_boss and not e.dead and e.state == "finishable":
			return e
	return null


func finisher(b: Node2D) -> void:
	var p := player
	p.inv = 3.0
	cut_in.emit("finisher", G.hero["ult"])
	dim(0.6)
	slowmo(0.2, 1.2)
	hitstop(0.25)
	var side := 1.0 if p.global_position.x < b.global_position.x else -1.0
	p.global_position = Vector2(clampf(b.global_position.x + side * 200.0, 40.0, G.ARENA_W - 40.0), b.global_position.y)
	p.face = -int(side)
	p.velocity = Vector2.ZERO
	var c: Vector2 = b.center()
	fx_add.slash(c.x, c.y, 260.0, -0.5, 0.5, Color.WHITE, 0.35, 60.0)
	fx_add.sparks(c.x, c.y, 30, Color("ffffff"), G.hero["color"], 1100.0)
	flash(Color.WHITE, 0.6)
	shake(24.0)
	Sfx.play("finish", 0.0)
	text.add(c.x, c.y - 120.0, "FINISHING BLOW!", G.C_GOLD, 44.0, 1.6)
	haptic(40)
	await get_tree().create_timer(0.5, true, false, true).timeout
	dim(0.0)
	scrolls_earned += 2
	if is_instance_valid(b) and not b.dead:
		hit_enemy(b, 99999.0, Vector2(side * 520.0, -520.0), 1.0, true, "finisher")


func _tick_fade(real: float) -> void:
	if _fade_phase == 0 or post == null:
		return
	_fade_t -= real
	if _fade_phase == 1:
		post.fade = clampf(1.0 - _fade_t / 0.55, 0.0, 1.0)
		if _fade_t <= 0.0:
			set_biome(_pending_biome)
			banner(biome["name"], "A new front opens", "biome")
			Sfx.play("wave_start", -2.0, 0.8)
			_fade_phase = 2
			_fade_t = 0.7
	elif _fade_phase == 2:
		post.fade = clampf(_fade_t / 0.7, 0.0, 1.0)
		if _fade_t <= 0.0:
			post.fade = 0.0
			_fade_phase = 0
			if running and state == "transition":
				_begin_next_wave()


func _tick_attract() -> void:
	var cx := G.ARENA_W * 0.5 + sin(_time * 0.15) * 520.0
	cam.snap_to(cx)
	player.global_position = Vector2(cx + 150.0, 0.0)
	player.face = -1
	player.velocity = Vector2.ZERO
	player.on_ground = true
	player.input_enabled = false


func _tick_hazards(dt: float) -> void:
	var i := hazards.size() - 1
	while i >= 0:
		var h: Dictionary = hazards[i]
		h["t"] = float(h["t"]) + dt
		if float(h["t"]) >= float(h["delay"]):
			_trigger_hazard(h)
			hazards.remove_at(i)
		i -= 1


func _trigger_hazard(h: Dictionary) -> void:
	var kind: String = h["kind"]
	if kind == "mark":
		return
	var x: float = h["x"]
	var y: float = h["y"]
	var r: float = h["r"]
	var col: Color = h["col"]
	if kind == "bolt":
		fx_add.bolt(Vector2(x + randf_range(-60.0, 60.0), y - 760.0), Vector2(x, y), col, 9.0, 0.22)
		fx_add.bolt(Vector2(x + randf_range(-40.0, 40.0), y - 760.0), Vector2(x, y), Color.WHITE, 4.0, 0.16)
		Sfx.play("thunder", -3.0)
		shake(6.0)
		flash(Color(1.0, 0.95, 0.7), 0.16)
		fx_add.ring(x, y - 4.0, 20.0, r * 1.6, col, 0.35, 7.0)
	else:
		Sfx.play("fire", -3.0, 1.2)
		fx_add.ring(x, y - 4.0, 20.0, r * 1.5, col, 0.35, 7.0)
		for k in 16:
			fx_add.flame(x + randf_range(-r * 0.6, r * 0.6), y - randf_range(0.0, 30.0), randf_range(-40.0, 40.0), randf_range(-900.0, -300.0), randf_range(0.3, 0.55), randf_range(10.0, 18.0), col if randf() < 0.5 else Color("ffd23a"))
	var p := player
	if not p.dead and absf(p.global_position.x - x) < r and p.global_position.y > y - 170.0:
		hurt_player(float(h["dmg"]), (1.0 if p.global_position.x > x else -1.0) * 420.0, null)


func _tick_logs(dt: float) -> void:
	var i := logs.size() - 1
	while i >= 0:
		var l: Dictionary = logs[i]
		l["t"] = float(l["t"]) - dt
		l["vy"] = float(l["vy"]) + G.GRAVITY * 0.5 * dt
		l["y"] = minf(0.0, float(l["y"]) + float(l["vy"]) * dt)
		l["rot"] = float(l["rot"]) + dt * 2.0 * float(l["face"])
		if float(l["t"]) <= 0.0:
			fx.puff(float(l["x"]), float(l["y"]), 6)
			logs.remove_at(i)
		i -= 1


func _tick_ambient(dt: float) -> void:
	var w: String = biome["weather"]
	var left := view_left()
	var width := view_width()
	match w:
		"leaves":
			if randf() < dt * 7.0:
				var cols: Array = biome["leaf_cols"]
				fx.leaf(left + randf_range(-50.0, width + 150.0), -650.0, randf_range(-120.0, -40.0), randf_range(60.0, 130.0),
					cols[randi() % cols.size()], randf_range(5.0, 8.0), randf_range(6.0, 9.0))
		"fireflies":
			if randf() < dt * 10.0:
				var cols2: Array = biome["leaf_cols"]
				fx.add({"t": "glow", "x": left + randf_range(0.0, width), "y": randf_range(-420.0, -20.0), "vx": randf_range(-30.0, 30.0),
					"vy": randf_range(-24.0, 10.0), "life": randf_range(2.0, 4.0), "size": randf_range(5.0, 9.0), "col": cols2[randi() % cols2.size()], "add": true})
		"rain":
			if randf() < dt * 95.0:
				fx.add({"t": "streak", "x": left + randf_range(-100.0, width + 260.0), "y": -660.0, "vx": -280.0, "vy": 1500.0,
					"life": 0.6, "size": 1.7, "col": Color(0.76, 0.8, 1.0, 0.38), "add": false})
			_lightning_t -= dt
			if _lightning_t <= 0.0:
				_lightning_t = randf_range(5.0, 11.0)
				backdrop.flash(1.0)
				Sfx.play("thunder", -9.0, 1.0, 0.15)


func _process(_dt: float) -> void:
	var ct := get_viewport().get_canvas_transform()
	var origin := ct * Vector2.ZERO
	var vs := get_viewport_rect().size
	backdrop.cam_x = -origin.x
	backdrop.view_w = vs.x
	backdrop.view_h = vs.y
	backdrop.ground_screen_y = origin.y
	backdrop.position.y = origin.y
	foreground.cam_x = -origin.x
	foreground.view_w = vs.x
	_overlay.queue_redraw()


func _draw_overlay() -> void:
	var t := _time
	for e in enemies:
		if e.dead or e.state == "drop" or not e.targetable or e.primed:
			continue
		var ex: float = e.global_position.x
		var top: float = e.global_position.y - e.body_h * float(e.def["sc"]) - 16.0
		if e.state == "windup" or e.state == "cast" or e.state == "appear":
			var r := 9.0 + sin(t * 30.0) * 2.5
			var col := G.C_RED if e.is_boss else G.C_GOLD
			_overlay.draw_colored_polygon(PackedVector2Array([Vector2(ex, top - 22.0 - r), Vector2(ex + r * 0.45, top - 22.0), Vector2(ex, top - 22.0 + r), Vector2(ex - r * 0.45, top - 22.0)]), col)
		if not e.is_boss and e.hp < e.max_hp:
			_overlay.draw_rect(Rect2(ex - 23.0, top, 46.0, 7.0), Color(0.0, 0.0, 0.0, 0.62))
			_overlay.draw_rect(Rect2(ex - 22.0, top + 1.0, 44.0 * clampf(e.hp / e.max_hp, 0.0, 1.0), 5.0), G.C_RED)
	for h in hazards:
		var u := clampf(float(h["t"]) / float(h["delay"]), 0.0, 1.0)
		var hcol: Color = h["col"]
		var hx: float = h["x"]
		var hy: float = h["y"]
		var hr: float = h["r"]
		_overlay.draw_set_transform(Vector2(hx, hy), 0.0, Vector2(1.0, 0.3))
		_overlay.draw_circle(Vector2.ZERO, hr * u, Color(hcol, 0.2))
		_overlay.draw_arc(Vector2.ZERO, hr, 0.0, TAU, 40, Color(hcol, 0.5 + 0.5 * u), 5.0, true)
		_overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if h["kind"] != "mark":
			_overlay.draw_rect(Rect2(hx - hr * 0.5, hy - 720.0, hr, 720.0), Color(hcol, 0.05 + 0.15 * u))
	for l in logs:
		var lx: float = l["x"]
		var ly: float = l["y"]
		_overlay.draw_set_transform(Vector2(lx, ly - 30.0), sin(float(l["rot"])) * 0.3, Vector2.ONE)
		_overlay.draw_rect(Rect2(-11.0, -30.0, 22.0, 60.0), Color("7a4a26"))
		_overlay.draw_rect(Rect2(-11.0, -30.0, 22.0, 60.0), Color("140c1c"), false, 2.0)
		_overlay.draw_circle(Vector2(0.0, -30.0), 11.0, Color("c9965a"))
		_overlay.draw_arc(Vector2(0.0, -30.0), 6.0, 0.0, TAU, 16, Color("5a3218"), 1.5, true)
		_overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
