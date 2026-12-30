extends CanvasLayer
## On-screen controls for phones and tablets: a floating movement stick on
## the left, an action cluster on the right and a pause button. Touches are
## translated into the same input actions the keyboard and gamepad use, so
## gameplay code needs no special cases.

const UI = preload("res://scripts/ui/ui_kit.gd")

const STICK_R := 72.0
const KNOB_R := 34.0
const STICK_DEAD := 0.22
## Fraction of the screen width (from the left) where a touch starts the stick.
const STICK_ZONE := 0.42
## Extra reach around a button so slightly off-centre taps still land.
const SLOP := 12.0
## Strike button centre, measured from the bottom-right corner.
const PAUSE_POS := Vector2(46.0, 46.0)
const PAUSE_R := 26.0

## `x` and `y` are measured from the bottom-right corner: the strike button
## sits in the corner, the other core actions around it, and the skills form
## an arc further up. Mantle and Ultimate appear only while charged.
const BUTTONS: Array = [
	{"action": "strike", "label": "STRIKE", "r": 58.0, "x": 100.0, "y": 96.0, "col": Color("ff7b1c")},
	{"action": "heavy", "label": "HEAVY", "r": 46.0, "x": 226.0, "y": 84.0, "col": Color("ff4a4a")},
	{"action": "jump", "label": "JUMP", "r": 42.0, "x": 212.0, "y": 190.0, "col": Color("f4ead8")},
	{"action": "kunai", "label": "KUNAI", "r": 36.0, "x": 300.0, "y": 190.0, "col": Color("d8dee6")},
	{"action": "dash", "label": "DASH", "r": 40.0, "x": 96.0, "y": 196.0, "col": Color("bfe8ff")},
	{"action": "block", "label": "BLOCK", "r": 40.0, "x": 156.0, "y": 292.0, "col": Color("9fe8ff")},
	{"action": "orb", "label": "SKILL", "r": 34.0, "x": 376.0, "y": 96.0, "col": Color("6fe3ff")},
	{"action": "clones", "label": "CLONES", "r": 34.0, "x": 384.0, "y": 190.0, "col": Color("6fe3ff")},
	{"action": "swap", "label": "SWAP", "r": 34.0, "x": 340.0, "y": 268.0, "col": Color("6fe3ff")},
	{"action": "focus", "label": "FOCUS", "r": 34.0, "x": 276.0, "y": 336.0, "col": Color("3d8bff")},
	{"action": "mantle", "label": "MANTLE", "r": 34.0, "x": 196.0, "y": 372.0, "col": Color("ffd23a")},
	{"action": "ultimate", "label": "ULT", "r": 34.0, "x": 112.0, "y": 392.0, "col": Color("b79bff")},
]

var main: Node = null
var world: Node2D = null

var _canvas: Control
var _events: Array = []
var _active := false
var _stick_i := -1
var _stick_origin := Vector2.ZERO
var _stick_dir := Vector2.ZERO
var _stick_down := false
var _holds := {}
var _pressed := {}
var _held_actions := {}
var _move := 0.0
var _t := 0.0
## Layout scale from the settings ("Touch button size").
var _sc := 1.0


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw)
	add_child(_canvas)
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_events.append(event)


## Touches are queued here and applied on the physics tick, where the game
## reads its input, so a tap is never missed between frames.
func _physics_process(_dt: float) -> void:
	if main == null or not G.touch_mode:
		if _active:
			_set_active(false)
		return
	var playing: bool = main.state == main.State.PLAYING and not get_tree().paused
	if playing != _active:
		_set_active(playing)
	if not _active:
		_events.clear()
		return
	for ev in _events:
		if ev is InputEventScreenTouch:
			if ev.pressed:
				_touch_down(ev.index, ev.position)
			else:
				_touch_up(ev.index)
		else:
			_touch_move(ev.index, ev.position)
	_events.clear()
	_apply_stick()


func _process(dt: float) -> void:
	if _active:
		_t += dt
		_sc = float(Save.settings["touch_size"])
		_canvas.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_all()


func _set_active(on: bool) -> void:
	_active = on
	visible = on
	if not on:
		_release_all()


func _release_all() -> void:
	for a in _held_actions.keys():
		Input.action_release(a)
	_held_actions.clear()
	_pressed.clear()
	_holds.clear()
	_events.clear()
	_stick_i = -1
	_stick_dir = Vector2.ZERO
	_stick_down = false
	_move = 0.0


# ---------------------------------------------------------------------------
# touches
# ---------------------------------------------------------------------------
func _touch_down(i: int, pos: Vector2) -> void:
	var b := _hit(pos)
	if b >= 0:
		_holds[i] = b
		_press(b)
		return
	if _stick_i < 0 and pos.x < _canvas.size.x * STICK_ZONE and pos.y > _canvas.size.y * 0.18:
		_stick_i = i
		_stick_origin = pos
		_stick_dir = Vector2.ZERO
		return
	if pos.distance_to(_pause_pos()) <= PAUSE_R + SLOP:
		main.toggle_pause()


