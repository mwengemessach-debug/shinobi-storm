extends Node2D
## Afterimage: a frozen, tinted copy of a NinjaRig pose that fades out.

const NinjaRig = preload("res://scripts/render/ninja_rig.gd")

var st: Dictionary = {}
var life := 0.28
var max_life := 0.28
var tint := Color(0.45, 0.85, 1.0)


func _process(dt: float) -> void:
	life -= dt
	if life <= 0.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if st.is_empty():
		return
	var a := clampf(life / max_life, 0.0, 1.0)
	var face: int = st.get("face", 1)
	var dead_rot: float = st.get("dead_rot", 0.0)
	var s := st.duplicate()
	s["flash"] = 1.0
	s["outline"] = Color.WHITE
	draw_set_transform(Vector2(0.0, -6.0 * dead_rot), -1.45 * dead_rot * face, Vector2(face, 1.0))
	NinjaRig.draw_ninja(self, s)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	modulate = Color(tint.r, tint.g, tint.b, a * 0.55)
