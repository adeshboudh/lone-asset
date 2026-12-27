class_name MinHud
extends CanvasLayer
## The in-game HUD. Reads the equipped rig's SlotData and spare counters, the shared HP pool, the Mission objectives
## and every guard's suspicion each frame, and changes none of them.
## Corners: objective top left, health and stance bottom left, rounds and spare magazines bottom right.
## The plus-shaped crosshair covers where a shot can land: it opens with recoil, turning and running.
## Around the screen centre: an arc toward each guard that has noticed something ("?" noticing or searching, "!" has
## seen the player), and further out a red arc toward whoever just hit the player.
## Decisions are in HudRules, numbers in data/ui/hud.tres.

const SETTINGS: HudSettings = preload("res://data/ui/hud.tres")
const PALETTE: UiPalette = preload("res://data/ui/palette.tres")
const FONT_BOLD: Font = preload("res://content/ui/fonts/Rajdhani-Bold.ttf")
const MARGIN: int = 67
## The layer of every gun rig that moves the gun with breathing and tired arms (scripts/rig/Noise.gd).
const DRIFT_LAYER: NodePath = ^"Handling/Sway/Noise"
const PIP_SIZE: Vector2 = Vector2(12.0, 30.0)
## More spare magazines than this are written as a number.
const MAX_PIPS: int = 8
const DANGER_TEXT: Color = Color("ff6a5c")
const BANNER_COLOR: Color = Color("a92a23")

var _core: PlayerCore
var _interactor: Interactor
var _game_data: Resource = preload("res://resources/GameData.tres")

var _objective: Label
var _optional: Label
var _health: Label
var _health_bar: ProgressBar
var _stance: Label
var _rounds: Label
var _pips: Control
var _spare_count: Label
var _weapon: Label
var _banner: PanelContainer
var _ammo_prompt: Label
var _prompt: Label
var _hold_bar: ProgressBar
var _hint: Label
var _vignette: TextureRect
var _overlay: Control

var _spare: int = 0
## How full each spare magazine is (0-1), fullest first.
var _spare_fill: Array[float] = []
## Most spare magazines seen with the gun in hand, so used ones stay visible as empty outlines.
var _spare_max: int = 0
var _spare_rig: WeaponRig
## One per guard that shows an arc: {"alert": HudRules.Alert, "angle": screen angle, "fill": 0-1}.
var _alerts: Array[Dictionary] = []
var _marker_target: Node3D
var _cross_gap: float = 0.0
var _hit_marker_remaining: float = 0.0
var _hit_marker_killed: bool = false
## 1 right after being hurt, fading to 0.
var _hurt_flash: float = 0.0
## Recent hits on the player: {"position": where the shooter stood, "age": seconds}.
var _hits_taken: Array[Dictionary] = []
var _hint_remaining: float = SETTINGS.hint_time_s


func _ready() -> void:
	layer = 1
	var root: Control = _full_rect(Control.new())
	add_child(root)
	_vignette = _full_rect(TextureRect.new()) as TextureRect
	_vignette.texture = _vignette_texture()
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.modulate.a = 0.0
	root.add_child(_vignette)
	_overlay = _full_rect(Control.new())
	_overlay.draw.connect(_draw_overlay)
	root.add_child(_overlay)
	var corners: MarginContainer = _full_rect(MarginContainer.new()) as MarginContainer
	for side: String in ["left", "top", "right", "bottom"]:
		corners.add_theme_constant_override("margin_" + side, MARGIN)
	root.add_child(corners)
	_build_objective(corners)
	_build_health(corners)
	_build_ammo(corners)
	_build_banner(root)
	_build_prompts(root)
	EventBus.damage_applied.connect(_on_damage_applied)


func bind(core: PlayerCore, interactor: Interactor = null) -> void:
	_core = core
	_interactor = interactor


