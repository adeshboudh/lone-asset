class_name SoldierBody
extends Node3D
## The look of a guard: a soldier carrying a rifle, animated from what the guard is doing. It only reads the guard;
## bullets hit SoldierHitShapes, which follows this body.

const CLIPS: AnimationLibrary = preload("res://game/ai/guard/soldier/soldier_clips.res")
const MOTION: SoldierMotionSettings = preload("res://data/ai/soldier_motion.tres")
const RAGDOLL: SoldierRagdollSettings = preload("res://data/ai/soldier_ragdoll.tres")
const HIT_SHAPES: PackedScene = preload("res://game/ai/guard/soldier/hit_shapes.tscn")
const BLEND_S: float = 0.3
## The front of the barrel, in the rifle's space (the barrel points along +Z).
const BARREL_END: Vector3 = Vector3(0.0, 0.0, 0.57)

var motion: SoldierMotion = SoldierMotion.new()

## The falling body, once the guard is dead.
var ragdoll: SoldierRagdoll

var _player: AnimationPlayer = AnimationPlayer.new()
var _muzzle: MuzzleEffect = MuzzleEffect.new()
var _hit_shapes: SoldierHitShapes = HIT_SHAPES.instantiate()

@onready var _guard: Guard = owner as Guard


func _ready() -> void:
	var skeleton: Skeleton3D = find_children("*", "Skeleton3D", true, false)[0]
	_player.add_animation_library(&"", CLIPS)
	_player.playback_default_blend_time = BLEND_S
	add_child(_player)
	# Clip paths start at the model that holds the skeleton.
	_player.root_node = _player.get_path_to(skeleton.get_parent())
	_player.play(&"idle")
	# Guards standing together do not breathe in step.
	_player.seek(randf() * CLIPS.get_animation(&"idle").length)
	motion.settings = MOTION
	motion.rifle_kick = skeleton.get_parent().get_node("Rifle/Kick")
	skeleton.add_child(motion)
	_add_muzzle_effect()
	if _guard != null:
		add_child(_hit_shapes)
		_hit_shapes.follow(skeleton, motion, _guard)
		# The guard itself is not ready yet, so its own references are still empty.
		var health: HealthComponent = _guard.get_node("%HealthComponent")
		health.damaged.connect(_on_damaged)
		health.died.connect(_on_died)
		(_guard.get_node("%GuardWeapon") as GuardWeapon).fired.connect(_on_fired)


func _process(_delta: float) -> void:
	if _guard == null or _guard.is_dead:
		return
	var speed: float = Vector2(_guard.velocity.x, _guard.velocity.z).length()
	var stance: SoldierRules.Stance = SoldierRules.stance(_guard.brain.current_name)
	var clip: StringName = SoldierRules.clip(stance, speed, _guard.weapon.is_reloading)
	if _player.assigned_animation != clip:
		_player.play(clip)
	var animation: Animation = CLIPS.get_animation(clip)
	_player.speed_scale = SoldierRules.playback_speed(speed, animation.get_meta(&"speed", 0.0))
	if clip == &"reload":
		_player.speed_scale = animation.length / maxf(_guard.weapon.reload_time_s, 0.1)
	motion.searching = stance == SoldierRules.Stance.ALERT and clip != &"reload"


func _add_muzzle_effect() -> void:
	var barrel: Node3D = Node3D.new()
	barrel.position = BARREL_END
	motion.rifle_kick.add_child(barrel)
	_muzzle.render_layer = 1
	barrel.add_child(_muzzle)


func _on_fired(_origin: Vector3, _direction: Vector3) -> void:
	_muzzle.play(false, _guard.profile.weapon.suppressed)


func _on_damaged(info: DamageInfo, _amount: float) -> void:
	var degrees: float = MOTION.hit_torso_deg
	match info.hit_zone:
		&"head":
			degrees = MOTION.hit_head_deg
		&"limb":
			degrees = MOTION.hit_limb_deg
	motion.hit(_flight(info), degrees)


## From here on the physics engine moves the body.
func _on_died(info: DamageInfo) -> void:
	_player.stop(true)
	motion.active = false
	# Bullets fly over the dead.
	_hit_shapes.queue_free()
	ragdoll = SoldierRagdoll.new()
	ragdoll.settings = RAGDOLL
	_guard.add_child(ragdoll)
	ragdoll.fall(motion.get_skeleton(), motion.rifle_kick, _guard.velocity, _flight(info), info.hit_position, info.hit_zone)


## The way the bullet flew; zero when nobody shot.
func _flight(info: DamageInfo) -> Vector3:
	var attacker: Node3D = info.source as Node3D
	if info.direction == Vector3.ZERO and attacker != null:
		return _guard.global_position - attacker.global_position
	return info.direction
