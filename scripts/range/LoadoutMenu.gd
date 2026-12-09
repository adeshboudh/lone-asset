class_name LoadoutMenu
extends CanvasLayer
# LOADOUT MENU. Tab toggles a panel with the guns of Loadout.GUNS (ItemList), the selected gun's
# optics, muzzles and lasers plus "none" (OptionButtons) and an Apply button that calls
# Loadout.equip() and closes the menu.
# While open: GameData.freeze = true (the rig, player and mouse look stop), isFiring/isAiming are cleared
# and the mouse is shown. Closing restores mouse capture and the freeze value from before open() (_was_frozen).
# Points to: scripts/range/Loadout.gd (the `loadout` export), scenes/loadout_menu.tscn, scenes/range.tscn.
# Stands in for: the original game's inventory/loadout UI (Scripts/Interface.gd); here just lists and a button.

@export var loadout: Loadout
var gd: GameData = preload("res://resources/GameData.tres")
var _was_frozen := false  # freeze value before open(); close() restores it
var gun_ids: Array[String] = []

@onready var panel: Control = $Panel
@onready var guns: ItemList = find_child("Guns", true, false)
@onready var optics: OptionButton = find_child("Optics", true, false)
@onready var muzzles: OptionButton = find_child("Muzzles", true, false)
@onready var lasers: OptionButton = find_child("Lasers", true, false)
@onready var apply_button: Button = find_child("Apply", true, false)

func _ready() -> void:
	for id: String in Loadout.GUNS:
		gun_ids.append(id)
		guns.add_item(Loadout.GUNS[id]["name"])
	guns.item_selected.connect(_on_gun_selected)
	apply_button.pressed.connect(_on_apply)
	guns.select(0)
	_on_gun_selected(0)
	panel.hide()

func is_open() -> bool:
	return panel.visible

func open() -> void:
	if is_open():
		return
	panel.show()
	_was_frozen = gd.freeze
	gd.freeze = true
	gd.isFiring = false
	gd.isAiming = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	if not is_open():
		return
	panel.hide()
	gd.freeze = _was_frozen
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func toggle() -> void:
	if is_open():
		close()
	else:
		open()

func _fill(box: OptionButton, items: Array) -> void:
	box.clear()
	box.add_item("none")
	for item: String in items:
		box.add_item(item)

func _on_gun_selected(index: int) -> void:
	_fill(optics, Loadout.GUNS[gun_ids[index]]["optics"])
	_fill(muzzles, Loadout.GUNS[gun_ids[index]]["muzzles"])
	_fill(lasers, Loadout.GUNS[gun_ids[index]]["lasers"])

func _chosen(box: OptionButton) -> String:
	return "" if box.selected <= 0 else box.get_item_text(box.selected)

func _on_apply() -> void:
	var sel := guns.get_selected_items()
	var gun := gun_ids[sel[0]] if sel.size() > 0 else gun_ids[0]
	loadout.equip(gun, _chosen(optics), _chosen(muzzles), _chosen(lasers))
	close()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_TAB:
		toggle()

# A focused control would turn Tab into focus navigation before _unhandled_input sees it; while the
# menu is open take Tab here so it still closes the menu.
func _input(e: InputEvent) -> void:
	if is_open() and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_TAB:
		toggle()
		get_viewport().set_input_as_handled()
