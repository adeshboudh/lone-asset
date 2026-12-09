extends Node3D
# SWAY (2nd layer). Mouse movement makes the gun lag and swing against the look direction.
# Mouse delta is captured in _input, then the node's rotation lerps toward a target scaled by
# base/aim/canted multipliers and the sensitivity values in GameData.
# Reads: GameData (isAiming, isScoped, isCanted, lookSensitivity, aimSensitivity, mouseMode)
# Needs the mouse captured (Input.mouse_mode) or relative motion will be zero.


var gameData = preload("res://resources/GameData.tres")

# --- Tuning (hardcoded, same for every gun) ---
# Multipliers = how many degrees of sway per pixel of mouse movement in each state; smoothing = how fast it eases.
var baseMultiplier = 0.2
var aimMultiplier = 0.2
var cantedMultiplier = 0.2
var smoothing = 5.0

# originalRotation = the rest rotation; targetRotation = where the sway wants to be; relativeInput = latest mouse delta.
var originalRotation = Vector3.ZERO
var targetRotation = Vector3.ZERO
var relativeInput = Vector2.ZERO

# _ready(): remember the starting rotation as the rest pose.
func _ready():
	originalRotation = rotation_degrees

# _input(): runs on every input event. Stores mouse movement (relative = pixels moved since last event).
# mouseMode 2 inverts the vertical axis.
func _input(event):
	if event is InputEventMouseMotion:
		if gameData.mouseMode == 2:
			relativeInput.x = event.relative.x
			relativeInput.y = - event.relative.y
		else:
			relativeInput.x = event.relative.x
			relativeInput.y = event.relative.y

# _physics_process(): turn the stored mouse movement into a target rotation, ease toward it, then clear the input.
# Skipped while frozen or inspecting.
func _physics_process(delta):
	if gameData.freeze || gameData.isInspecting:
		return

	# Pick the sway strength by state: scoped ADS > normal ADS > canted aim (rolls instead of turning) > hip.
	# Mouse right swings the gun left (negative y) so it lags behind your look direction.
	if gameData.isAiming && gameData.isScoped:
		targetRotation = Vector3(
		originalRotation.x + relativeInput.y * aimMultiplier * clampf(gameData.scopeSensitivity, 0.1, 1.0), 
		originalRotation.y + - relativeInput.x * aimMultiplier * clampf(gameData.scopeSensitivity, 0.1, 1.0), 
		originalRotation.z)
	elif gameData.isAiming:
		targetRotation = Vector3(
		originalRotation.x + relativeInput.y * aimMultiplier * clampf(gameData.aimSensitivity, 0.1, 1.0), 
		originalRotation.y + - relativeInput.x * aimMultiplier * clampf(gameData.aimSensitivity, 0.1, 1.0), 
		originalRotation.z)
	elif gameData.isCanted:
		targetRotation = Vector3(
		originalRotation.x, 
		originalRotation.y, 
		originalRotation.z + relativeInput.x * cantedMultiplier * clampf(gameData.aimSensitivity, 0.1, 1.0))
	else:
		targetRotation = Vector3(
		originalRotation.x + relativeInput.y * baseMultiplier * clampf(gameData.lookSensitivity, 0.1, 1.0), 
		originalRotation.y + - relativeInput.x * baseMultiplier * clampf(gameData.lookSensitivity, 0.1, 1.0), 
		originalRotation.z)

	# Ease toward the target, then clear the mouse delta so sway settles back to rest when the mouse stops.
	rotation_degrees = rotation_degrees.lerp(targetRotation, delta * smoothing)
	relativeInput = Vector2.ZERO