func _process(delta: float) -> void:
	if _core == null or not is_instance_valid(_core):
		return
	_update_ammo()
	_update_health()
	_update_objective()
	_update_alerts()
	_update_crosshair(delta)
	_prompt.text = prompt_text()
	_hold_bar.visible = _interactor != null and _interactor.hold_progress > 0.0
	_hold_bar.value = _interactor.hold_progress if _interactor != null else 0.0
	_hint_remaining = maxf(_hint_remaining - delta, 0.0)
	_hint.modulate.a = clampf(_hint_remaining, 0.0, 1.0)
	_hit_marker_remaining = maxf(_hit_marker_remaining - delta, 0.0)
	_hurt_flash = maxf(_hurt_flash - SETTINGS.hurt_fade_per_s * delta, 0.0)
	_vignette.modulate.a = maxf(_hurt_flash, 0.45 if is_spotted() else 0.0)
	for hit: Dictionary in _hits_taken:
		hit["age"] += delta
	_hits_taken = _hits_taken.filter(func(hit: Dictionary) -> bool: return hit["age"] < SETTINGS.hurt_arc_time_s)
	_overlay.queue_redraw()


# --- What the HUD says --------------------------------------------------------------------------------

## "[F]  Open" for what the player is looking at, "Hold [F]  Download data" for a timed use.
func prompt_text() -> String:
	if _interactor == null or not is_instance_valid(_interactor.focus):
		return ""
	var focus: Interactable = _interactor.focus
	return "%s[%s]  %s" % ["Hold " if focus.definition.hold_duration > 0.0 else "", _key_name(Interactor.USE_ACTION),
		focus.prompt_text]


## Rounds in the magazine.
func ammo_text() -> String:
	var rig: WeaponRig = _rig()
	return "--" if rig == null or rig.slotData == null else str(rig.slotData.amount)


func weapon_text() -> String:
	var rig: WeaponRig = _rig()
	if rig == null or rig.slotData == null or rig.data == null:
		return ""
	return HudRules.weapon_line(rig.data.name, rig.data.weaponAction, rig.slotData.mode, rig.slotData.chamber,
		rig.slotData.condition, SETTINGS.worn_condition)


## What to do about the gun now: a jam, a low magazine. WeaponRig is the only writer of the GameData reload flags.
func ammo_prompt_text() -> String:
	var rig: WeaponRig = _rig()
	if rig == null or rig.slotData == null or rig.data == null:
		return ""
	if bool(_game_data.get("isReloading")) or bool(_game_data.get("isInserting")) or bool(_game_data.get("isClearing")):
		return ""
	var manual: bool = rig.IsManual()
	# Only a spare magazine with more rounds than the one in the gun is worth a reload.
	var useful: int = rig.reserveAmmo if manual else maxi(AmmoRules.best_spare(rig.magazines) - rig.slotData.amount, 0)
	match HudRules.ammo_notice(rig.slotData.amount, rig.Capacity(), useful,
			rig.slotData.state == "Jammed", SETTINGS.low_ammo_fraction):
		HudRules.AmmoNotice.JAMMED:
			return "[%s]  Clear the jam" % _key_name(&"reload")
		HudRules.AmmoNotice.RELOAD:
			return ("[%s]  Load rounds" if manual else "[%s]  Reload") % _key_name(&"reload")
		HudRules.AmmoNotice.LAST_MAGAZINE:
			return "Last rounds" if manual else "Last magazine"
		HudRules.AmmoNotice.NO_MAGAZINES:
			return "Out of ammo"
	return ""


## The shared pool (HealthComponent when present, GameData mirror else).
func health_value() -> float:
	if _core != null and is_instance_valid(_core):
		var controller: Controller = _core.controller
		if controller != null and controller.health != null:
			return controller.health.health
	return float(_game_data.get("health"))


func is_spotted() -> bool:
	return _alerts.any(func(alert: Dictionary) -> bool: return alert["alert"] == HudRules.Alert.SPOTTED)


