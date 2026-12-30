extends Control
## Feats: one-time achievements, each paying scrolls the first time it is earned.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _count: Label
var _cells := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.02, 0.01, 0.04, 0.8)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var parts := UI.menu_panel("FEATS")
	var panel: PanelContainer = parts[0]
	var vbox: VBoxContainer = parts[1]
	center.add_child(panel)

	_count = UI.label("", 18, G.C_ORANGE, UI.display_font(), 4)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_count)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(grid)
	for x in G.FEATS:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(430.0, 0.0)
		row.add_theme_constant_override("separation", 8)
		var mark := UI.label("", 15, UI.MUTED, UI.display_font())
		mark.custom_minimum_size = Vector2(54.0, 0.0)
		row.add_child(mark)
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 0)
		var name_label := UI.label(x["name"], 20, UI.MUTED, UI.display_font())
		texts.add_child(name_label)
		texts.add_child(UI.label("%s   ·   +%d scrolls" % [x["desc"], int(x["scrolls"])], 13, UI.MUTED))
		row.add_child(texts)
		grid.add_child(row)
		_cells[x["id"]] = [mark, name_label]

	var back := UI.button("BACK", 26, Vector2(240.0, 50.0))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): closed.emit())
	vbox.add_child(back)


func _refresh() -> void:
	var earned := 0
	for id in _cells.keys():
		var done: bool = Save.feats.has(id)
		if done:
			earned += 1
		var mark: Label = _cells[id][0]
		var name_label: Label = _cells[id][1]
		mark.text = "DONE" if done else "-"
		mark.add_theme_color_override("font_color", G.C_HP if done else UI.MUTED)
		name_label.add_theme_color_override("font_color", G.C_GOLD if done else UI.MUTED)
	_count.text = "%d / %d UNLOCKED" % [earned, G.FEATS.size()]


func open() -> void:
	_refresh()
	show()
	UI.fade_in(self)


func close() -> void:
	hide()
