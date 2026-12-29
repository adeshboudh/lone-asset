extends Node3D
# TILT (4th layer). Gun leans sideways when strafing and pushes forward/back with W/S.
# Reads the movement input actions (left, right, forward, backward) directly and lerps rotation/
# position toward small target values. Reads GameData.freeze to pause.


var gameData = preload("res://resources/GameData.tres")

# --- Tuning ---
# Tilt amounts (radians) for strafing and forward/back, push distance (metres) when moving, and easing speeds.
var tiltHorizontal = 0.1
var tiltVertical = 0.0  # LONE-ASSET: was 0.01, which made every shot fired while walking forward land 0.6 degrees low
var tiltSmoothing = 4.0

var hipPushForward = 0.02
var hipPushBackward = 0.01
var pushSmoothing = 1.0

# Targets this script computes each frame, and the latest movement input.
var targetTiltRotation = Vector3.ZERO
var targetPushPosition = Vector3.ZERO

var inputDirection = Vector2.ZERO

# _physics_process(): lean the gun with movement input. Runs while not frozen.
func _physics_process(delta):
	if gameData.freeze:
		return


	# Read the movement keys (left/right/forward/backward) as a vector: x = strafe, y = forward(-)/back(+).
	inputDirection = Input.get_vector("left", "right", "forward", "backward")

	# Push the gun along z: a bit more when moving forward than backward.
	if inputDirection.y < 0:
		targetPushPosition.z = hipPushForward * inputDirection.y
	else:
		targetPushPosition.z = hipPushBackward * inputDirection.y

	# Strafing rolls the gun (z rotation); moving forward/back pitches it (x rotation).
	targetTiltRotation.z = tiltHorizontal * inputDirection.x
	targetTiltRotation.x = tiltVertical * - inputDirection.y

	# Ease position and rotation toward the targets so the lean is smooth.
	position.z = lerp(position.z, targetPushPosition.z, delta * pushSmoothing)
	rotation.x = lerp(rotation.x, targetTiltRotation.x, delta * tiltSmoothing)
	rotation.z = lerp(rotation.z, targetTiltRotation.z, delta * tiltSmoothing)