# --- Updates ------------------------------------------------------------------------------------------

func _update_ammo() -> void:
	_rounds.text = ammo_text()
	_weapon.text = weapon_text()
	_ammo_prompt.text = ammo_prompt_text()
	var rig: WeaponRig = _rig()
	if rig == null or rig.data == null:
		_spare = 0
		_spare_max = 0
		_spare_count.text = ""
	else:
		var manual: bool = rig.IsManual()
		if rig != _spare_rig:
			_spare_max = 0
		_spare = 0 if manual else rig.reserveMagazines
		_spare_fill.clear()
		if not manual:
			for rounds: int in rig.magazines:
				_spare_fill.append(clampf(float(rounds) / rig.Capacity(), 0.0, 1.0))
			_spare_fill.sort()
			_spare_fill.reverse()
		_spare_max = maxi(_spare_max, _spare)
		_spare_count.text = "+%d" % rig.reserveAmmo if manual else ("+%d" % _spare if _spare_max > MAX_PIPS else "")
	_spare_rig = rig
	_pips.visible = _spare_max > 0 and _spare_max <= MAX_PIPS
	_pips.custom_minimum_size = Vector2(_spare_max * (PIP_SIZE.x + 6.0), PIP_SIZE.y)
	_pips.queue_redraw()


## Bullets fly straight out of the barrel, so the cross covers where the barrel can point: the slow drift of the gun
## (steady for each way of moving, so the cross does not pulse), plus recoil and turning as they happen.
## Not counted: the muzzle sits beside the eye, so within a few metres shots land a little further off.
func _update_crosshair(delta: float) -> void:
	var camera: Camera3D = _core.get_camera()
	var rig: WeaponRig = _rig()
	if camera == null or rig == null or rig.raycast == null:
		_cross_gap = HudRules.crosshair_gap(_cross_gap, 0.0, SETTINGS, delta)
		return
	var ray: RayCast3D = rig.raycast
	var drift: Node3D = rig.get_node(DRIFT_LAYER)
	var turn: float = (drift.get_parent() as Node3D).global_basis.z.angle_to(-camera.global_basis.z)
	var kick: float = drift.global_basis.z.angle_to((ray.get_parent() as Node3D).global_basis.z)
	var off: float = float(drift.get("finalAmplitude")) * SETTINGS.cross_drift_reach + turn + kick
	if rig.data != null and rig.data.weaponType == "Shotgun":
		off += deg_to_rad(WeaponRig.PELLET_SPREAD_DEG)
	_cross_gap = HudRules.crosshair_gap(_cross_gap,
		HudRules.angle_to_pixels(off, deg_to_rad(camera.fov), _overlay.size.y), SETTINGS, delta)


func _update_health() -> void:
	var health: float = health_value()
	_health.text = str(ceili(health))
	_health_bar.value = health
	_health_bar.modulate = DANGER_TEXT if health <= SETTINGS.low_health else PALETTE.text
	_stance.text = "Crouched" if bool(_game_data.get("isCrouching")) else "Standing"


func _update_objective() -> void:
	var state: MissionState = Mission.state
	var objective: ObjectiveDefinition = HudRules.current_objective(state)
	_objective.text = objective.text if objective != null else ""
	(_objective.get_parent() as Control).visible = objective != null
	_optional.text = HudRules.optional_text(state)
	_marker_target = _find_target(objective.target_id) if objective != null else null


func _update_alerts() -> void:
	_alerts.clear()
	var camera: Camera3D = _core.get_camera()
	for node: Node in get_tree().get_nodes_in_group(&"guards"):
		var guard: Guard = node as Guard
		if guard == null or camera == null:
			continue
		var alert: HudRules.Alert = HudRules.alert_of(guard.brain.current_name, guard.has_contact(),
			guard.suspicion.value, SETTINGS.min_suspicion)
		if alert == HudRules.Alert.NONE:
			continue
		_alerts.append({
			"alert": alert,
			"angle": HudRules.screen_angle(-camera.global_basis.z, guard.global_position - camera.global_position),
			"fill": 1.0 if alert == HudRules.Alert.SPOTTED else guard.suspicion.value / SuspicionRules.MAX_SUSPICION,
		})
	# The most serious is drawn last, on top.
	_alerts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["alert"] < b["alert"])
	_banner.visible = is_spotted()


