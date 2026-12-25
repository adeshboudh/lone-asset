class_name NoiseEmitterComponent
extends Node
## Makes the player's footsteps and landings audible to guards (design §8.2). It follows the Controller's own
## footstep sounds, so guards hear exactly the steps the player hears. Shots: SandboxExposureBridge.

## Footstep surface check: a ray this far below the feet.
const SURFACE_RAY_UP: float = 0.2
const SURFACE_RAY_DOWN: float = 0.5

var _body: Controller


func setup(body: Controller) -> void:
	_body = body
	body.stepped.connect(_on_stepped)
	body.landed.connect(_on_landed)


func _on_stepped() -> void:
	# Walking into a wall plays steps without moving.
	if _body.horizontal_speed < NoiseRules.MIN_STEP_SPEED:
		return
	var profiles: NoiseProfiles = NoiseSystem.profiles
	var type: StringName = NoiseRules.footstep_type(_body.is_crouched, _body.is_sprinting)
	var radius: float = profiles.footstep_radius(type) * profiles.surface_multiplier(_surface())
	NoiseSystem.emit_noise(type, _body.global_position, radius, _body)


func _on_landed() -> void:
	NoiseSystem.emit_noise(NoiseEvent.LANDING, _body.global_position, NoiseSystem.profiles.landing_m, _body)


## The "surface" metadata of the floor under the body, or &"" for the default surface.
func _surface() -> StringName:
	var from: Vector3 = _body.global_position + Vector3.UP * SURFACE_RAY_UP
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * (SURFACE_RAY_UP + SURFACE_RAY_DOWN), NoiseSystem.WORLD_MASK, [_body.get_rid()])
	var hit: Dictionary = _body.get_world_3d().direct_space_state.intersect_ray(query)
	var floor_node: Node = hit.get("collider") as Node
	if floor_node != null and floor_node.has_meta(&"surface"):
		return floor_node.get_meta(&"surface")
	return &""
