extends Node3D
# RISER (original game script), on node Riser. While GameData.isFiring is true the view tips upward
# (more on automatic), then settles back: the part of recoil that moves your aim.
# Points to: scenes/core.tscn, resources/GameData.tres. Copied from the original Scripts/Riser.gd.


var gameData = preload("res://resources/GameData.tres")


var semiRise = 2.5
var autoRise = 5.0
var riseSpeed = 2.5
var recoverySpeed = 5.0

# _physics_process(): ease the pitch up while firing, down otherwise.
func _physics_process(delta):
	if gameData.freeze:
		return

	if gameData.isFiring:
		if gameData.firemode == 1:
			rotation_degrees.x = lerp(rotation_degrees.x, semiRise, delta * riseSpeed)
		else:
			rotation_degrees.x = lerp(rotation_degrees.x, autoRise, delta * riseSpeed)
	else:
		rotation_degrees.x = lerp(rotation_degrees.x, 0.0, delta * recoverySpeed)
