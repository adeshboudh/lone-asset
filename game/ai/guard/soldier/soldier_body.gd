class_name SoldierBody
extends Node3D
## The look of a guard: a soldier carrying a rifle, animated from what the guard is doing. It only reads the guard;
## hits still use the guard's own shapes.

const CLIPS: AnimationLibrary = preload("res://game/ai/guard/soldier/soldier_clips.res")
const BLEND_S: float = 0.3

var _player: AnimationPlayer = AnimationPlayer.new()

@onready var _guard: Guard = owner as Guard


func _ready() -> void:
	_player.add_animation_library(&"", CLIPS)
	_player.playback_default_blend_time = BLEND_S
	add_child(_player)
	# Clip paths start at the model that holds the skeleton.
	_player.root_node = _player.get_path_to(find_children("*", "Skeleton3D", true, false)[0].get_parent())
	_player.play(&"idle")
	# Guards standing together do not breathe in step.
	_player.seek(randf() * CLIPS.get_animation(&"idle").length)


func _process(_delta: float) -> void:
	if _guard == null:
		return
	var speed: float = Vector2(_guard.velocity.x, _guard.velocity.z).length()
	var clip: StringName = SoldierRules.clip(_guard.is_dead, _guard.brain.current_name == GuardState.COMBAT, speed)
	if _player.assigned_animation != clip:
		_player.play(clip)
	_player.speed_scale = SoldierRules.playback_speed(speed, CLIPS.get_animation(clip).get_meta(&"speed", 0.0))
