class_name MinHud
extends CanvasLayer
## Task 6 minimal HUD: read-only per-frame poll of the equipped rig's SlotData
## (ammo/chamber/mode/condition), the Task 4 shared HP pool, the Mission
## objective list and the guards-group suspicion bands. No inventory model
## behind it: there is no inventory UI, no magazine filling, no pouch screens.
## Objective text is owned by the Mission autoload (read-only here; mission and
## Game-flow internals belong to Task 7). Detection reuses the kept old-HUD
## source (guards group + suspicion bands), simplified to one top-band word.
## Produces the HUD contract Task 7 consumes (objective/death screens).

var _core: PlayerCore
var _game_data: Resource = preload("res://resources/GameData.tres")

var _ammo: Label
var _status: Label
var _health: Label
var _objective: Label
var _detection: Label


func _ready() -> void:
	layer = 1
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_objective = _make_label(root, Vector2(16.0, 16.0), HORIZONTAL_ALIGNMENT_LEFT, 22)
	_detection = _make_label(root, Vector2(-316.0, 16.0), HORIZONTAL_ALIGNMENT_RIGHT, 26)
	_detection.anchor_left = 1.0
	_detection.anchor_right = 1.0
	_detection.offset_right = -16.0
	_detection.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_health = _make_label(root, Vector2(16.0, -64.0), HORIZONTAL_ALIGNMENT_LEFT, 34)
	_health.anchor_top = 1.0
	_health.anchor_bottom = 1.0
	_health.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_status = _make_label(root, Vector2(-316.0, -104.0), HORIZONTAL_ALIGNMENT_RIGHT, 22)
	_status.anchor_left = 1.0
	_status.anchor_top = 1.0
	_status.anchor_right = 1.0
	_status.anchor_bottom = 1.0
	_status.offset_right = -16.0
	_status.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_status.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ammo = _make_label(root, Vector2(-316.0, -64.0), HORIZONTAL_ALIGNMENT_RIGHT, 40)
	_ammo.anchor_left = 1.0
	_ammo.anchor_top = 1.0
	_ammo.anchor_right = 1.0
	_ammo.anchor_bottom = 1.0
	_ammo.offset_right = -16.0
	_ammo.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ammo.grow_vertical = Control.GROW_DIRECTION_BEGIN


func bind(core: PlayerCore) -> void:
	_core = core


func _process(_delta: float) -> void:
	if _core == null or not is_instance_valid(_core):
		return
	_ammo.text = ammo_text()
	_status.text = status_text()
	_health.text = health_text()
	_objective.text = objective_text()
	_detection.text = detection_text()


## "29 / 30": rounds in the magazine over the data's magazine size.
func ammo_text() -> String:
	var rig: WeaponRig = _rig()
	if rig == null or rig.slotData == null or rig.data == null:
		return "-- / --"
	return "%d / %d" % [rig.slotData.amount, rig.data.magazineSize]


## Jam and reload states win over the mode/chamber/condition line.
## Source note: WeaponRig exposes no reload/clear member flags — it is the sole
## writer of the GameData isReloading/isClearing flags, so reading them here is
## the rig's flag by one hop, not a second source.
func status_text() -> String:
	var rig: WeaponRig = _rig()
	if rig == null or rig.slotData == null:
		return "--"
	var slot: SlotData = rig.slotData
	if slot.state == "Jammed":
		return "JAMMED - PRESS R"
	if bool(_game_data.get("isReloading")):
		return "RELOADING"
	if bool(_game_data.get("isClearing")):
		return "CLEARING"
	var mode_text: String = "AUTO" if slot.mode == 2 else "SEMI"
	var chamber_text: String = "CHAMBERED" if slot.chamber else "EMPTY"
	return "%s | %s | COND %d" % [mode_text, chamber_text, slot.condition]


## The Task 4 shared pool (HealthComponent when present, GameData mirror else).
func health_text() -> String:
	if _core != null and is_instance_valid(_core):
		var controller: Controller = _core.controller
		if controller != null and controller.health != null:
			return str(ceili(controller.health.health))
	return str(ceili(float(_game_data.get("health"))))


## Live objectives from the Mission autoload.
func objective_text() -> String:
	var mission: Node = get_node_or_null("/root/Mission")
	if mission == null:
		return ""
	var state: MissionState = mission.get("state") as MissionState
	if state == null:
		return ""
	return objective_text_for(state)


## Same list as the retired HUD: every non-inactive objective with its mark.
## Takes the state explicitly so tests need no global Mission side effects.
func objective_text_for(state: MissionState) -> String:
	var lines: PackedStringArray = []
	for objective: ObjectiveDefinition in state.definition.objectives:
		var status: MissionState.Status = state.status_of(objective.id)
		if status == MissionState.Status.INACTIVE:
			continue
		var mark: String = "[ ]"
		match status:
			MissionState.Status.COMPLETED:
				mark = "[x]"
			MissionState.Status.FAILED:
				mark = "[-]"
		lines.append("%s  %s%s" % [mark, objective.text, "  (optional)" if objective.optional else ""])
	return "\n".join(lines)


## Highest suspicion band across live guards.
func detection_text() -> String:
	var top: int = SuspicionRules.Band.NORMAL
	var tree: SceneTree = get_tree()
	if tree != null:
		for node: Node in tree.get_nodes_in_group(&"guards"):
			var guard: Guard = node as Guard
			if guard == null or guard.is_dead:
				continue
			top = maxi(top, guard.suspicion.band)
	return detection_text_for(top)


## Band word (pure mapping; Task 7 death screens reuse the same words).
func detection_text_for(band: int) -> String:
	match band:
		SuspicionRules.Band.CURIOUS:
			return "CURIOUS"
		SuspicionRules.Band.SUSPICIOUS:
			return "SUSPICIOUS"
		SuspicionRules.Band.SEARCHING:
			return "SEARCHING"
		SuspicionRules.Band.COMBAT:
			return "COMBAT"
	return "UNDETECTED"


func _rig() -> WeaponRig:
	if _core == null or not is_instance_valid(_core):
		return null
	var mount: Node3D = _core.get_mount()
	if mount == null:
		return null
	for child: Node in mount.get_children():
		var rig: WeaponRig = child as WeaponRig
		if rig != null:
			return rig
	return null


func _make_label(parent: Control, at: Vector2, align: HorizontalAlignment, font_size: int) -> Label:
	var label: Label = Label.new()
	label.position = at
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.9))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
