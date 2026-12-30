class_name GlassScreen
extends CanvasLayer
## A full-screen window opened while the game keeps running (inventory, weapon rack): glass panels side by side.
## While open: GameData.freeze is true (the rig, player and mouse look stop); closing puts back the value from before.
## Tab or Esc closes it. The mouse must go through Platform: setting Input.mouse_mode directly looks like a lost
## capture to it, and Game answers a lost capture with the pause menu.
## A screen fills in _build_content(), and may use _on_open() and _on_close().

const MARGIN: int = 67
const GAP: int = 8

var gd: GameData = preload("res://resources/GameData.tres")

var _was_frozen: bool = false
var _root: Control
var _panels: HBoxContainer


func _ready() -> void:
	layer = 5  # above the HUD, below the pause menu (10) and the death screen (11)
	_build_frame()
	_build_content()
	_root.hide()
	UiSounds.wire(self)
	# Resuming from the pause menu (alt-tab with this screen open) captures the mouse: no cursor, so no screen.
	Platform.mouse_captured.connect(_hide_screen)
	EventBus.player_died.connect(_hide_screen)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if is_open():
		return
	_on_open()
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


func _build_content() -> void:
	pass


func _on_open() -> void:
	pass


func _on_close() -> void:
	pass


# Closes without asking for the mouse: on death and on resume somebody else owns it.
func _hide_screen() -> void:
	if not is_open():
		return
	_root.hide()
	gd.freeze = _was_frozen
	_on_close()


# While open, take the keys before the controls (Tab moves focus) and before Game (Esc pauses).
func _input(e: InputEvent) -> void:
	if is_open() and (e.is_action_pressed(&"inventory") or e.is_action_pressed(&"pause")):
		close()
		get_viewport().set_input_as_handled()


func _build_frame() -> void:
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
	_panels = HBoxContainer.new()
	_panels.add_theme_constant_override("separation", 24)
	_panels.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(_panels)


func _panel() -> VBoxContainer:
	var glass: GlassPanel = GlassPanel.new()
	_panels.add_child(glass)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", GAP)
	glass.add_child(box)
	return box


func _grid(parent: Control, columns: int) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = columns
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


## The big picture of a gun.
func _gun_picture(parent: Control) -> TextureRect:
	var picture: TextureRect = TextureRect.new()
	picture.custom_minimum_size = Vector2(0, 160)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.self_modulate = LoadoutCell.PICTURE_TINT
	parent.add_child(picture)
	return picture


func _spacer(parent: Control) -> void:
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(spacer)
