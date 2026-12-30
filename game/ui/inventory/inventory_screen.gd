class_name InventoryScreen
extends GlassScreen
## The Tab screen. Left: the gun in hand with its attachments and magazine. Right: the spare magazines and the loose
## bullets by calibre. Click a magazine, then fill it, empty it, put it into the gun or drop it; dragging one onto the
## gun's magazine also puts it in. Filling and emptying take time and stop when the screen closes or the player is hit.
## Shows the supply of the rig in hand (WeaponRig.supply) and keeps no ammunition of its own. What is allowed:
## InventoryRules. Guns and attachments are changed at the weapon rack.

const COLUMNS: int = 4
const CELL: Vector2 = Vector2(208, 116)
const PART_CELL: Vector2 = Vector2(232, 96)
const DIMMED: float = 0.4

var loadout: Loadout
var selected: Magazine

var _work: MagazineWork
var _name: Label
var _picture: TextureRect
var _stats: Label
var _part_cells: Dictionary[String, LoadoutCell] = {}
var _gun_heading: Label
var _gun_cell: MagazineCell
var _chamber: Label
var _slots_heading: Label
var _cells: Array[MagazineCell] = []
var _bullet_counts: Dictionary[String, Label] = {}
var _load_button: GlassButton
var _fill_button: GlassButton
var _empty_button: GlassButton
var _drop_button: GlassButton


func _ready() -> void:
	super()
	EventBus.damage_applied.connect(_on_damage_applied)


func _unhandled_input(e: InputEvent) -> void:
	if not is_open() and not gd.freeze and e.is_action_pressed(&"inventory"):
		open()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _work == null:
		return
	if _work.advance(delta) > 0:
		Audio.play_ui(&"round_load")
		if _work.is_done():
			_work = null
		_refresh()


func select(magazine: Magazine) -> void:
	selected = magazine
	_refresh()


## Starts filling (or emptying) the selected magazine; the same action again stops it.
func toggle_work(filling: bool) -> void:
	if _is_working(filling):
		_work = null
	elif selected != null:
		_work = MagazineWork.start(_supply(), selected, filling)
		if _work.is_done():
			_work = null
	_refresh()


## Closes the screen, so the reload can be seen.
func load_into_gun(magazine: Magazine) -> void:
	if magazine == null or _load_hint(magazine) != "":
		return
	close()
	loadout.current_rig.LoadMagazine(magazine)


func drop_selected() -> void:
	if selected == null:
		return
	if _work != null and _work.magazine == selected:
		_work = null
	_supply().drop(selected)
	selected = null
	_refresh()


func _on_open() -> void:
	selected = null
	_refresh()


func _on_close() -> void:
	_work = null


func _on_damage_applied(target: Node, _info: DamageInfo, _killed: bool) -> void:
	if _work != null and target.is_in_group(&"player"):
		_work = null
		_refresh()


func _supply() -> CarriedAmmo:
	return loadout.current_rig.supply


func _is_working(filling: bool) -> bool:
	return _work != null and _work.magazine == selected and _work.filling == filling


func _load_hint(magazine: Magazine) -> String:
	return InventoryRules.load_hint(magazine, loadout.current_rig.data, loadout.current_rig.CanLoadMagazine())


# --- Content -----------------------------------------------------------------------------------------------

func _refresh() -> void:
	_refresh_gun()
	_refresh_magazines()
	_refresh_buttons()


func _refresh_gun() -> void:
	var rig: WeaponRig = loadout.current_rig
	_name.text = String(Loadout.GUNS[loadout.current_gun]["name"]).to_upper()
	_picture.texture = rig.data.icon
	_stats.text = "%s   |   %s" % [rig.data.weaponAction.to_upper(), rig.data.caliber]
	var parts: Dictionary = {
		"optic": loadout.current_optic, "muzzle": loadout.current_muzzle, "laser": loadout.current_laser,
	}
	for slot: String in _part_cells:
		var part: String = parts[slot]
		if part != "":
			_part_cells[slot].show_item(LoadoutCell.part_icon(part), part)
		else:
			_part_cells[slot].show_item(null, "%s: EMPTY" % slot.to_upper())
	_gun_heading.text = "LOADS SINGLE ROUNDS" if rig.IsManual() else "MAGAZINE IN THE GUN"
	_gun_cell.show_rounds(rig.slotData.amount, rig.Capacity(), rig.data.caliber)
	_chamber.text = "Round in the chamber" if rig.slotData.chamber else "Chamber empty"


