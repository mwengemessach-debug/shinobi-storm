extends Node
## Developer automation for the on-screen controls. Never active in normal play.
##
##   --touchshots=<dir>   run together with `--touch`: taps through the menus
##                        and every on-screen button, checks that the game
##                        reacted and saves screenshots

var main: Node = null
var dir := ""

var _fails := 0
var _quiet := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--touchshots="):
			dir = a.substr(13)
			DirAccess.make_dir_recursive_absolute(dir)
	if dir != "":
		_run()


func _physics_process(_dt: float) -> void:
	# Keep the run quiet: no enemies, no damage, so every check is deterministic.
	var w: Node2D = main.world
	if not w.running or main.state != main.State.PLAYING:
		return
	w.player.hp = w.player.max_hp
	if not _quiet:
		return
	if w.enemies.size() > 0:
		for e in w.enemies:
			if is_instance_valid(e):
				e.queue_free()
		w.enemies.clear()
	# Hold the wave open: a non-empty queue never counts as cleared.
	if w.wave_queue.is_empty():
		w.wave_queue.append("rogue")
	w._spawn_t = 99.0
	w.hazards.clear()


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame


func _snap(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(shot_name + ".png"))
	print("SHOT ", shot_name)


func _touch(i: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = i
	ev.position = pos
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _drag(i: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = i
	ev.position = pos
	Input.parse_input_event(ev)


func _check(label: String, ok: bool) -> void:
	if not ok:
		_fails += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", label])


## Passes as soon as the condition holds, so the checks do not depend on
## how many physics ticks share one rendered frame.
func _until(label: String, cond: Callable, timeout := 0.7) -> bool:
	var frames := int(timeout * 60.0)
	for i in frames:
		if cond.call():
			_check(label, true)
			return true
		await get_tree().physics_frame
	_check(label, false)
	return false


func _tap(pos: Vector2, hold := 0.12) -> void:
	_touch(0, pos, true)
	await _wait(hold)
	_touch(0, pos, false)
	await _wait(0.1)


func _find_button(root: Node, text: String) -> Button:
	if root is Button and root.text == text:
		return root
	for c in root.get_children():
		var found := _find_button(c, text)
		if found != null:
			return found
	return null


func _btn(action: String) -> Vector2:
	for i in main.touch.BUTTONS.size():
		if main.touch.BUTTONS[i]["action"] == action:
			return main.touch._button_pos(i)
	return Vector2.ZERO


func _press(action: String, i := 1) -> void:
	_touch(i, _btn(action), true)


func _lift(action: String, i := 1) -> void:
	_touch(i, _btn(action), false)


func _settle(p: Node2D) -> void:
	for i in 300:
		if p.ult_t <= 0.0 and p.orb_t <= 0.0 and p.dive_t <= 0.0:
			break
		await get_tree().physics_frame


func _run() -> void:
	var w: Node2D = main.world
	var p: Node2D = w.player
	await _wait(1.2)
	_check("touch mode on", G.touch_mode)
	await _snap("t01_title")

	await _tap(_find_button(main._title, "ROSTER").get_global_rect().get_center())
	await _wait(0.4)
	_check("roster opened by touch", main._roster.visible)
	await _snap("t02_roster")
	await _tap(_find_button(main._roster, "BACK").get_global_rect().get_center())
	await _wait(0.3)
	_check("roster closed by touch", main._title.visible)

	await _tap(_find_button(main._title, "STORY").get_global_rect().get_center())
	await _wait(0.4)
	_check("story map opened by touch", main._story.visible)
	await _snap("t03_story_map")
	var card: Button = main._story._cards[0].get_parent()
	await _tap(card.get_global_rect().get_center())
	await _wait(0.7)
	_check("dialogue opened by touch", main._dialogue.visible and main.state == main.State.DIALOGUE)
	await _snap("t04_dialogue")
	for i in 5:
		await _tap(Vector2(640.0, 300.0), 0.06)
		await _wait(0.15)
	_check("dialogue finished by touch", main.state == main.State.PLAYING and w.running)
	await _wait(1.5)
	_check("controls visible", main.touch.visible)
	await _snap("t05_controls")

	# --- movement stick ---
	var x0 := p.global_position.x
	_touch(0, Vector2(150.0, 570.0), true)
	await _wait(0.05)
	_drag(0, Vector2(235.0, 570.0))
	await _wait(0.8)
	_check("stick right moves the fighter", p.global_position.x > x0 + 150.0)
	_check("move_right held", Input.is_action_pressed("move_right"))
	var x1 := p.global_position.x
	_drag(0, Vector2(60.0, 575.0))
	await _wait(0.6)
	_check("stick left moves the fighter", p.global_position.x < x1 - 100.0)
	_drag(0, Vector2(150.0, 660.0))
	await _wait(0.2)
	_check("stick down presses down", Input.is_action_pressed("down"))
	_drag(0, Vector2(150.0, 570.0))
	await _wait(0.2)
	_check("stick centred stops", not Input.is_action_pressed("move_left") and not Input.is_action_pressed("move_right"))
	_touch(0, Vector2(150.0, 570.0), false)
	await _wait(0.3)

	# --- core buttons ---
	_press("strike")
	await _until("strike swings", func(): return p.atk_t > 0.0 or p.combo > 0)
	_check("strike held", Input.is_action_pressed("strike"))
	_lift("strike")
	await _wait(0.5)

	_press("heavy")
	await _until("heavy swings", func(): return p.heavy_t > 0.0 or p.pend_ht >= 0.0)
	await _snap("t06_heavy")
	_lift("heavy")
	await _wait(0.9)

	_press("jump")
	await _until("jump leaves the ground", func(): return not p.on_ground and p.velocity.y < 0.0)
	_lift("jump")
	await _wait(1.0)

	_press("dash")
	await _until("dash", func(): return p.dash_t > 0.0)
	_lift("dash")
	await _wait(0.5)

	_press("kunai")
	await _until("kunai", func(): return p.kunai_cd > 0.0)
	_lift("kunai")
	await _wait(0.4)

	_press("block")
	await _until("block raises the guard", func(): return p.blocking)
	await _snap("t07_block")
	_lift("block")
	await _wait(0.2)
	_check("block released", not p.blocking)

	# --- thumb roll: slide from strike onto jump ---
	_press("strike")
	await _wait(0.08)
	_drag(1, _btn("jump"))
	await _until("slide onto jump", func(): return Input.is_action_pressed("jump") and not Input.is_action_pressed("strike"))
	_lift("jump")
	await _wait(1.0)

	# --- skills ---
	p.chakra = p.max_chakra
	_press("orb")
	await _until("signature skill", func(): return p.orb_t > 0.0)
	await _snap("t08_skill")
	_lift("orb")
	await _settle(p)
	await _wait(0.3)

	p.chakra = p.max_chakra
	_press("clones")
	await _until("echo clones", func(): return w.clones.size() > 0)
	_lift("clones")
	await _wait(0.3)

	p.chakra = p.max_chakra
	_press("swap")
	await _until("decoy swap", func(): return p.swap_cd_t > 0.0)
	_lift("swap")
	await _wait(0.3)

	_press("focus")
	await _until("focus held", func(): return p.focusing)
	_lift("focus")
	await _wait(0.15)
	_check("focus released", not p.focusing)

	# --- charged buttons appear only when ready ---
	p.storm = 100.0
	await _wait(0.1)
	await _snap("t09_mantle_ready")
	_press("mantle")
	await _until("storm mantle", func(): return p.mantle)
	_lift("mantle")
	await _wait(0.3)

	p.mantle = false
	_quiet = false
	p.inv = 10.0
	w.spawn_enemy("rogue", p.global_position.x + 320.0)
	w.spawn_enemy("rogue", p.global_position.x - 320.0)
	await _wait(0.9)
	p.chakra = p.max_chakra
	await _wait(0.1)
	_press("ultimate")
	await _until("ultimate", func(): return p.ult_t > 0.0)
	await _snap("t10_ultimate")
	_lift("ultimate")
	await _settle(p)
	_quiet = true
	p.inv = 0.0

	# --- pause ---
	var pp: Vector2 = main.touch._pause_pos()
	await _tap(pp)
	await _wait(0.3)
	_check("pause button", main.state == main.State.PAUSED)
	_check("controls hidden while paused", not main.touch.visible)
	await _snap("t11_pause")
	await _tap(_find_button(main._pause, "RESUME").get_global_rect().get_center())
	await _wait(0.3)
	_check("resume by touch", main.state == main.State.PLAYING and main.touch.visible)

	print("TOUCH TEST DONE fails=%d" % _fails)
	get_tree().quit()