func _on_damage_applied(target: Node, info: DamageInfo, killed: bool) -> void:
	if _core == null or not is_instance_valid(_core):
		return
	if target == _core.controller:
		_hurt_flash = 1.0
		Audio.play_2d(&"impact_body")
		var shooter: Node3D = info.source as Node3D
		if shooter != null:
			_hits_taken.append({"position": shooter.global_position, "age": 0.0})
	elif info.source == _core.controller:
		# Pellets that land together make one click; a kill among them always shows.
		var fresh: bool = _hit_marker_remaining < SETTINGS.hit_marker_time_s
		_hit_marker_killed = killed or (_hit_marker_killed and not fresh)
		_hit_marker_remaining = SETTINGS.hit_marker_time_s
		if fresh:
			Audio.play_2d(&"hit_marker", &"SFX", 0.0, 0.8 if killed else 1.0)


# --- Drawing ------------------------------------------------------------------------------------------

func _draw_overlay() -> void:
	if _core == null or not is_instance_valid(_core):
		return
	var center: Vector2 = _overlay.size * 0.5
	var aiming: bool = bool(_game_data.get("isAiming"))
	if not aiming:
		_draw_crosshair(center)
	if _hit_marker_remaining > 0.0:
		var color: Color = DANGER_TEXT if _hit_marker_killed else Color.WHITE
		for diagonal: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var direction: Vector2 = diagonal.normalized()
			_overlay.draw_line(center + direction * 10.0, center + direction * 22.0, color, 3.0)
	var camera: Camera3D = _core.get_camera()
	if camera == null:
		return
	_draw_objective_marker(camera, SETTINGS.marker_aim_alpha if aiming else 1.0)
	for alert: Dictionary in _alerts:
		_draw_alert(center, alert)
	for hit: Dictionary in _hits_taken:
		var angle: float = HudRules.screen_angle(-camera.global_basis.z, (hit["position"] as Vector3) - camera.global_position)
		var fade: float = 1.0 - float(hit["age"]) / SETTINGS.hurt_arc_time_s
		_draw_ticks(center, SETTINGS.hurt_arc_radius, angle, SETTINGS.tick_length, 1.0, Color(1.0, 0.1, 0.1, fade))


func _draw_crosshair(center: Vector2) -> void:
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var from: Vector2 = center + direction * _cross_gap
		var to: Vector2 = from + direction * SETTINGS.cross_length
		_overlay.draw_line(from - direction, to + direction, Color(0.0, 0.0, 0.0, 0.5), SETTINGS.cross_width + 2.0)
		_overlay.draw_line(from, to, PALETTE.text, SETTINGS.cross_width)


func _draw_alert(center: Vector2, alert: Dictionary) -> void:
	var spotted: bool = alert["alert"] == HudRules.Alert.SPOTTED
	var color: Color = PALETTE.text
	if spotted:
		color = DANGER_TEXT
	elif alert["alert"] == HudRules.Alert.SEARCHING:
		color = PALETTE.warning
	var angle: float = alert["angle"]
	_draw_ticks(center, SETTINGS.arc_radius, angle, SETTINGS.tick_length_spotted if spotted else SETTINGS.tick_length,
		alert["fill"], color)
	_draw_text(center + Vector2.from_angle(angle) * (SETTINGS.arc_radius + 34.0), "!" if spotted else "?",
		44 if spotted else 34, color)


