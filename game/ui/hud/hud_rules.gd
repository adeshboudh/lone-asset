class_name HudRules
extends RefCounted
## Pure rules of the in-game HUD: what a guard's arc says, which ammo notice is due, the objective lines and where
## the objective marker goes.

## How much a guard knows, least to most serious.
enum Alert { NONE, NOTICING, SEARCHING, SPOTTED }
enum AmmoNotice { NONE, RELOAD, LAST_MAGAZINE, NO_MAGAZINES, JAMMED }


## `has_contact`: the guard saw or was hurt by the player a moment ago (Guard.has_contact).
static func alert_of(state: StringName, has_contact: bool, suspicion: float, min_suspicion: float) -> Alert:
	if state == GuardState.DEAD:
		return Alert.NONE
	if state == GuardState.COMBAT and has_contact:
		return Alert.SPOTTED
	if state == GuardState.COMBAT or state == GuardState.SEARCH:
		return Alert.SEARCHING
	return Alert.NOTICING if suspicion >= min_suspicion else Alert.NONE


## Screen angle of something in the world: -PI/2 (up) is straight ahead, 0 is to the right.
static func screen_angle(forward: Vector3, to_target: Vector3) -> float:
	var flat_forward: Vector3 = Vector3(forward.x, 0.0, forward.z)
	var flat_target: Vector3 = Vector3(to_target.x, 0.0, to_target.z)
	return -PI * 0.5 - flat_forward.signed_angle_to(flat_target, Vector3.UP)


## Strength (0-1) of line `index` of `count` in an arc: full in the middle, easing to `end_alpha` at both ends.
static func tick_fade(index: int, count: int, end_alpha: float) -> float:
	return lerpf(1.0, end_alpha, smoothstep(0.0, 1.0, _tick_offset(index, count)))


## How lit (0-1) a line is. An arc fills from the middle to both ends, and the last line of the fill fades in.
static func tick_lit(index: int, count: int, fill: float) -> float:
	var half: float = (count - 1) * 0.5
	return clampf(fill * (half + 1.0) - _tick_offset(index, count) * half, 0.0, 1.0)


## Space between the screen centre and the lines of the crosshair when a shot can land `reach` pixels off the centre.
## Opens at once, eases shut.
static func crosshair_gap(gap: float, reach: float, settings: HudSettings, delta: float) -> float:
	var target: float = clampf(settings.cross_min_gap + reach, settings.cross_min_gap, settings.cross_max_gap)
	return maxf(target, lerpf(gap, target, 1.0 - exp(-settings.cross_close_rate * delta)))


## How far off the centre something `angle` away from the view direction is drawn, on a screen `height` pixels high.
static func angle_to_pixels(angle: float, fov: float, height: float) -> float:
	return tan(clampf(angle, 0.0, 1.5)) / tan(fov * 0.5) * height * 0.5


## 0 for the middle line, 1 for the two outermost.
static func _tick_offset(index: int, count: int) -> float:
	var half: float = (count - 1) * 0.5
	return absf(index - half) / half if half > 0.0 else 0.0


static func ammo_notice(rounds: int, capacity: int, spare: int, jammed: bool, low_fraction: float) -> AmmoNotice:
	if jammed:
		return AmmoNotice.JAMMED
	if rounds > floori(capacity * low_fraction):
		return AmmoNotice.NONE
	if spare > 0:
		return AmmoNotice.RELOAD
	return AmmoNotice.LAST_MAGAZINE if rounds > 0 else AmmoNotice.NO_MAGAZINES


## "M4A1, auto", then only what needs attention: an empty chamber, a worn gun.
static func weapon_line(weapon: String, action: String, mode: int, chambered: bool, condition: int, worn_at: int) -> String:
	var parts: PackedStringArray = [weapon]
	if action != "Manual":
		parts.append("auto" if mode == 2 else "semi")
	if not chambered:
		parts.append("chamber empty")
	if condition <= worn_at:
		parts.append("condition %d%%" % condition)
	return ", ".join(parts)


## The required objective to do now; null when there is none.
static func current_objective(state: MissionState) -> ObjectiveDefinition:
	for objective: ObjectiveDefinition in state.definition.objectives:
		if not objective.optional and state.status_of(objective.id) == MissionState.Status.ACTIVE:
			return objective
	return null


## One line per optional objective that has started: "Optional: stay out of combat", or that it failed or is done.
static func optional_text(state: MissionState) -> String:
	var lines: PackedStringArray = []
	for objective: ObjectiveDefinition in state.definition.objectives:
		if not objective.optional:
			continue
		match state.status_of(objective.id):
			MissionState.Status.ACTIVE:
				lines.append("Optional: " + objective.text.left(1).to_lower() + objective.text.substr(1))
			MissionState.Status.FAILED:
				lines.append(objective.text + ": failed")
			MissionState.Status.COMPLETED:
				lines.append(objective.text + ": done")
	return "\n".join(lines)


## Where to draw a marker for a target projected to `point`. In view it stays there; outside `area`, or behind the
## camera (where the projection is mirrored), it slides to the edge on the target's side.
static func marker_point(point: Vector2, behind: bool, area: Rect2) -> Vector2:
	if not behind and area.has_point(point):
		return point
	var center: Vector2 = area.get_center()
	var direction: Vector2 = center - point if behind else point - center
	if direction.is_zero_approx():
		direction = Vector2.DOWN
	var half: Vector2 = area.size * 0.5
	var reach: float = minf(half.x / maxf(absf(direction.x), 0.001), half.y / maxf(absf(direction.y), 0.001))
	return center + direction * reach
