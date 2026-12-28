class_name ForestGate
extends Node3D
## The door from the training course to the forest test area (arena/forest/forest.tscn). The forest is loaded the first
## time the door opens and hidden while the door is shut and the player is inside, so the course runs as fast as before.

const FOREST_PATH: String = "res://arena/forest/forest.tscn"
const POST_PATH: String = "res://arena/guard_post/guard_post.tscn"

var forest: Node3D

@onready var _door: Door = $Door


func _physics_process(_delta: float) -> void:
	# A checkpoint can also put the player straight outside.
	# A shut door can stop a hair above 0.
	var needed: bool = _door.is_open or _door.open_amount > 0.001 or _player_outside()
	if needed and forest == null:
		forest = (load(FOREST_PATH) as PackedScene).instantiate()
		# The land is laid out around the course's centre, not around this door.
		forest.top_level = true
		forest.add_child((load(POST_PATH) as PackedScene).instantiate())
		add_child(forest)
	if forest != null and forest.visible != needed:
		forest.visible = needed
		# Nobody walks, listens or shoots in a forest that is not there.
		forest.get_node("GuardPost/People").process_mode = PROCESS_MODE_INHERIT if needed else PROCESS_MODE_DISABLED


## Outside is anywhere beyond the course's walls.
func _player_outside() -> bool:
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	return player != null and (player.global_position.x < global_position.x - 0.3
		or absf(player.global_position.z) > absf(global_position.x) + 0.3)
