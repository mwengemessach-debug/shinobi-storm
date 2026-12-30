extends Node2D
## Floating combat text: damage numbers, pickups, callouts.

const MAX_TEXTS := 60
const FONT_PATH := "res://assets/fonts/Bangers-Regular.ttf"

var texts: Array = []
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	if ResourceLoader.exists(FONT_PATH):
		var f: Font = load(FONT_PATH)
		if f != null:
			font = f


func clear() -> void:
	texts.clear()
	queue_redraw()


func add(x: float, y: float, s: String, col := Color.WHITE, size := 26.0, life := 0.8) -> void:
	if texts.size() >= MAX_TEXTS:
		texts.pop_front()
	texts.append({"x": x + randf_range(-10.0, 10.0), "y": y, "s": s, "col": col, "size": size, "life": life, "max": life, "vy": -110.0})


func tick(dt: float) -> void:
	var i := texts.size() - 1
	while i >= 0:
		var t: Dictionary = texts[i]
		var life: float = float(t["life"]) - dt
		t["life"] = life
		if life <= 0.0:
			texts.remove_at(i)
		else:
			t["y"] = float(t["y"]) + float(t["vy"]) * dt
			t["vy"] = float(t["vy"]) * (1.0 - minf(1.0, 3.0 * dt))
		i -= 1
	queue_redraw()


func _draw() -> void:
	for t in texts:
		var life: float = t["life"]
		var max_life: float = t["max"]
		var a := clampf(life / max_life * 2.0, 0.0, 1.0)
		var pop := 1.0 + maxf(0.0, life - max_life + 0.12) * 3.0
		var size := int(float(t["size"]) * pop)
		var pos := Vector2(float(t["x"]), float(t["y"]))
		var s: String = t["s"]
		draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, -1, size, maxi(4, size / 5), Color(0.07, 0.04, 0.1, a))
		draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, -1, size, Color(t["col"], a))