func _touch_move(i: int, pos: Vector2) -> void:
	if i == _stick_i:
		_stick_dir = (pos - _stick_origin) / (STICK_R * _sc)
		if _stick_dir.length() > 1.0:
			_stick_dir = _stick_dir.normalized()
		return
	if not _holds.has(i):
		return
	var b: int = _holds[i]
	if b < 0:
		return
	if pos.distance_to(_button_pos(b)) > float(BUTTONS[b]["r"]) * _sc + SLOP * 2.0:
		# Slid off the button: let the thumb roll onto a neighbour.
		_release(b)
		var nb := _hit(pos)
		if nb >= 0:
			_holds[i] = nb
			_press(nb)
		else:
			_holds[i] = -1


func _touch_up(i: int) -> void:
	if i == _stick_i:
		_stick_i = -1
		_stick_dir = Vector2.ZERO
		return
	if _holds.has(i):
		var b: int = _holds[i]
		if b >= 0:
			_release(b)
		_holds.erase(i)


## Index of the visible button under a point, or -1.
func _hit(pos: Vector2) -> int:
	if world == null:
		return -1
	var best := -1
	var best_d := SLOP
	for i in BUTTONS.size():
		if not _status(i, world.player)["visible"]:
			continue
		var d := pos.distance_to(_button_pos(i)) - float(BUTTONS[i]["r"]) * _sc
		if d <= best_d:
			best_d = d
			best = i
	return best


func _press(b: int) -> void:
	_pressed[b] = true
	var a: String = BUTTONS[b]["action"]
	if not _held_actions.has(a):
		_held_actions[a] = true
		Input.action_press(a)


func _release(b: int) -> void:
	_pressed.erase(b)
	var a: String = BUTTONS[b]["action"]
	for other in _pressed.keys():
		if BUTTONS[other]["action"] == a:
			return
	if _held_actions.has(a):
		_held_actions.erase(a)
		Input.action_release(a)


func _apply_stick() -> void:
	var s := 0.0
	var mag := absf(_stick_dir.x)
	if mag > STICK_DEAD:
		s = signf(_stick_dir.x) * clampf((mag - STICK_DEAD) / (1.0 - STICK_DEAD), 0.0, 1.0)
	if absf(s - _move) > 0.02 or (s == 0.0) != (_move == 0.0):
		_move = s
		if s > 0.0:
			_hold("move_right", s)
			_drop("move_left")
		elif s < 0.0:
			_hold("move_left", -s)
			_drop("move_right")
		else:
			_drop("move_left")
			_drop("move_right")
	var want_down := _stick_dir.y > 0.6
	if want_down != _stick_down:
		_stick_down = want_down
		if want_down:
			_hold("down", 1.0)
		else:
			_drop("down")


func _hold(action: String, strength: float) -> void:
	if not _held_actions.has(action):
		_held_actions[action] = true
	Input.action_press(action, strength)


func _drop(action: String) -> void:
	if _held_actions.has(action):
		_held_actions.erase(action)
		Input.action_release(action)


# ---------------------------------------------------------------------------
# layout
# ---------------------------------------------------------------------------
func _button_pos(i: int) -> Vector2:
	var b: Dictionary = BUTTONS[i]
	return Vector2(_canvas.size.x - float(b["x"]) * _sc, _canvas.size.y - float(b["y"]) * _sc)


func _pause_pos() -> Vector2:
	return Vector2(_canvas.size.x - PAUSE_POS.x, PAUSE_POS.y)


## Mirrors the readiness rules of the HUD ability bar.
func _status(i: int, p: Node2D) -> Dictionary:
	var st := {"ready": true, "cd": 0.0, "cost": 0.0, "visible": true, "pulse": false}
	var cdr: float = p.stats["cdr"]
	match String(BUTTONS[i]["action"]):
		"dash":
			st["ready"] = p.dash_cd_t <= 0.0
			st["cd"] = clampf(p.dash_cd_t / maxf(0.05, float(p.stats["dash_cd"]) * cdr), 0.0, 1.0)
		"orb":
			st["cost"] = p.orb_cost()
			st["col"] = G.hero["color"]
			st["ready"] = p.chakra >= st["cost"] and p.orb_t <= 0.0
		"clones":
			st["cost"] = 45.0
			st["ready"] = p.chakra >= 45.0 and p.clone_cd_t <= 0.0
			st["cd"] = clampf(p.clone_cd_t / (1.2 * cdr), 0.0, 1.0)
		"swap":
			st["cost"] = 15.0
			st["ready"] = p.chakra >= 15.0 and p.swap_cd_t <= 0.0
			st["cd"] = clampf(p.swap_cd_t / (0.8 * cdr), 0.0, 1.0)
		"mantle":
			st["ready"] = p.storm >= 100.0 and not p.mantle
			st["visible"] = st["ready"]
			st["pulse"] = true
		"ultimate":
			st["cost"] = p.max_chakra
			st["ready"] = p.chakra >= p.max_chakra - 0.5
			st["visible"] = st["ready"]
			st["pulse"] = true
			if world.finish_target() != null:
				st["ready"] = true
				st["visible"] = true
				st["cost"] = 0.0
	return st


