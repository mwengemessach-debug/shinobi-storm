extends Control
## Volume, fullscreen, screen shake and damage-number settings.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _back: Button
var _rows := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.02, 0.01, 0.04, 0.72)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var parts := UI.menu_panel("SETTINGS")
	var panel: PanelContainer = parts[0]
	var vbox: VBoxContainer = parts[1]
	center.add_child(panel)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 14)
	vbox.add_child(grid)
	_slider(grid, "master", "Master volume")
	_slider(grid, "music", "Music")
	_slider(grid, "sfx", "Sound effects")
	_slider(grid, "shake", "Screen shake")
	if not G.touch_mode:
		_check(grid, "fullscreen", "Fullscreen")
	_check(grid, "numbers", "Damage numbers")
	_check(grid, "vibration", "Vibration")
	_slider(grid, "touch_size", "Touch button size")
	var ts: HSlider = _rows["touch_size"]
	ts.min_value = 0.85
	ts.max_value = 1.2
	ts.step = 0.05

	_back = UI.button("BACK", 26, Vector2(240.0, 50.0))
	_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back.pressed.connect(func(): closed.emit())
	vbox.add_child(_back)


func _slider(grid: GridContainer, key: String, title: String) -> void:
	grid.add_child(UI.label(title, 18, UI.PAPER))
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = Save.settings[key]
	s.custom_minimum_size = Vector2(280.0, 26.0)
	s.focus_mode = Control.FOCUS_ALL
	grid.add_child(s)
	var val := UI.label("%d%%" % int(round(float(Save.settings[key]) * 100.0)), 18, G.C_GOLD, UI.display_font())
	val.custom_minimum_size = Vector2(56.0, 0.0)
	grid.add_child(val)
	s.value_changed.connect(func(v: float):
		Save.settings[key] = v
		val.text = "%d%%" % int(round(v * 100.0))
		Save.apply_settings()
		Save.save_data()
		Sfx.play("ui_move", -8.0))
	_rows[key] = s


func _check(grid: GridContainer, key: String, title: String) -> void:
	grid.add_child(UI.label(title, 18, UI.PAPER))
	var c := CheckButton.new()
	c.button_pressed = Save.settings[key]
	c.focus_mode = Control.FOCUS_ALL
	grid.add_child(c)
	grid.add_child(Control.new())
	c.toggled.connect(func(on: bool):
		Save.settings[key] = on
		Save.apply_settings()
		Save.save_data()
		Sfx.play("ui_select", -6.0))
	_rows[key] = c


func open() -> void:
	for key in _rows.keys():
		if _rows[key] is HSlider:
			_rows[key].set_value_no_signal(Save.settings[key])
		else:
			_rows[key].set_pressed_no_signal(Save.settings[key])
	show()
	UI.fade_in(self)
	_back.grab_focus.call_deferred()


func close() -> void:
	hide()
