extends Control
## Controls reference and gameplay tips.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _back: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.02, 0.01, 0.04, 0.78)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var parts := UI.menu_panel("HOW TO PLAY")
	var panel: PanelContainer = parts[0]
	var vbox: VBoxContainer = parts[1]
	center.add_child(panel)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	vbox.add_child(cols)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 5)
	cols.add_child(grid)
	var rows: Array = [
		["A / D  or  ← →", "Move"], ["W / SPACE / ↑", "Jump, press again to double jump"],
		["S + JUMP", "Drop through a platform"], ["J  or  Z", "Strike: 3-hit combo, the third launches"],
		["K  or  X", "Heavy: launches and breaks guards; in the air it dives"], ["L  or  C", "Throw kunai"],
		["B  or  CTRL", "Block. Press just before a hit to PARRY"], ["SHIFT", "Dash: time it for a PERFECT DODGE"],
		["I  or  V", "Signature skill (35 chakra)"], ["O  or  N", "Echo Clones: allies for a few seconds (45)"],
		["H  or  Q", "Decoy Swap: teleport behind a foe (15)"], ["HOLD U  or  F", "Focus: restore chakra"],
		["Y  or  T", "Storm Mantle when the gauge is full"], ["E  or  R", "Ultimate at full chakra"],
		["ESC  or  P", "Pause"], ["M", "Mute"],
	]
	var last_tip := "Gamepad: stick move, A jump, B dash, X strike, Y heavy, RB kunai, LB block, LT focus, RT ultimate, R3 skill, L3 mantle, Back swap."
	if G.touch_mode:
		rows = [
			["LEFT THUMB", "Move: drag the stick left or right"],
			["STICK DOWN + JUMP", "Drop through a platform"],
			["STRIKE", "3-hit combo, the third launches"],
			["HEAVY", "Launches and breaks guards; in the air it dives"],
			["KUNAI", "Throw kunai"],
			["BLOCK", "Hold to guard; tap just before a hit to PARRY"],
			["DASH", "Dash through danger: time it for a PERFECT DODGE"],
			["SKILL", "Signature skill (35 chakra)"],
			["CLONES", "Echo Clones: allies for a few seconds (45)"],
			["SWAP", "Decoy Swap: teleport behind a foe (15)"],
			["HOLD FOCUS", "Focus: restore chakra"],
			["MANTLE", "Storm Mantle when the gauge is full"],
			["ULT", "Ultimate at full chakra, or a finishing blow"],
			["II", "Pause"],
		]
		last_tip = "MANTLE and ULT buttons appear only while they are charged."
	for pair in rows:
		grid.add_child(UI.label(pair[0], 15, G.C_GOLD, UI.display_font()))
		grid.add_child(UI.label(pair[1], 15, UI.PAPER))

	var tips := VBoxContainer.new()
	tips.add_theme_constant_override("separation", 6)
	tips.custom_minimum_size = Vector2(400.0, 0.0)
	cols.add_child(tips)
	tips.add_child(UI.label("FIELD NOTES", 26, G.C_ORANGE, UI.display_font()))
	for line in [
		"Strike enemy projectiles to deflect them back.",
		"Bulwarks block frontal hits. Break the guard with a heavy hit, a skill, or strike from behind.",
		"Strike a foe during its wind-up for a COUNTER hit.",
		"Kill a Bomber to turn it into a flying bomb that blasts its allies.",
		"Bring a boss to the brink and it staggers: press ULT for a FINISHING BLOW.",
		"Pick one boon after every wave. They stack.",
		"Waves are ranked S to C. Better ranks pay more scrolls for TRAINING.",
		"Bosses and Towers drop loot. Equip it in LOADOUT.",
		last_tip,
	]:
		var l := UI.label("•  " + line, 14, UI.PAPER)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(400.0, 0.0)
		tips.add_child(l)

	_back = UI.button("BACK", 26, Vector2(240.0, 50.0))
	_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back.pressed.connect(func(): closed.emit())
	vbox.add_child(_back)


func open() -> void:
	show()
	UI.fade_in(self)
	_back.grab_focus.call_deferred()


func close() -> void:
	hide()
