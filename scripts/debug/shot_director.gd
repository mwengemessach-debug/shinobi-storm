extends Node
## Developer automation. Never active in normal play.
##
##   --shots=<dir>     drive the game through its screens and mechanics and
##                     save screenshots
##   --soak=<seconds>  let a simple bot play an endless run, then print a summary
##   --god             keep the bot alive during a soak run

var main: Node = null
var dir := ""
var soak := 0.0
var god := false
var bot_on := false
var bot_ult := true
var bot_mantle := true

var _hold_boon := false
var _acts: Array = ["move_left", "move_right", "jump", "down", "strike", "heavy", "kunai", "orb", "clones", "focus", "mantle", "swap", "ultimate", "dash"]
var _tap := {}
var _soak_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.substr(8)
			DirAccess.make_dir_recursive_absolute(dir)
		elif a.begins_with("--soak="):
			soak = float(a.substr(7))
		elif a == "--god":
			god = true
	if dir != "":
		_run_shots()
	elif soak > 0.0:
		bot_on = true
		main.start_game.call_deferred("shigure", {"mode": "endless"})


func _physics_process(dt: float) -> void:
	for a in _tap.keys():
		_tap[a] -= 1
		if _tap[a] <= 0:
			Input.action_release(a)
			_tap.erase(a)
	if god and main.world.running:
		main.world.player.hp = main.world.player.max_hp
	if main.state == main.State.BOON and (bot_on or (dir != "" and not _hold_boon)):
		_release_all()
		var opts: Array = main._boons._options
		if opts.size() > 0:
			main._on_boon_chosen(opts[0]["id"])
		return
	if not bot_on:
		return
	if soak > 0.0:
		_soak_t += dt
	_bot()
	if soak > 0.0 and _soak_t >= soak:
		var w: Node2D = main.world
		print("SOAK DONE wave=%d score=%d kills=%d biome=%d state=%s" % [w.wave, w.score, w.kills, w.biome_index, w.state])
		get_tree().quit()


# ---------------------------------------------------------------------------
# bot
# ---------------------------------------------------------------------------
func _release_all() -> void:
	for a in _acts:
		Input.action_release(a)
	_tap.clear()


func _hold(action: String) -> void:
	if not _tap.has(action):
		Input.action_press(action)


func _tap_action(action: String) -> void:
	if not _tap.has(action):
		Input.action_press(action)
		_tap[action] = 2


func _bot() -> void:
	var w: Node2D = main.world
	if not w.running or main.state != main.State.PLAYING:
		_release_all()
		return
	var p: Node2D = w.player
	for a in _acts:
		if not _tap.has(a):
			Input.action_release(a)
	var tgt: Node2D = null
	var bd := 1.0e9
	for e in w.enemies:
		if e.dead or not e.targetable or e.state == "drop":
			continue
		var d := absf(e.global_position.x - p.global_position.x)
		if d < bd:
			bd = d
			tgt = e
	if tgt == null:
		if absf(p.global_position.x - G.ARENA_W * 0.5) > 200.0:
			_hold("move_left" if p.global_position.x > G.ARENA_W * 0.5 else "move_right")
		elif p.chakra < p.max_chakra * 0.6:
			_hold("focus")
		return
	var dx: float = tgt.global_position.x - p.global_position.x
	if absf(dx) > 80.0:
		_hold("move_left" if dx < 0.0 else "move_right")
	else:
		_tap_action("strike")
		if randf() < 0.04:
			_tap_action("heavy")
	if absf(tgt.global_position.y - p.global_position.y) > 60.0 and absf(dx) < 260.0 and randf() < 0.06:
		_tap_action("jump")
	if absf(dx) > 200.0 and absf(dx) < 620.0 and randf() < 0.04:
		_tap_action("kunai")
	if absf(dx) < 280.0 and p.chakra >= p.orb_cost() and randf() < 0.04:
		_tap_action("orb")
	if p.chakra >= 45.0 and w.enemies.size() >= 2 and randf() < 0.012:
		_tap_action("clones")
	if p.chakra >= p.max_chakra - 0.5 and w.enemies.size() >= 2 and bot_ult and randf() < 0.04:
		_tap_action("ultimate")
	if p.storm >= 100.0 and bot_mantle:
		_tap_action("mantle")
	if randf() < 0.012:
		_tap_action("dash")
	if p.hp < p.max_hp * 0.4 and p.chakra >= 15.0 and randf() < 0.03:
		_tap_action("swap")


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame


func _snap(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(shot_name + ".png"))
	print("SHOT ", shot_name, "  draw_calls=%d prims=%d objects=%d" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])


