extends Node2D
## Near-camera silhouettes drawn over the world for a sense of depth.

var biome: Dictionary = {}
var cam_x := 0.0
var view_w := 1280.0
var _t := 0.0


func _process(dt: float) -> void:
	_t += dt
	queue_redraw()


func _draw() -> void:
	if biome.is_empty():
		return
	var col: Color = biome["near"]
	col = col.darkened(0.4)
	var f := 1.35
	var step := 150.0
	var off := cam_x * f
	var first := int(floor((off - 260.0) / step))
	var count := int(view_w / step) + 5
	for i in range(first, first + count):
		var x := i * step - off + G.hashf(i * 3.7) * 80.0
		var r := 58.0 + G.hashf(i * 1.3) * 46.0
		var sway := sin(_t * 1.4 + i) * 3.0
		draw_circle(Vector2(x + sway, 132.0), r, col)
		draw_circle(Vector2(x + r * 0.8 + sway, 138.0), r * 0.8, col)
		draw_circle(Vector2(x - r * 0.7, 140.0), r * 0.7, col)
