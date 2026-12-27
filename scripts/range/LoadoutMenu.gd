class_name LoadoutMenu
extends CanvasLayer
# LOADOUT SCREEN, inventory style. Tab (the `inventory` action) opens it; Tab or Esc closes it.
# Left: every gun of Loadout.GUNS as a picture cell, grouped by type. Right: the selected gun, its optic, muzzle
# and laser slots, and the attachments it takes. Click or drag to choose; EQUIP calls Loadout.equip() and closes.
# The game is not paused. While open: GameData.freeze = true (the rig, player and mouse look stop) and
# isFiring/isAiming are cleared. Closing restores the freeze value from before open() (_was_frozen).
# The mouse must go through Platform: setting Input.mouse_mode directly looks like a lost capture to it, and
# Game answers a lost capture with the pause menu.
# Points to: scripts/range/Loadout.gd (the `loadout` export), game/ui/loadout/, scenes/loadout_menu.tscn.

const MARGIN := 67
const GUN_CELL := Vector2(140, 78)
const PART_CELL := Vector2(120, 78)
const SLOT_CELL := Vector2(248, 96)
const COLUMNS := 6
const GAP := 8

@export var loadout: Loadout
var gd: GameData = preload("res://resources/GameData.tres")
var selected_gun: String = ""
var selection: Dictionary = LoadoutScreenRules.empty_selection()

var _was_frozen: bool = false  # freeze value before open(); closing restores it
var _root: Control
var _gun_cells: Dictionary = {}  # gun id -> LoadoutCell
var _slot_cells: Dictionary = {}  # slot name -> LoadoutCell
var _part_boxes: Dictionary = {}  # slot name -> VBoxContainer (heading + grid)
var _part_grids: Dictionary = {}  # slot name -> GridContainer
var _picture: TextureRect
var _name: Label
var _stats: Label
var _equip_button: GlassButton


func _ready() -> void:
	layer = 5  # above the HUD, below the pause menu (10) and the death screen (11)
	_build()
	_root.hide()
	UiSounds.wire(self)
	select_gun(Loadout.GUNS.keys()[0])
	# Resuming from the pause menu (alt-tab with this screen open) captures the mouse: no cursor, so no screen.
	Platform.mouse_captured.connect(_hide_screen)
	EventBus.player_died.connect(_hide_screen)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if is_open():
		return
	if loadout != null and Loadout.GUNS.has(loadout.current_gun):
		selection = {
			"optic": loadout.current_optic, "muzzle": loadout.current_muzzle, "laser": loadout.current_laser,
		}
		select_gun(loadout.current_gun)
	_root.show()
	_was_frozen = gd.freeze
	gd.freeze = true
	gd.isFiring = false
	gd.isAiming = false
	Platform.release_mouse()


func close() -> void:
	if not is_open():
		return
	_hide_screen()
	Platform.capture_mouse()


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func select_gun(id: String) -> void:
	selected_gun = id
	selection = LoadoutScreenRules.carried_over(Loadout.GUNS[id], selection)
	_refresh()


func toggle_part(slot: String, part: String) -> void:
	selection = LoadoutScreenRules.toggled(Loadout.GUNS[selected_gun], selection, slot, part)
	_refresh()


func equip_selected() -> void:
	loadout.equip(selected_gun, selection["optic"], selection["muzzle"], selection["laser"], true)
	close()


# Closes without asking for the mouse: on death and on resume somebody else owns it.
func _hide_screen() -> void:
	if not is_open():
		return
	_root.hide()
	gd.freeze = _was_frozen


func _unhandled_input(e: InputEvent) -> void:
	if not is_open() and e.is_action_pressed(&"inventory"):
		open()
		get_viewport().set_input_as_handled()


# While open, take the keys before the controls (Tab moves focus) and before Game (Esc pauses).
func _input(e: InputEvent) -> void:
	if is_open() and (e.is_action_pressed(&"inventory") or e.is_action_pressed(&"pause")):
		close()
		get_viewport().set_input_as_handled()


# --- Content -----------------------------------------------------------------------------------------------

func _refresh() -> void:
	var gun: Dictionary = Loadout.GUNS[selected_gun]
	var data: WeaponData = _gun_data(selected_gun)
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
		cell.show_item(_part_icon(fitted), fitted)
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
		part_cell.show_item(_part_icon(part), part)
		part_cell.highlighted = part == fitted
		part_cell.payload = {"slot": slot, "part": part}
		part_cell.pressed.connect(toggle_part.bind(slot, part))
		grid.add_child(part_cell)
		UiSounds.wire(part_cell)


func _gun_data(id: String) -> WeaponData:
	return load(Loadout.GUNS[id]["data"]) as WeaponData


func _part_icon(part: String) -> Texture2D:
	return (load("res://attachments/%s/%s.tres" % [part.to_lower(), part]) as ItemData).icon


func _on_slot_pressed(slot: String) -> void:
	if selection[slot] != "":
		toggle_part(slot, selection[slot])


func _slot_accepts(payload: Dictionary, slot: String) -> bool:
	return payload.get("slot", "") == slot


func _on_slot_dropped(payload: Dictionary, slot: String) -> void:
	if selection[slot] != payload["part"]:
		toggle_part(slot, payload["part"])


# --- Layout ------------------------------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.35)
	_root.add_child(dim)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	_root.add_child(margin)
	var panels: HBoxContainer = HBoxContainer.new()
	panels.add_theme_constant_override("separation", 24)
	panels.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(panels)
	_build_guns(_panel(panels))
	_build_selected(_panel(panels))


func _panel(parent: Control) -> VBoxContainer:
	var glass: GlassPanel = GlassPanel.new()
	parent.add_child(glass)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", GAP)
	glass.add_child(box)
	return box


func _build_guns(box: VBoxContainer) -> void:
	_label(box, "WEAPONS", &"HeaderLabel")
	var types: Dictionary = {}
	for id: String in Loadout.GUNS:
		types[id] = _gun_data(id).weaponType
	var groups: Dictionary = LoadoutScreenRules.grouped(types)
	for type: String in groups:
		_label(box, LoadoutScreenRules.TYPE_TITLES.get(type, type.to_upper()), &"MutedLabel")
		var grid: GridContainer = _grid(box)
		for id: String in groups[type]:
			var cell: LoadoutCell = LoadoutCell.new()
			cell.custom_minimum_size = GUN_CELL
			cell.show_item(_gun_data(id).icon, Loadout.GUNS[id]["name"])
			cell.pressed.connect(select_gun.bind(id))
			grid.add_child(cell)
			_gun_cells[id] = cell


func _build_selected(box: VBoxContainer) -> void:
	_name = _label(box, "", &"HeaderLabel")
	_picture = TextureRect.new()
	_picture.custom_minimum_size = Vector2(0, 160)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.self_modulate = LoadoutCell.PICTURE_TINT
	box.add_child(_picture)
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
		_part_grids[slot] = _grid(part_box)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	_equip_button = GlassButton.new()
	_equip_button.title = "Equip"
	_equip_button.subtitle = "Keeps your remaining ammo. Tab or Esc closes without changes"
	_equip_button.highlighted = true
	_equip_button.focus_mode = Control.FOCUS_NONE
	_equip_button.custom_minimum_size = Vector2(0, 80)
	_equip_button.pressed.connect(equip_selected)
	box.add_child(_equip_button)


func _grid(parent: Control) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	parent.add_child(grid)
	return grid


func _label(parent: Control, text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = variation
	parent.add_child(label)
	return label