# ---------------------------------------------------------------------------
# drawing
# ---------------------------------------------------------------------------
func _draw() -> void:
	if not _active or world == null:
		return
	var c := _canvas
	var p: Node2D = world.player
	var f := UI.display_font()
	var ink := UI.INK

	# --- movement stick ---
	var held := _stick_i >= 0
	var base := _stick_origin if held else Vector2(150.0, c.size.y - 150.0)
	var a := 1.0 if held else 0.6
	var sr := STICK_R * _sc
	var kr := KNOB_R * _sc
	c.draw_circle(base, sr, Color(0.05, 0.03, 0.08, 0.36 * a))
	c.draw_arc(base, sr, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.5 * a), 3.0, true)
	for sgn in [-1.0, 1.0]:
		var tip := base + Vector2(sgn * (sr + 22.0), 0.0)
		c.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-sgn * 12.0, -9.0), tip + Vector2(-sgn * 12.0, 9.0)]),
			Color(1.0, 1.0, 1.0, 0.45 * a))
	var knob := base + _stick_dir * (sr - kr)
	c.draw_circle(knob, kr, Color(1.0, 1.0, 1.0, 0.3 * a))
	c.draw_arc(knob, kr, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.85 * a), 3.0, true)

	# --- action buttons ---
	for i in BUTTONS.size():
		var b: Dictionary = BUTTONS[i]
		var st := _status(i, p)
		if not st["visible"]:
			continue
		var pos := _button_pos(i)
		var r: float = float(b["r"]) * _sc
		var col: Color = st["col"] if st.has("col") else b["col"]
		var down := _pressed.has(i)
		var ready: bool = st["ready"]
		var rr := r * (0.93 if down else 1.0)
		if down:
			c.draw_circle(pos, rr, Color(col, 0.55))
		else:
			c.draw_circle(pos, rr, Color(0.05, 0.03, 0.08, 0.42))
		if ready and st["pulse"]:
			c.draw_circle(pos, rr, Color(col, 0.2 + 0.14 * sin(_t * 8.0)))
		var label: String = String(G.hero["skill"]) if String(b["action"]) == "orb" else String(b["label"])
		if String(b["action"]) == "ultimate" and world.finish_target() != null:
			label = "FINISH"
		var fs := int(r * 0.37) if r > 45.0 else maxi(11, int(r * 0.37))
		c.draw_string_outline(f, pos + Vector2(-r, fs * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, 5, ink)
		c.draw_string(f, pos + Vector2(-r, fs * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs,
			Color.WHITE if ready or r > 45.0 else Color(0.86, 0.84, 0.92, 0.75))
		var cd: float = st["cd"]
		if cd > 0.0:
			c.draw_arc(pos, rr - 5.0, -PI * 0.5, -PI * 0.5 + TAU * cd, 48, Color(1.0, 1.0, 1.0, 0.6), 4.0, true)
		c.draw_arc(pos, rr, 0.0, TAU, 64, col if ready else Color(1.0, 1.0, 1.0, 0.26), 3.0, true)
		var cost: float = st["cost"]
		if cost > 0.0:
			c.draw_string_outline(f, pos + Vector2(-r, -r * 0.42), str(int(cost)), HORIZONTAL_ALIGNMENT_RIGHT, r * 2.0 - 6.0, 13, 4, ink)
			c.draw_string(f, pos + Vector2(-r, -r * 0.42), str(int(cost)), HORIZONTAL_ALIGNMENT_RIGHT, r * 2.0 - 6.0, 13,
				G.C_CYAN if p.chakra >= cost else G.C_RED)

	# --- pause ---
	var pp := _pause_pos()
	c.draw_circle(pp, PAUSE_R, Color(0.05, 0.03, 0.08, 0.5))
	c.draw_arc(pp, PAUSE_R, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.6), 2.5, true)
	for dx in [-6.0, 6.0]:
		c.draw_rect(Rect2(pp + Vector2(dx - 2.5, -9.0), Vector2(5.0, 18.0)), Color.WHITE)
