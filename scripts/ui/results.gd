extends Control
## End-of-run summary: victory or defeat, the run statistics, and everything
## that was earned (scrolls, loot, a new fighter).

signal retry_pressed
signal continue_pressed
signal menu_pressed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _title: Label
var _sub: Label
var _tiles := {}
var _rewards: VBoxContainer
var _retry: Button
var _continue: Button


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
	var parts := UI.menu_panel("")
	var panel: PanelContainer = parts[0]
	var vbox: VBoxContainer = parts[1]
	center.add_child(panel)
	_title = UI.title("VICTORY", 66, G.C_GOLD, 10)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title)
	_sub = UI.label("", 17, UI.MUTED)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_sub)

	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 12)
	vbox.add_child(stats)
	for entry in [["score", "SCORE"], ["wave", "WAVE"], ["kills", "DEFEATED"], ["max_combo", "MAX COMBO"], ["time", "TIME"], ["scrolls", "SCROLLS"]]:
		var tile := PanelContainer.new()
		tile.add_theme_stylebox_override("panel", UI.box(Color(1.0, 1.0, 1.0, 0.05), Color(1.0, 1.0, 1.0, 0.14), 1, 10, 10.0))
		tile.custom_minimum_size = Vector2(126.0, 0.0)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tile.add_child(tv)
		var val := UI.label("0", 40, G.C_GOLD, UI.display_font())
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(val)
		var cap := UI.label(entry[1], 12, UI.MUTED)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(cap)
		stats.add_child(tile)
		_tiles[entry[0]] = val

	_rewards = VBoxContainer.new()
	_rewards.add_theme_constant_override("separation", 4)
	vbox.add_child(_rewards)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vbox.add_child(row)
	_retry = UI.button("RETRY", 26, Vector2(200.0, 56.0))
	_retry.pressed.connect(func(): retry_pressed.emit())
	row.add_child(_retry)
	_continue = UI.button("CONTINUE", 30, Vector2(260.0, 56.0))
	_continue.pressed.connect(func(): continue_pressed.emit())
	row.add_child(_continue)
	var menu := UI.button("MENU", 24, Vector2(160.0, 56.0))
	menu.pressed.connect(func(): menu_pressed.emit())
	row.add_child(menu)


## `result` holds title, sub, victory, stats, lines (strings), gear (or null)
## and unlocked (fighter id or "").
func open(result: Dictionary) -> void:
	var victory: bool = result.get("victory", false)
	var stats: Dictionary = result.get("stats", {})
	_title.text = String(result.get("title", "VICTORY" if victory else "DEFEATED"))
	_title.add_theme_color_override("font_color", G.C_GOLD if victory else G.C_RED)
	_sub.text = String(result.get("sub", ""))
	_tiles["score"].text = str(int(stats.get("score", 0)))
	_tiles["wave"].text = str(int(stats.get("wave", 0)))
	_tiles["kills"].text = str(int(stats.get("kills", 0)))
	_tiles["max_combo"].text = str(int(stats.get("max_combo", 0)))
	var secs := int(stats.get("time", 0.0))
	_tiles["time"].text = "%d:%02d" % [secs / 60, secs % 60]
	_tiles["scrolls"].text = "+%d" % int(stats.get("scrolls", 0))
	for c in _rewards.get_children():
		_rewards.remove_child(c)
		c.queue_free()
	for line in result.get("lines", []):
		var l := UI.label(line, 16, UI.PAPER)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rewards.add_child(l)
	var gear = result.get("gear", null)
	if gear is Dictionary and gear.has("base"):
		var rar: Dictionary = G.RARITY[int(gear["rarity"])]
		var g := UI.label("LOOT   ·   %s   ·   %s" % [G.gear_name(gear), G.gear_text(gear)], 20, rar["color"], UI.display_font(), 5)
		g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rewards.add_child(g)
	var unlocked := String(result.get("unlocked", ""))
	if unlocked != "":
		var h := G.hero_def(unlocked)
		var u := UI.label("NEW FIGHTER   ·   %s, %s" % [h["name"], h["title"]], 24, h["color"], UI.display_font(), 5)
		u.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rewards.add_child(u)
	_continue.text = "CONTINUE" if victory else "MENU"
	_retry.visible = not victory
	show()
	UI.fade_in(self)
	_continue.grab_focus.call_deferred()


func close() -> void:
	hide()
