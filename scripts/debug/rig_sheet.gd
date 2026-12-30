extends Node2D
## Developer tool: renders every character look in a grid of poses and saves a
## screenshot. Run with:
##   godot --path . res://scripts/debug/rig_sheet.tscn -- --out=/tmp/rig_sheet.png

const NinjaRig = preload("res://scripts/render/ninja_rig.gd")
const Looks = preload("res://scripts/render/looks.gd")

const POSES: Array = ["idle", "run", "atk0", "atk1", "atk2", "windup", "dash", "charge"]
const KINDS: Array = ["hero", "clone", "rogue", "slinger", "crusher", "bomber", "wraith", "bulwark", "crow", "witch", "demon"]

var _frames := 0
var _out := "/tmp/rig_sheet.png"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	var row := 0
	for kind in KINDS:
		var col := 0
		for pose in POSES:
			var rig := NinjaRig.new()
			rig.setup(Looks.hero() if kind == "hero" else (Looks.clone() if kind == "clone" else Looks.enemy(kind)))
			rig.position = Vector2(90.0 + col * 150.0, 150.0 + row * 118.0)
			rig.pose = pose
			rig.speed = 400.0 if pose == "run" else 0.0
			rig.face = 1
			rig.ground_y = rig.position.y
			if kind == "bulwark":
				rig.shield_up = true
			add_child(rig)
			col += 1
		row += 1


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 1400), Color("3a2a55"))


func _process(_dt: float) -> void:
	_frames += 1
	if _frames == 50:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_out)
		print("saved ", _out, " ", img.get_size())
		get_tree().quit()
