extends Node
## Application root: owns the world, the HUD, the menus and the cinematic
## layer, and runs the flow between the title, Story, Towers, the fight
## itself, boon selection and the results.

const World = preload("res://scripts/core/world.gd")
const PostFx = preload("res://scripts/core/post_fx.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const TitleScreen = preload("res://scripts/ui/title_screen.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const Results = preload("res://scripts/ui/results.gd")
const BoonSelect = preload("res://scripts/ui/boon_select.gd")
const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")
const HowToPlay = preload("res://scripts/ui/how_to_play.gd")
const TouchControls = preload("res://scripts/ui/touch_controls.gd")
const Roster = preload("res://scripts/ui/roster.gd")
const StoryMap = preload("res://scripts/ui/story_map.gd")
const TowerSelect = preload("res://scripts/ui/tower_select.gd")
const Loadout = preload("res://scripts/ui/loadout.gd")
const Dialogue = preload("res://scripts/ui/dialogue.gd")
const Cine = preload("res://scripts/ui/cine.gd")
const MasteryPanel = preload("res://scripts/ui/mastery_panel.gd")
const FeatsPanel = preload("res://scripts/ui/feats_panel.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const ShotDirector = preload("res://scripts/debug/shot_director.gd")
const TouchDirector = preload("res://scripts/debug/touch_director.gd")
const PerfProbe = preload("res://scripts/debug/perf_probe.gd")

enum State { TITLE, DIALOGUE, PLAYING, PAUSED, BOON, RESULTS }

var state := State.TITLE
var world: World
var post: PostFx
var hud: Hud
var touch: TouchControls
var cine: Cine

var _menus: CanvasLayer
var _title: TitleScreen
var _pause: PauseMenu
var _results: Results
var _boons: BoonSelect
var _settings: SettingsPanel
var _howto: HowToPlay
var _roster: Roster
var _story: StoryMap
var _towers: TowerSelect
var _loadout: Loadout
var _dialogue: Dialogue
var _mastery: MasteryPanel
var _feats_panel: FeatsPanel
var _overlay_return: Control = null
var _toast: Label
var _toast_t := 0.0
var _toast_queue: Array = []
var _toast_busy := false
## Configuration of the run in progress (mode, waves, modifier...).
var _run := {}
var _dialogue_next := "run"
var _pending_result := {}
var _result_was_story := false
var _vs_active := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = World.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	post = PostFx.new()
	add_child(post)
	world.post = post
	hud = Hud.new()
	add_child(hud)
	hud.world = world
	hud.touch_mode = G.touch_mode
	touch = TouchControls.new()
	touch.main = self
	touch.world = world
	add_child(touch)

	_menus = CanvasLayer.new()
	_menus.layer = 20
	add_child(_menus)
	_title = TitleScreen.new()
	_menus.add_child(_title)
	_pause = PauseMenu.new()
	_menus.add_child(_pause)
	_results = Results.new()
	_menus.add_child(_results)
	_boons = BoonSelect.new()
	_menus.add_child(_boons)
	_settings = SettingsPanel.new()
	_menus.add_child(_settings)
	_howto = HowToPlay.new()
	_menus.add_child(_howto)
	_mastery = MasteryPanel.new()
	_menus.add_child(_mastery)
	_feats_panel = FeatsPanel.new()
	_menus.add_child(_feats_panel)
	_roster = Roster.new()
	_menus.add_child(_roster)
	_story = StoryMap.new()
	_menus.add_child(_story)
	_towers = TowerSelect.new()
	_menus.add_child(_towers)
	_loadout = Loadout.new()
	_menus.add_child(_loadout)
	_dialogue = Dialogue.new()
	_menus.add_child(_dialogue)
	_hide_all()

	cine = Cine.new()
	add_child(cine)

	world.banner_requested.connect(hud.show_banner)
	world.boon_offered.connect(_on_boon_offered)
	world.run_ended.connect(_on_run_ended)
	world.run_won.connect(_on_run_won)
	world.cut_in.connect(_on_cut_in)
	world.boss_intro.connect(_on_boss_intro)
	world.mission_completed.connect(_on_mission)
	world.feat_earned.connect(_on_feat)
	world.wave_cleared.connect(_on_wave_cleared)

	_title.story_pressed.connect(_open_story)
	_title.towers_pressed.connect(_open_towers)
	_title.trial_pressed.connect(_start_trial)
	_title.roster_pressed.connect(_open_roster)
	_title.training_pressed.connect(func(): _open_overlay(_mastery))
	_title.feats_pressed.connect(func(): _open_overlay(_feats_panel))
	_title.settings_pressed.connect(func(): _open_overlay(_settings))
	_title.howto_pressed.connect(func(): _open_overlay(_howto))
	_title.quit_pressed.connect(func(): get_tree().quit())
	_story.chapter_chosen.connect(_start_chapter)
	_story.back_pressed.connect(show_title)
	_towers.tower_chosen.connect(_start_tower)
	_towers.back_pressed.connect(show_title)
	_roster.back_pressed.connect(show_title)
	_roster.loadout_pressed.connect(_open_loadout)
	_loadout.closed.connect(_close_loadout)
	_pause.resume_pressed.connect(resume)
	_pause.restart_pressed.connect(_restart_run)
	_pause.howto_pressed.connect(func(): _open_overlay(_howto))
	_pause.settings_pressed.connect(func(): _open_overlay(_settings))
	_pause.quit_pressed.connect(show_title)
	_results.retry_pressed.connect(_restart_run)
	_results.continue_pressed.connect(_results_continue)
	_results.menu_pressed.connect(show_title)
	_boons.chosen.connect(_on_boon_chosen)
	_settings.closed.connect(_close_overlay)
	_howto.closed.connect(_close_overlay)
	_mastery.closed.connect(_close_overlay)
	_feats_panel.closed.connect(_close_overlay)
	_dialogue.finished.connect(_on_dialogue_finished)
	cine.versus_done.connect(_on_versus_done)

	_toast = UI.label("", 18, UI.PAPER, null, 5)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.offset_left = -300.0
	_toast.offset_right = 300.0
	_toast.offset_top = 130.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menus.add_child(_toast)

	show_title()
	_start_debug()


func _hide_all() -> void:
	for s in [_title, _pause, _results, _boons, _settings, _howto, _mastery, _feats_panel, _roster, _story, _towers, _loadout, _dialogue]:
		s.hide()
	_overlay_return = null


# ---------------------------------------------------------------------------
# menus
# ---------------------------------------------------------------------------
func show_title() -> void:
	state = State.TITLE
	_vs_active = false
	get_tree().paused = false
	cine.clear()
	world.attract()
	hud.visible = false
	_hide_all()
	_title.open()
	Sfx.music("title", 1.2)


func _open_story() -> void:
	Sfx.play("ui_select", -4.0)
	state = State.TITLE
	_hide_all()
	_story.open()


func _open_towers() -> void:
	Sfx.play("ui_select", -4.0)
	state = State.TITLE
	_hide_all()
	_towers.open()


func _open_roster() -> void:
	Sfx.play("ui_select", -4.0)
	state = State.TITLE
	_hide_all()
	_roster.open()


func _open_loadout() -> void:
	Sfx.play("ui_select", -4.0)
	_hide_all()
	_loadout.open()


func _close_loadout() -> void:
	Sfx.play("ui_back", -4.0)
	_hide_all()
	_roster.open()


func _open_overlay(panel: Control) -> void:
	Sfx.play("ui_select", -4.0)
	_overlay_return = _pause if state == State.PAUSED else _title
	_overlay_return.hide()
	panel.open()


func _close_overlay() -> void:
	Sfx.play("ui_back", -4.0)
	for s in [_settings, _howto, _mastery, _feats_panel]:
		s.hide()
	if _overlay_return != null:
		_overlay_return.open()
		_overlay_return = null


# ---------------------------------------------------------------------------
# runs
# ---------------------------------------------------------------------------
func _start_chapter(i: int) -> void:
	_run = {"mode": "story", "chapter": i, "waves": G.chapter_def(i)["waves"]}
	world.attract()
	hud.visible = false
	state = State.DIALOGUE
	_dialogue_next = "run"
	_hide_all()
	_dialogue.play(G.chapter_def(i)["intro"])


func _start_tower(i: int) -> void:
	var t := G.tower_def(i)
	var waves: Array = []
	for f in 10:
		waves.append(int(t["base"]) + f)
	_run = {"mode": "tower", "tower": i, "waves": waves, "modifier": t["mod"]}
	_begin_run()


func _start_trial() -> void:
	_run = {"mode": "trial", "waves": [1, 2, 3, 4, 5], "modifier": G.daily_modifier()}
	seed(G.daily_seed())
	_begin_run()


func _on_dialogue_finished() -> void:
	if state != State.DIALOGUE:
		return
	if _dialogue_next == "results":
		_show_results(_pending_result)
	else:
		_begin_run()


func _begin_run() -> void:
	start_game(Save.hero, _run)


## Starts a fight. `cfg` is the run configuration handed to the world.
func start_game(fighter_id := "", cfg := {}) -> void:
	if fighter_id != "":
		Save.hero = fighter_id
		Save.save_data()
	G.set_hero(Save.hero)
	Sfx.play("ui_select", -2.0)
	state = State.PLAYING
	_vs_active = false
	get_tree().paused = false
	_hide_all()
	hud.reset_counters()
	hud.visible = true
	world.start_run(cfg)


func _restart_run() -> void:
	if _run.is_empty():
		show_title()
		return
	if String(_run.get("mode", "")) == "trial":
		seed(G.daily_seed())
	_begin_run()


func resume() -> void:
	Sfx.play("ui_select", -4.0)
	state = State.PLAYING
	get_tree().paused = false
	_hide_all()


func toggle_pause() -> void:
	if _vs_active:
		return
	if state == State.PLAYING:
		state = State.PAUSED
		get_tree().paused = true
		_pause.open(world.missions)
		Sfx.play("ui_back", -4.0)
	elif state == State.PAUSED:
		if _settings.visible or _howto.visible or _mastery.visible or _feats_panel.visible:
			_close_overlay()
		else:
			resume()


func _on_boon_offered(options: Array) -> void:
	state = State.BOON
	hud.clear_banner()
	hud.visible = false
	_boons.open(options, world.player, world.wave)


func _on_boon_chosen(id: String) -> void:
	_boons.close()
	state = State.PLAYING
	hud.visible = true
	world.choose_boon(id)


# ---------------------------------------------------------------------------
# cinematics
# ---------------------------------------------------------------------------
func _on_cut_in(kind: String, title: String) -> void:
	if state == State.PLAYING:
		cine.cut_in(kind, G.hero["id"], title, G.hero["color"])


func _on_boss_intro(boss: Node2D) -> void:
	if state != State.PLAYING or _vs_active:
		return
	_vs_active = true
	get_tree().paused = true
	cine.versus(G.hero["id"], G.boss_avatar(String(boss.kind)))


func _on_versus_done() -> void:
	_vs_active = false
	if state == State.PLAYING:
		get_tree().paused = false


# ---------------------------------------------------------------------------
# end of a run
# ---------------------------------------------------------------------------
func _on_wave_cleared(_wave: int, _bonus: int) -> void:
	if String(_run.get("mode", "")) == "tower":
		var t := G.tower_def(int(_run["tower"]))
		var floors := mini(10, world.wave_index)
		if floors > Save.tower_floor(t["id"]):
			Save.towers[t["id"]] = floors
			Save.save_data()


func _on_run_ended(stats: Dictionary) -> void:
	_finish_run(stats, false)


func _on_run_won(stats: Dictionary) -> void:
	_finish_run(stats, true)


func _finish_run(stats: Dictionary, victory: bool) -> void:
	state = State.RESULTS
	var is_best := Save.submit_run(int(stats["score"]), int(stats["wave"]), int(stats["kills"]), int(stats["scrolls"]))
	var mode := String(_run.get("mode", "story"))
	var lines: Array = []
	var gear = null
	var unlocked := ""
	var sub := ""
	_result_was_story = false
	if is_best:
		lines.append("NEW BEST SCORE!")
	match mode:
		"story":
			var ci := int(_run["chapter"])
			var ch := G.chapter_def(ci)
			sub = "Chapter %d   ·   %s" % [ci + 1, ch["name"]]
			_result_was_story = true
			if victory:
				var first_clear := Save.story <= ci
				Save.story = maxi(Save.story, ci + 1)
				gear = G.roll_gear(minf(1.0, ci * 0.2))
				Save.add_gear(gear)
				Save.scrolls += 3 + ci
				lines.append("Chapter cleared   ·   +%d scrolls" % (3 + ci))
				if first_clear and String(ch["reward"]) != "":
					unlocked = ch["reward"]
				Save.save_data()
				# the chapter's closing lines play before the summary
				_pending_result = {"title": "CHAPTER CLEAR", "sub": sub, "victory": true, "stats": stats, "lines": lines, "gear": gear, "unlocked": unlocked}
				state = State.DIALOGUE
				_dialogue_next = "results"
				_hide_all()
				_dialogue.play(ch["outro"])
				return
		"tower":
			var t := G.tower_def(int(_run["tower"]))
			var floors := mini(10, world.wave_index if victory else maxi(0, world.wave_index - 1))
			sub = "%s   ·   floor %d / 10" % [t["name"], floors]
			if floors >= 5:
				gear = G.roll_gear(0.2 if floors < 10 else 0.6)
				Save.add_gear(gear)
		"trial":
			sub = "Daily Trial   ·   %s" % G.MODIFIERS[_run["modifier"]]["name"]
			if Save.submit_daily(int(stats["score"])):
				lines.append("NEW DAILY BEST!")
	Save.save_data()
	_show_results({"title": "VICTORY" if victory else "DEFEATED", "sub": sub, "victory": victory, "stats": stats, "lines": lines, "gear": gear, "unlocked": unlocked})


func _show_results(result: Dictionary) -> void:
	state = State.RESULTS
	_vs_active = false
	get_tree().paused = false
	cine.clear()
	hud.visible = false
	world.attract()
	_hide_all()
	_results.open(result)
	Sfx.music("title", 1.5)


func _results_continue() -> void:
	if _result_was_story:
		_open_story()
	else:
		show_title()


# ---------------------------------------------------------------------------
# input, toasts and per-frame work
# ---------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _vs_active:
			return
		if state == State.PLAYING or state == State.PAUSED:
			toggle_pause()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("mute"):
		_show_toast("Sound off" if Sfx.toggle_mute() else "Sound on")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.PLAYING and not _vs_active:
		toggle_pause()


func _on_mission(m: Dictionary) -> void:
	_queue_toast("MISSION COMPLETE   ·   +%d scrolls" % int(m["scrolls"]), 2.8, G.C_GOLD)


func _on_feat(f: Dictionary) -> void:
	_queue_toast("FEAT UNLOCKED   ·   %s   ·   +%d scrolls" % [f["name"], int(f["scrolls"])], 2.6, G.C_GOLD)


## Toasts play one after another so a burst of rewards stays readable.
func _queue_toast(msg: String, dur: float, col: Color) -> void:
	_toast_queue.append([msg, dur, col])
	if not _toast_busy:
		_run_toasts()


func _run_toasts() -> void:
	_toast_busy = true
	while _toast_queue.size() > 0:
		var t: Array = _toast_queue.pop_front()
		_show_toast(t[0], t[1], t[2])
		await get_tree().create_timer(float(t[1]) + 0.15, true, false, true).timeout
	_toast_busy = false


func _show_toast(msg: String, dur := 1.4, col := UI.PAPER) -> void:
	_toast.text = msg
	_toast.label_settings.font_color = col
	_toast.modulate.a = 1.0
	_toast_t = dur


func _process(dt: float) -> void:
	var p := world.player
	var playing := state == State.PLAYING or state == State.PAUSED or state == State.BOON
	post.low_hp = clampf(1.0 - p.hp / maxf(1.0, p.max_hp * 0.3), 0.0, 1.0) if (playing and not p.dead) else 0.0
	post.aura = move_toward(post.aura, 1.0 if (playing and p.mantle) else 0.0, dt * 4.0)
	if _toast_t > 0.0:
		_toast_t -= dt
		_toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)


func _start_debug() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots=") or a.begins_with("--soak="):
			var d := ShotDirector.new()
			d.main = self
			add_child(d)
			return
		elif a.begins_with("--touchshots="):
			var t := TouchDirector.new()
			t.main = self
			add_child(t)
			return
		elif a == "--perfprobe":
			var probe := PerfProbe.new()
			probe.main = self
			add_child(probe)
			return