func _refresh_magazines() -> void:
	var supply: CarriedAmmo = _supply()
	var gun: WeaponData = loadout.current_rig.data
	_slots_heading.text = "MAGAZINES   %d / %d" % [supply.magazines.size(), _cells.size()]
	for i: int in _cells.size():
		var cell: MagazineCell = _cells[i]
		var magazine: Magazine = supply.magazines[i] if i < supply.magazines.size() else null
		cell.disabled = magazine == null
		cell.highlighted = magazine != null and magazine == selected
		cell.payload = {"magazine": magazine} if magazine != null else {}
		cell.modulate.a = 1.0 if magazine != null and magazine.fits(gun) else DIMMED
		if magazine != null:
			cell.show_rounds(magazine.rounds, magazine.capacity, InventoryRules.guns_for(magazine.family))
		else:
			cell.show_nothing("")
	for caliber: String in _bullet_counts:
		var count: int = supply.bullets_of(caliber)
		_bullet_counts[caliber].text = str(count)
		(_bullet_counts[caliber].get_parent() as Control).modulate.a = 1.0 if count > 0 or caliber == gun.caliber else DIMMED


func _refresh_buttons() -> void:
	var none: String = "Pick a magazine first"
	var move_s: float = CarriedAmmo.SETTINGS.bullet_move_s
	_offer(_load_button, "Put into the gun", none if selected == null else _load_hint(selected), "Reloads with this one")
	_offer(_fill_button, "Stop filling" if _is_working(true) else "Fill",
		none if selected == null else InventoryRules.fill_hint(_supply(), selected), "%.1f s per bullet" % move_s)
	_offer(_empty_button, "Stop emptying" if _is_working(false) else "Empty",
		none if selected == null else InventoryRules.empty_hint(_supply(), selected), "%.1f s per bullet" % move_s)
	_offer(_drop_button, "Drop", none if selected == null else "", "Gone for good, with its rounds")


# A button that cannot be used says why.
func _offer(button: GlassButton, title: String, why_not: String, hint: String) -> void:
	button.title = title
	button.subtitle = why_not if why_not != "" else hint
	button.disabled = why_not != ""
	button.modulate.a = DIMMED if button.disabled else 1.0


func _on_cell_pressed(index: int) -> void:
	if index < _supply().magazines.size():
		select(_supply().magazines[index])


func _gun_accepts(payload: Dictionary) -> bool:
	return payload.get("magazine") is Magazine and _load_hint(payload["magazine"]) == ""


func _on_dropped_on_gun(payload: Dictionary) -> void:
	load_into_gun(payload["magazine"])


# --- Layout ------------------------------------------------------------------------------------------------

func _build_content() -> void:
	_build_gun(_panel())
	_build_supply(_panel())


func _build_gun(box: VBoxContainer) -> void:
	_name = _label(box, "", &"HeaderLabel")
	_picture = _gun_picture(box)
	_stats = _label(box, "", &"SmallLabel")
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(box, "ATTACHMENTS", &"MutedLabel")
	var parts: GridContainer = _grid(box, LoadoutScreenRules.SLOTS.size())
	for slot: String in LoadoutScreenRules.SLOTS:
		var cell: LoadoutCell = LoadoutCell.new()
		cell.custom_minimum_size = PART_CELL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE  # shown only
		parts.add_child(cell)
		_part_cells[slot] = cell
	_gun_heading = _label(box, "", &"MutedLabel")
	_gun_cell = MagazineCell.new()
	_gun_cell.custom_minimum_size = CELL
	_gun_cell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_gun_cell.accepts = _gun_accepts
	_gun_cell.dropped = _on_dropped_on_gun
	box.add_child(_gun_cell)
	_chamber = _label(box, "", &"SmallLabel")
	_spacer(box)
	_label(box, "Guns and attachments are changed at the weapon rack.", &"SmallLabel")


func _build_supply(box: VBoxContainer) -> void:
	_slots_heading = _label(box, "", &"HeaderLabel")
	var grid: GridContainer = _grid(box, COLUMNS)
	for i: int in CarriedAmmo.SETTINGS.magazine_slots:
		var cell: MagazineCell = MagazineCell.new()
		cell.custom_minimum_size = CELL
		cell.pressed.connect(_on_cell_pressed.bind(i))
		grid.add_child(cell)
		_cells.append(cell)
	var buttons: GridContainer = _grid(box, 2)
	_load_button = _button(buttons, func() -> void: load_into_gun(selected))
	_fill_button = _button(buttons, toggle_work.bind(true))
	_drop_button = _button(buttons, drop_selected)
	_empty_button = _button(buttons, toggle_work.bind(false))
	_label(box, "LOOSE BULLETS", &"HeaderLabel")
	var bullets: GridContainer = _grid(box, COLUMNS)
	for caliber: String in InventoryRules.calibers():
		var entry: VBoxContainer = VBoxContainer.new()
		entry.custom_minimum_size = Vector2(CELL.x, 0)
		bullets.add_child(entry)
		_label(entry, caliber, &"SmallLabel")
		_bullet_counts[caliber] = _label(entry, "0", &"HeaderLabel")
	_spacer(box)
	_label(box, "Tab or Esc closes. The game keeps running.", &"SmallLabel")


func _button(parent: Control, action: Callable) -> GlassButton:
	var button: GlassButton = GlassButton.new()
	button.focus_mode = Control.FOCUS_NONE
	button.inset_left = 20.0
	button.custom_minimum_size = Vector2(0, 76)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button
