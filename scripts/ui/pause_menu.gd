extends Control
## Pause menu.

signal resume_pressed
signal restart_pressed
signal howto_pressed
signal settings_pressed
signal quit_pressed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _resume: Button
var _missions: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.02, 0.01, 0.04, 0.6)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var parts := UI.menu_panel("PAUSED", G.C_CYAN)
	var panel: PanelContainer = parts[0]
	var vbox: VBoxContainer = parts[1]
	center.add_child(panel)
	var sub := UI.label("Catch your breath, shinobi", 17, UI.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	_resume = UI.button("RESUME", 30, Vector2(340.0, 56.0))
	_resume.pressed.connect(func(): resume_pressed.emit())
	vbox.add_child(_resume)
	var restart := UI.button("RESTART RUN", 24, Vector2(340.0, 48.0))
	restart.pressed.connect(func(): restart_pressed.emit())
	vbox.add_child(restart)
	var how := UI.button("HOW TO PLAY", 24, Vector2(340.0, 48.0))
	how.pressed.connect(func(): howto_pressed.emit())
	vbox.add_child(how)
	var opts := UI.button("SETTINGS", 24, Vector2(340.0, 48.0))
	opts.pressed.connect(func(): settings_pressed.emit())
	vbox.add_child(opts)
	var quit := UI.button("QUIT TO TITLE", 24, Vector2(340.0, 48.0))
	quit.pressed.connect(func(): quit_pressed.emit())
	vbox.add_child(quit)
	_missions = VBoxContainer.new()
	_missions.add_theme_constant_override("separation", 2)
	vbox.add_child(_missions)


func open(missions: Array = []) -> void:
	for c in _missions.get_children():
		_missions.remove_child(c)
		c.queue_free()
	if missions.size() > 0:
		var head := UI.label("MISSIONS", 20, G.C_ORANGE, UI.display_font())
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_missions.add_child(head)
		for m in missions:
			var done: bool = m["done"]
			var line := UI.label("%s   %s" % [m["text"], "DONE" if done else "%d/%d" % [int(m["progress"]), int(m["n"])]], 15, G.C_HP if done else UI.PAPER)
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_missions.add_child(line)
	show()
	UI.fade_in(self)
	_resume.grab_focus.call_deferred()


func close() -> void:
	hide()