## An arc made of thin lines pointing outward, centred on `angle`, soft at both ends.
func _draw_ticks(center: Vector2, radius: float, angle: float, length: float, fill: float, color: Color) -> void:
	var half: float = deg_to_rad(SETTINGS.arc_half_angle_deg)
	var count: int = SETTINGS.tick_count
	for i: int in count:
		var direction: Vector2 = Vector2.from_angle(angle + lerpf(-half, half, i / maxf(count - 1, 1.0)))
		var from: Vector2 = center + direction * (radius - length * 0.5)
		var to: Vector2 = center + direction * (radius + length * 0.5)
		var fade: float = HudRules.tick_fade(i, count, SETTINGS.tick_end_alpha) * color.a
		var unlit: Color = Color(PALETTE.text, SETTINGS.tick_unlit_alpha * fade)
		var lit: Color = Color(color, SETTINGS.tick_alpha * fade)
		_overlay.draw_line(from, to, Color(0.0, 0.0, 0.0, 0.3 * fade), SETTINGS.tick_width + 2.0, true)
		_overlay.draw_line(from, to, unlit.lerp(lit, HudRules.tick_lit(i, count, fill)), SETTINGS.tick_width, true)


func _draw_objective_marker(camera: Camera3D, alpha: float) -> void:
	if not is_instance_valid(_marker_target):
		return
	var target: Vector3 = _marker_target.global_position + Vector3.UP * SETTINGS.marker_height_m
	var area: Rect2 = Rect2(Vector2(SETTINGS.marker_inset_x, SETTINGS.marker_inset_top), _overlay.size - Vector2(
		SETTINGS.marker_inset_x * 2.0, SETTINGS.marker_inset_top + SETTINGS.marker_inset_bottom))
	var at: Vector2 = HudRules.marker_point(camera.unproject_position(target), camera.is_position_behind(target), area)
	for layer_size: Array in [[14.0, Color(0.0, 0.0, 0.0, 0.6 * alpha)], [11.0, Color(PALETTE.accent, alpha)]]:
		var r: float = layer_size[0]
		_overlay.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r),
			at + Vector2(-r, 0)]), layer_size[1])
	_draw_text(at + Vector2(0.0, 32.0), "%d m" % roundi(camera.global_position.distance_to(target)), 24, Color(PALETTE.text, alpha))


