class_name LoadoutMenu
extends GlassScreen
# LOADOUT SCREEN, inventory style, opened at the weapon rack (WeaponRack); Tab or Esc closes it.
# Left: every gun of Loadout.GUNS as a picture cell, grouped by type. Right: the selected gun, its optic, muzzle
# and laser slots, and the attachments it takes. Click or drag to choose; EQUIP calls Loadout.equip() and closes.
# Opening, closing, the mouse and the frozen player: GlassScreen.
# Points to: scripts/range/Loadout.gd (the `loadout` export), game/ui/loadout/, scenes/loadout_menu.tscn.

const GUN_CELL := Vector2(140, 78)
const PART_CELL := Vector2(120, 78)
const SLOT_CELL := Vector2(248, 96)
const COLUMNS := 6

@export var loadout: Loadout
var selected_gun: String = ""
var selection: Dictionary = LoadoutScreenRules.empty_selection()

var _gun_cells: Dictionary = {}  # gun id -> LoadoutCell
var _slot_cells: Dictionary = {}  # slot name -> LoadoutCell
var _part_boxes: Dictionary = {}  # slot name -> VBoxContainer (heading + grid)
var _part_grids: Dictionary = {}  # slot name -> GridContainer
var _picture: TextureRect
var _name: Label
var _stats: Label
var _equip_button: GlassButton


func _on_open() -> void:
	if loadout != null and Loadout.GUNS.has(loadout.current_gun):
		selection = {
			"optic": loadout.current_optic, "muzzle": loadout.current_muzzle, "laser": loadout.current_laser,
		}
		select_gun(loadout.current_gun)


func select_gun(id: String) -> void:
	selected_gun = id
	selection = LoadoutScreenRules.carried_over(Loadout.GUNS[id], selection)
	_refresh()


func toggle_part(slot: String, part: String) -> void:
	selection = LoadoutScreenRules.toggled(Loadout.GUNS[selected_gun], selection, slot, part)
	_refresh()


func equip_selected() -> void:
	loadout.equip(selected_gun, selection["optic"], selection["muzzle"], selection["laser"])
	close()


# --- Content -----------------------------------------------------------------------------------------------

func _refresh() -> void:
	var gun: Dictionary = Loadout.GUNS[selected_gun]
	var data: WeaponData = Loadout.data_of(selected_gun)
	for id: String in _gun_cells:
		(_gun_cells[id] as LoadoutCell).highlighted = id == selected_gun
	_picture.texture = data.icon
	_name.text = String(gun["name"]).to_upper()
	_stats.text = "%s   |   %s   |   %d ROUNDS   |   DAMAGE %d   |   PENETRATION %d" % [
		data.weaponAction.to_upper(), data.caliber, data.magazineSize, roundi(data.damage), data.penetration]
	for slot: String in LoadoutScreenRules.SLOTS:
		_refresh_slot(gun, slot)


func _refresh_slot(gun: Dictionary, slot: String) -> void:
	var fitted: String = selection[slot]
	var parts: Array = LoadoutScreenRules.options(gun, slot)
	var cell: LoadoutCell = _slot_cells[slot]
	cell.disabled = parts.is_empty()
	cell.highlighted = fitted != ""
	if fitted != "":
		cell.show_item(LoadoutCell.part_icon(fitted), fitted)
	else:
		cell.show_item(null, "NO %s MOUNT" % slot.to_upper() if parts.is_empty() else "%s: EMPTY" % slot.to_upper())
	(_part_boxes[slot] as Control).visible = not parts.is_empty()
	var grid: GridContainer = _part_grids[slot]
	for old: Node in grid.get_children():
		grid.remove_child(old)
		old.queue_free()  # may be the button whose press got us here
	for part: String in parts:
		var part_cell: LoadoutCell = LoadoutCell.new()
		part_cell.custom_minimum_size = PART_CELL
		part_cell.show_item(LoadoutCell.part_icon(part), part)
		part_cell.highlighted = part == fitted
		part_cell.payload = {"slot": slot, "part": part}
		part_cell.pressed.connect(toggle_part.bind(slot, part))
		grid.add_child(part_cell)
		UiSounds.wire(part_cell)


func _on_slot_pressed(slot: String) -> void:
	if selection[slot] != "":
		toggle_part(slot, selection[slot])


func _slot_accepts(payload: Dictionary, slot: String) -> bool:
	return payload.get("slot", "") == slot


func _on_slot_dropped(payload: Dictionary, slot: String) -> void:
	if selection[slot] != payload["part"]:
		toggle_part(slot, payload["part"])


# --- Layout ------------------------------------------------------------------------------------------------

func _build_content() -> void:
	_build_guns(_panel())
	_build_selected(_panel())
	select_gun(Loadout.GUNS.keys()[0])


func _build_guns(box: VBoxContainer) -> void:
	_label(box, "WEAPONS", &"HeaderLabel")
	var types: Dictionary = {}
	for id: String in Loadout.GUNS:
		types[id] = Loadout.data_of(id).weaponType
	var groups: Dictionary = LoadoutScreenRules.grouped(types)
	for type: String in groups:
		_label(box, LoadoutScreenRules.TYPE_TITLES.get(type, type.to_upper()), &"MutedLabel")
		var grid: GridContainer = _grid(box, COLUMNS)
		for id: String in groups[type]:
			var cell: LoadoutCell = LoadoutCell.new()
			cell.custom_minimum_size = GUN_CELL
			cell.show_item(Loadout.data_of(id).icon, Loadout.GUNS[id]["name"])
			cell.pressed.connect(select_gun.bind(id))
			grid.add_child(cell)
			_gun_cells[id] = cell


func _build_selected(box: VBoxContainer) -> void:
	_name = _label(box, "", &"HeaderLabel")
	_picture = _gun_picture(box)
	_stats = _label(box, "", &"SmallLabel")
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var slots: HBoxContainer = HBoxContainer.new()
	slots.add_theme_constant_override("separation", GAP)
	box.add_child(slots)
	for slot: String in LoadoutScreenRules.SLOTS:
		var cell: LoadoutCell = LoadoutCell.new()
		cell.custom_minimum_size = SLOT_CELL
		cell.pressed.connect(_on_slot_pressed.bind(slot))
		cell.accepts = _slot_accepts.bind(slot)
		cell.dropped = _on_slot_dropped.bind(slot)
		slots.add_child(cell)
		_slot_cells[slot] = cell
	for slot: String in LoadoutScreenRules.SLOTS:
		var part_box: VBoxContainer = VBoxContainer.new()
		part_box.add_theme_constant_override("separation", GAP)
		box.add_child(part_box)
		_label(part_box, slot.to_upper() + "S", &"MutedLabel")
		_part_boxes[slot] = part_box
		_part_grids[slot] = _grid(part_box, COLUMNS)
	_spacer(box)
	_equip_button = GlassButton.new()
	_equip_button.title = "Equip"
	_equip_button.subtitle = "Full kit, replaces the ammo you carry. Tab or Esc: no change"
	_equip_button.highlighted = true
	_equip_button.focus_mode = Control.FOCUS_NONE
	_equip_button.custom_minimum_size = Vector2(0, 80)
	_equip_button.pressed.connect(equip_selected)
	box.add_child(_equip_button)
