class_name Interactor
extends Node
## Finds what the player is looking at and drives the use / hold interaction (design §12).
## Task 7 rewire: the old Player + InputIntent are retired with game/player, so
## this polls the merged input map directly — hold `interact_use` (G; E is
## sandbox lean_R) — and reads the sandbox view camera. Hold, arming and
## damage-interrupt semantics are unchanged from the retired driver.

const REACH_M: float = 2.5
const WORLD_MASK: int = 1
const USE_ACTION: StringName = &"interact_use"

## The interactable in reach and in view, or null.
var focus: Interactable
## 0–1 while holding the key on a timed interaction.
var hold_progress: float = 0.0

## Not a const: GDScript reads the properties of a const resource once, when it compiles.
var _game_data: GameData = preload("res://resources/GameData.tres")
var _player: Controller
var _holding: Interactable
## After completing or being interrupted, the key must be released before the next use.
var _armed: bool = true
var _was_down: bool = false


func setup(player: Controller) -> void:
	_player = player
	if not EventBus.damage_applied.is_connected(_on_damage_applied):
		EventBus.damage_applied.connect(_on_damage_applied)


func physics_update(camera: Camera3D, delta: float) -> void:
	if _player == null or camera == null:
		return
	# Behind an open screen (inventory, weapon rack) the player uses nothing, and a hold is let go.
	var down: bool = Input.is_action_pressed(USE_ACTION) and not _game_data.freeze
	var pressed: bool = down and not _was_down
	_was_down = down
	var found: Interactable = _find_focus(camera)
	if found != focus:
		if is_instance_valid(focus):
			focus.is_focused = false
		focus = found
		if focus != null:
			focus.is_focused = true
	if not down:
		_armed = true
		_cancel_hold()
		return
	if focus == null or not _armed:
		_cancel_hold()
		return
	var duration: float = focus.definition.hold_duration
	if duration <= 0.0:
		if pressed:
			_armed = false
			focus.complete(_player)
		return
	if _holding != focus:
		_cancel_hold()
		_holding = focus
		focus.hold_started.emit(_player)
	hold_progress = InteractionRules.advance_hold(hold_progress, delta, duration)
	if hold_progress >= 1.0:
		var done: Interactable = _holding
		_armed = false
		_cancel_hold()
		done.complete(_player)


func _find_focus(camera: Camera3D) -> Interactable:
	var from: Vector3 = camera.global_position
	var to: Vector3 = from - camera.global_basis.z * REACH_M
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, to, WORLD_MASK | Interactable.LAYER, [_player.get_rid()])
	query.collide_with_areas = true
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var collider: Object = hit["collider"]
	var found: Interactable = collider as Interactable
	if found == null and (collider as Node).has_meta(&"interactable"):
		found = (collider as Node).get_meta(&"interactable") as Interactable
	if found == null or not found.can_interact(_player):
		return null
	return found


func _cancel_hold() -> void:
	if _holding != null:
		_holding.hold_stopped.emit(_player)
	_holding = null
	hold_progress = 0.0


func _on_damage_applied(target: Node, _info: DamageInfo, _killed: bool) -> void:
	if target != _player or _holding == null:
		return
	if _holding.definition.interrupt_on_damage:
		_armed = false
		_cancel_hold()