## Outlined text centred on `at`.
func _draw_text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	var size: Vector2 = FONT_BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var origin: Vector2 = at + Vector2(-size.x * 0.5, FONT_BOLD.get_ascent(font_size) - size.y * 0.5)
	_overlay.draw_string_outline(FONT_BOLD, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0.0, 0.0, 0.0, 0.7 * color.a))
	_overlay.draw_string(FONT_BOLD, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_pips() -> void:
	for i: int in _spare_max:
		var box: Rect2 = Rect2(Vector2(i * (PIP_SIZE.x + 6.0), 0.0), PIP_SIZE)
		_pips.draw_rect(box, Color(0.0, 0.0, 0.0, 0.45))
		if i >= _spare or _spare_fill[i] < 1.0:
			_pips.draw_rect(box.grow(-1.0), Color(PALETTE.text, 0.7), false, 2.0)
		if i < _spare:
			# Filled from the bottom with the rounds left in that magazine.
			var height: float = maxf(PIP_SIZE.y * _spare_fill[i], 3.0)
			_pips.draw_rect(Rect2(box.position + Vector2(0.0, PIP_SIZE.y - height), Vector2(PIP_SIZE.x, height)), PALETTE.text)


# --- Internals ----------------------------------------------------------------------------------------

func _find_target(target_id: StringName) -> Node3D:
	for zone: TriggerZone in get_tree().get_nodes_in_group(TriggerZone.GROUP):
		if zone.trigger_id == target_id:
			return zone
	for terminal: Terminal in get_tree().get_nodes_in_group(&"terminals"):
		if terminal.terminal_id == target_id:
			return terminal
	return null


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


func _key_name(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return OS.get_keycode_string((event as InputEventKey).physical_keycode)
	return ""


# --- Building -----------------------------------------------------------------------------------------

func _build_objective(corners: MarginContainer) -> void:
	var box: VBoxContainer = _corner(corners, Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_BEGIN)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var square: ColorRect = ColorRect.new()
	square.color = PALETTE.accent
	square.custom_minimum_size = Vector2(12.0, 12.0)
	square.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(square)
	_objective = _label(row, 28, true)
	var indent: MarginContainer = MarginContainer.new()
	indent.add_theme_constant_override("margin_left", 26)
	box.add_child(indent)
	_optional = _label(indent, 24)


func _build_health(corners: MarginContainer) -> void:
	var box: VBoxContainer = _corner(corners, Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_END)
	box.custom_minimum_size.x = 300.0
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	_health = _label(row, 52, true)
	_stance = _label(row, 24)
	_stance.size_flags_vertical = Control.SIZE_SHRINK_END
	_health_bar = _bar(100.0)
	box.add_child(_health_bar)


func _build_ammo(corners: MarginContainer) -> void:
	var box: VBoxContainer = _corner(corners, Control.SIZE_SHRINK_END, Control.SIZE_SHRINK_END)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	_pips = Control.new()
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pips.draw.connect(_draw_pips)
	row.add_child(_pips)
	_spare_count = _label(row, 30, true)
	_spare_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rounds = _label(row, 72, true)
	_weapon = _label(box, 24)
	_weapon.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _build_banner(root: Control) -> void:
	_banner = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = BANNER_COLOR
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_banner.add_theme_stylebox_override("panel", style)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 150.0
	_banner.visible = false
	root.add_child(_banner)
	_label(_banner, 32, true).text = "!   Spotted. Break line of sight."


func _build_prompts(root: Control) -> void:
	_prompt = _centered(root, 0.62, 30)
	_hold_bar = _bar(1.0)
	_hold_bar.anchor_left = 0.5
	_hold_bar.anchor_right = 0.5
	_hold_bar.anchor_top = 0.67
	_hold_bar.anchor_bottom = 0.67
	_hold_bar.offset_left = -160.0
	_hold_bar.offset_right = 160.0
	_hold_bar.offset_bottom = 10.0
	_hold_bar.visible = false
	root.add_child(_hold_bar)
	_ammo_prompt = _centered(root, 0.72, 26)
	_hint = _centered(root, 0.88, 20)
	_hint.text = ControlsText.HINT


func _corner(corners: MarginContainer, horizontal: Control.SizeFlags, vertical: Control.SizeFlags) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = horizontal
	box.size_flags_vertical = vertical
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	corners.add_child(box)
	return box


func _label(parent: Control, font_size: int, bold: bool = false) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	if bold:
		label.add_theme_font_override("font", FONT_BOLD)
	label.add_theme_color_override("font_color", PALETTE.text)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.6))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


## Centred text at a fraction of the screen height.
func _centered(parent: Control, height: float, font_size: int) -> Label:
	var label: Label = _label(parent, font_size, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.anchor_right = 1.0
	label.anchor_top = height
	label.anchor_bottom = height
	return label


func _bar(max_value: float) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = max_value
	bar.step = 0.0
	bar.custom_minimum_size = Vector2(0.0, 6.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Array in [["background", Color(0.0, 0.0, 0.0, 0.5)], ["fill", Color.WHITE]]:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = part[1]
		bar.add_theme_stylebox_override(part[0], style)
	return bar


func _full_rect(control: Control) -> Control:
	control.set_anchors_preset(Control.PRESET_FULL_RECT)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return control


## Red at the screen edges, clear in the middle.
func _vignette_texture() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.55, 1.0])
	gradient.colors = PackedColorArray([Color(0.8, 0.1, 0.08, 0.0), Color(0.8, 0.1, 0.08, 0.6)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 1.0)
	return texture
