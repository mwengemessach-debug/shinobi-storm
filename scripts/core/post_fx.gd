extends CanvasLayer
## Screen-space post overlay (see shaders/post.gdshader).

const SHADER := preload("res://shaders/post.gdshader")

var fade := 0.0
var dim_target := 0.0
var low_hp := 0.0
var aura := 0.0

var _dim := 0.0
var _flash := Color(1.0, 1.0, 1.0, 0.0)
var _mat: ShaderMaterial


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	rect.material = _mat
	add_child(rect)


func flash(color: Color, alpha: float) -> void:
	_flash = Color(color.r, color.g, color.b, maxf(_flash.a, alpha))


func _process(dt: float) -> void:
	_dim = move_toward(_dim, dim_target, dt * 4.0)
	_flash.a = maxf(0.0, _flash.a - dt * 2.4)
	_mat.set_shader_parameter("flash_color", _flash)
	_mat.set_shader_parameter("dim", _dim)
	_mat.set_shader_parameter("fade", fade)
	_mat.set_shader_parameter("low_hp", low_hp)
	_mat.set_shader_parameter("aura", aura)
