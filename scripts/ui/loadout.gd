extends Control
## Loadout: three gear slots (weapon, armor, charm) filled from the pack of
## loot won in Story and Towers. Spare pieces can be sold for scrolls.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _slots := {}
var _list: VBoxContainer
var _scrolls: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.02, 0.01, 0.04, 0.86)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var parts := UI.menu_panel("LOADOUT")
	var panel: PanelContainer = parts[0]
	var vbox: VBoxContainer = parts[1]
	center.add_child(panel)

	var slots := HBoxContainer.new()
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	slots.add_theme_constant_override("separation", 14)
	vbox.add_child(slots)
	for slot in G.GEAR_SLOTS:
		var btn := UI.button("", 18, Vector2(250.0, 66.0))
		btn.pressed.connect(_unequip.bind(slot))
		slots.add_child(btn)
		_slots[slot] = btn

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(800.0, 290.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)

	_scrolls = UI.label("", 24, G.C_ORANGE, UI.display_font(), 5)
	_scrolls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_scrolls)

	var back := UI.button("BACK", 26, Vector2(240.0, 50.0))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): closed.emit())
	vbox.add_child(back)


func _unequip(slot: String) -> void:
	if int(Save.equipped[slot]) < 0:
		return
	Save.equipped[slot] = -1
	Save.save_data()
	Sfx.play("ui_back", -4.0)
	_refresh()


func _equip(idx: int) -> void:
	var slot: String = G.gear_def(Save.inventory[idx]["base"])["slot"]
	Save.equip(slot, idx)
	Save.save_data()
	Sfx.play("ui_select", -3.0)
	_refresh()


func _sell(idx: int) -> void:
	Save.salvage(idx)
	Save.save_data()
	Sfx.play("buy", -2.0)
	_refresh()


func _refresh() -> void:
	for slot in G.GEAR_SLOTS:
		var btn: Button = _slots[slot]
		var idx := int(Save.equipped[slot])
		btn.text = "%s\n%s" % [slot.to_upper(), "empty" if idx < 0 else G.gear_name(Save.inventory[idx])]
		btn.add_theme_color_override("font_color", UI.MUTED if idx < 0 else G.RARITY[int(Save.inventory[idx]["rarity"])]["color"])
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if Save.inventory.is_empty():
		var empty := UI.label("No gear yet. Defeat bosses and climb Towers to find loot.", 16, UI.MUTED)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(empty)
	for i in Save.inventory.size():
		var item: Dictionary = Save.inventory[i]
		var rar: Dictionary = G.RARITY[int(item["rarity"])]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_label := UI.label(G.gear_name(item), 18, rar["color"], UI.display_font())
		name_label.custom_minimum_size = Vector2(280.0, 0.0)
		row.add_child(name_label)
		var stat := UI.label(G.gear_text(item), 15, UI.PAPER)
		stat.custom_minimum_size = Vector2(190.0, 0.0)
		row.add_child(stat)
		var worn := false
		for slot in G.GEAR_SLOTS:
			if int(Save.equipped[slot]) == i:
				worn = true
		var eq := UI.button("WORN" if worn else "EQUIP", 18, Vector2(110.0, 38.0))
		eq.disabled = worn
		eq.pressed.connect(_equip.bind(i))
		row.add_child(eq)
		var sell := UI.button("SELL +%d" % (1 << int(item["rarity"])), 18, Vector2(130.0, 38.0))
		sell.pressed.connect(_sell.bind(i))
		row.add_child(sell)
		_list.add_child(row)
	_scrolls.text = "SCROLLS  %d" % Save.scrolls


func open() -> void:
	_refresh()
	show()
	UI.fade_in(self)


func close() -> void:
	hide()