func _clear_enemies() -> void:
	var w: Node2D = main.world
	for e in w.enemies:
		e.queue_free()
	w.enemies.clear()
	w.wave_queue.clear()
	w.boss = null
	w.hazards.clear()
	for pr in w.projectiles:
		if is_instance_valid(pr):
			pr.queue_free()
	w.projectiles.clear()


func _spawn_near(kind: String, dx: float) -> void:
	var w: Node2D = main.world
	var e: Node2D = w.spawn_enemy(kind, clampf(w.player.global_position.x + dx, 80.0, G.ARENA_W - 80.0))
	e.global_position.y = -260.0


## Jumps an endless run to wave `n`.
func _jump_to_wave(n: int) -> void:
	var w: Node2D = main.world
	_clear_enemies()
	w.wave = n - 1
	w.set_biome(G.biome_for_wave(n))
	w.state = "cleared"
	w._begin_next_wave()


func _settle(p: Node2D) -> void:
	for i in 300:
		if p.ult_t <= 0.0 and p.orb_t <= 0.0 and p.dive_t <= 0.0:
			break
		await get_tree().physics_frame


## Waits until the fighter is back on the ground with nothing in progress.
func _rest(p: Node2D) -> void:
	await _settle(p)
	for i in 240:
		if p.on_ground and p.hurt_t <= 0.0 and p.dash_t <= 0.0 and p.ult_t <= 0.0 and p.orb_t <= 0.0:
			return
		await get_tree().physics_frame


