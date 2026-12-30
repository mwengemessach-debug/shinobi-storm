extends Camera2D
## Follow camera with look-ahead, trauma-based shake and zoom punch.

var target: Node2D = null
var trauma := 0.0
var base_zoom := 1.1
var look_ahead := 0.0

var _t := 0.0
var _punch := 0.0
var _focus_x := 1600.0
var _view_y := -200.0


func _ready() -> void:
	limit_left = 0
	limit_right = int(G.ARENA_W)
	limit_bottom = int(G.GROUND_MARGIN)
	limit_top = -1100
	position_smoothing_enabled = false
	_view_y = _rest_y()
	position = Vector2(1600.0, _view_y)
	enabled = true


## Camera height that keeps the ground line GROUND_MARGIN above the bottom of
## the screen, so the ability bar never covers the fighters.
func _rest_y() -> float:
	return G.GROUND_MARGIN - get_viewport_rect().size.y / base_zoom * 0.5


func snap_to(x: float) -> void:
	_focus_x = x
	position.x = x
	look_ahead = 0.0


func shake(amount: float) -> void:
	trauma = minf(1.0, trauma + amount / 30.0)


func punch(amount := 0.04) -> void:
	_punch = maxf(_punch, amount)


func _process(dt: float) -> void:
	_t += dt
	if target != null:
		var face: int = target.get("face") if target.get("face") != null else 1
		look_ahead = lerpf(look_ahead, face * 80.0, 1.0 - exp(-3.0 * dt))
		_focus_x = target.global_position.x + look_ahead
	position.x = _focus_x
	position.y = _rest_y()
	trauma = maxf(0.0, trauma - dt * 1.7)
	var s := trauma * trauma * float(Save.settings["shake"])
	offset = Vector2(
		(sin(_t * 61.0) + sin(_t * 37.0 + 1.7)) * 11.0 * s,
		(sin(_t * 53.0 + 0.6) + sin(_t * 29.0 + 2.9)) * 9.0 * s)
	_punch = lerpf(_punch, 0.0, 1.0 - exp(-9.0 * dt))
	zoom = Vector2.ONE * (base_zoom * (1.0 + _punch))