func _check(label: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", label])


# ---------------------------------------------------------------------------
# screenshots
# ---------------------------------------------------------------------------
func _run_shots() -> void:
	var w: Node2D = main.world
	var p: Node2D = w.player
	# A save with something to look at in every menu.
	Save.story = 5
	Save.towers = {"ember": 3, "frost": 10, "storm": 0}
	Save.inventory = [{"base": "edge", "rarity": 2}, {"base": "plate", "rarity": 1}, {"base": "calm", "rarity": 3}, {"base": "grip", "rarity": 0}]
	Save.equip("weapon", 0)
	Save.equip("armor", 1)
	Save.equip("charm", 2)
	Save.scrolls = 14
	G.set_hero("shigure")
	await _wait(1.2)
	await _snap("01_title")
	main._open_overlay(main._howto)
	await _wait(0.4)
	await _snap("02_how_to_play")
	main._close_overlay()
	main._open_overlay(main._settings)
	await _wait(0.4)
	await _snap("03_settings")
	main._close_overlay()
	main._open_overlay(main._mastery)
	await _wait(0.4)
	await _snap("04_training")
	main._close_overlay()
	main._open_overlay(main._feats_panel)
	await _wait(0.4)
	await _snap("05_feats")
	main._close_overlay()
	main._open_story()
	await _wait(0.5)
	await _snap("06_story_map")
	main._open_towers()
	await _wait(0.5)
	await _snap("07_towers")
	main._open_roster()
	await _wait(0.5)
	await _snap("08_roster")
	main._roster._view_fighter("tetsu")
	await _wait(0.3)
	await _snap("08b_roster_tetsu")
	main._open_loadout()
	await _wait(0.5)
	await _snap("09_loadout")
	main.show_title()

	# --- story: dialogue, then the run ---
	main._start_chapter(0)
	await _wait(0.9)
	await _snap("10_dialogue")
	main._dialogue._finish()
	await _wait(1.6)
	_check("story run started after the dialogue", main.state == main.State.PLAYING and w.running)
	await _snap("11_wave_banner")

	# --- core mechanics in an endless run ---
	main.start_game("shigure", {"mode": "endless"})
	god = true
	await _wait(1.6)
	bot_on = true
	await _wait(2.4)
	await _snap("12_combat")
	bot_on = false
	_release_all()
	await _rest(p)
	_clear_enemies()
	_spawn_near("rogue", 110.0)
	_spawn_near("crusher", 190.0)
	await _wait(0.9)
	p.face = 1
	_tap_action("heavy")
	var swung := false
	for k in 36:
		if p.heavy_t > 0.0 or p.pend_ht >= 0.0:
			swung = true
			break
		await get_tree().physics_frame
	_check("heavy attack swings", swung)
	await _snap("13_heavy")
	await _wait(1.0)
	_clear_enemies()
	_spawn_near("rogue", 90.0)
	await _wait(0.9)
	await _rest(p)
	p.face = 1
	Input.action_press("block")
	await _wait(0.3)
	_check("block raises the guard", p.blocking)
	var hp_before: float = p.hp
	w.hurt_player(10.0, -300.0, w.enemies[0] if w.enemies.size() > 0 else null)
	await _wait(0.2)
	_check("block absorbs the hit", p.guard_hp < float(p.stats["guard"]) - 1.0 and p.hurt_t <= 0.0)
	await _snap("14_block")
	Input.action_release("block")
	await _wait(0.8)
	hp_before = p.hp
	Input.action_press("block")
	await _wait(0.05)
	w.hurt_player(10.0, -300.0, w.enemies[0] if w.enemies.size() > 0 else null)
	await _wait(0.2)
	_check("parry negates the hit", p.hp >= hp_before - 0.01)
	await _snap("15_parry")
	Input.action_release("block")
	await _wait(0.8)
	await _rest(p)
	_tap_action("jump")
	await _wait(0.3)
	_tap_action("heavy")
	await _wait(0.45)
	await _snap("16_dive")
	await _wait(0.9)

	# --- every fighter's signature skill ---
	for id in ["shigure", "homura", "raiden", "yuki", "tetsu", "akari"]:
		main.start_game(id, {"mode": "endless"})
		god = true
		await _wait(1.6)
		_clear_enemies()
		_spawn_near("rogue", 240.0)
		_spawn_near("rogue", 400.0)
		_spawn_near("crusher", 560.0)
		await _wait(0.9)
		p.face = 1
		p.chakra = p.max_chakra
		_tap_action("orb")
		await _wait(0.3)
		_check("skill of " + id, p.orb_t > 0.0)
		await _snap("17_skill_" + id)
		await _wait(1.6)

	# --- boss: versus card, fight, finishing blow ---
	main.start_game("raiden", {"mode": "endless"})
	god = true
	await _wait(1.2)
	_jump_to_wave(5)
	await _wait(2.1)
	await _snap("18_versus")
	_check("versus card shown", main._vs_active)
	await _wait(3.0)
	_check("fight resumed after the versus card", not main._vs_active and not get_tree().paused)
	await _wait(1.2)
	await _snap("19_boss_fight")
	if w.boss != null:
		w.boss.hp = w.boss.max_hp * 0.11
		await _wait(0.3)
		_check("boss staggers for a finisher", w.finish_target() != null)
		await _snap("20_finish_prompt")
		_tap_action("ultimate")
		await _wait(0.25)
		await _snap("21_finisher")
		await _wait(2.6)
		_check("finisher defeats the boss", w.boss == null)

	# --- ultimate and awakening cut-ins ---
	main.start_game("akari", {"mode": "endless"})
	god = true
	await _wait(1.6)
	_clear_enemies()
	_spawn_near("rogue", -420.0)
	_spawn_near("bulwark", -250.0)
	_spawn_near("slinger", -120.0)
	_spawn_near("rogue", 150.0)
	_spawn_near("wraith", 300.0)
	_spawn_near("crusher", 470.0)
	await _wait(0.9)
	p.chakra = p.max_chakra
	_tap_action("ultimate")
	await _wait(0.25)
	_check("ultimate cut-in", p.ult_t > 0.0)
	await _snap("22_ultimate")
	await _wait(2.2)
	p.storm = 100.0
	_tap_action("mantle")
	await _wait(0.2)
	await _snap("23_awakening")
	await _wait(1.0)

	# --- winning a story chapter ---
	main._start_chapter(0)
	await _wait(0.6)
	main._dialogue._finish()
	await _wait(1.4)
	god = true
	for i in 4:
		var guard := 0
		while w.wave_index <= i and guard < 900:
			await get_tree().physics_frame
			guard += 1
		if i < 3:
			_clear_enemies()
			await _wait(0.3)
		else:
			await _wait(4.2)
			if w.boss != null:
				w.hit_enemy(w.boss, 99999.0, Vector2(400.0, -300.0), 1.0, true, "finisher")
			await _wait(0.5)
			_clear_enemies()
	await _wait(3.2)
	_check("chapter won", main.state == main.State.DIALOGUE and main._dialogue.visible)
	await _snap("24_outro")
	main._dialogue._finish()
	await _wait(0.6)
	_check("results after the outro", main.state == main.State.RESULTS and main._results.visible)
	await _snap("25_results_victory")

	# --- a tower run that ends in defeat ---
	main._start_tower(1)
	await _wait(1.8)
	await _snap("26_tower")
	_clear_enemies()
	await _wait(3.2)
	_check("tower floor cleared", w.wave_index >= 2)
	god = false
	p.revive_ready = false
	p.hp = 1.0
	p.inv = 0.0
	w.hurt_player(60.0, 300.0, null)
	await _wait(0.6)
	await _snap("27_defeat")
	await _wait(3.0)
	_check("defeat results", main.state == main.State.RESULTS)
	await _snap("28_results_defeat")

	# leave the save as it was found
	Save.story = 0
	Save.towers = {}
	Save.inventory = []
	for slot in G.GEAR_SLOTS:
		Save.equipped[slot] = -1
	Save.scrolls = 0
	Save.hero = "shigure"
	Save.save_data()
	print("SHOTS DONE")
	get_tree().quit()
