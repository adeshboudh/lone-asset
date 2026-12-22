extends Node3D
# SWAY (2nd layer). Mouse movement makes the gun lag and swing against the look direction.
# Mouse delta is captured in _input, then the node's rotation lerps toward a target scaled by
# base/aim/canted multipliers and the sensitivity values in GameData.
# Reads: GameData (isAiming, isScoped, isCanted, lookSensitivity, mouseMode)
# Needs the mouse captured (Input.mouse_mode) or relative motion will be zero.


var gameData = preload("res://resources/GameData.tres")

# --- Tuning (hardcoded, same for every gun) ---
# Multipliers = how many degrees of sway per pixel of mouse movement in each state; smoothing = how fast it eases.
var baseMultiplier = 0.2
var aimMultiplier = 0.2
var cantedMultiplier = 0.2
var smoothing = 5.0

# The multipliers were tuned for input where one unit turned the view by this many degrees.
const DEGREES_PER_UNIT := 0.1
# originalRotation = the rest rotation; targetRotation = where the sway wants to be; relativeInput = latest mouse delta.
var originalRotation = Vector3.ZERO
var targetRotation = Vector3.ZERO
var relativeInput = Vector2.ZERO

# _ready(): remember the starting rotation as the rest pose.
func _ready():
	originalRotation = rotation_degrees

# _input(): runs on every input event. Stores mouse movement (screen_relative = raw counts since last event).
# mouseMode 2 inverts the vertical axis.
func _input(event):
	if event is InputEventMouseMotion:
		# LONE-ASSET: driven by how far the view turns, so the gun lags the same at any DPI and sensitivity.
		relativeInput = SettingsRules.look_degrees(event.screen_relative, gameData.lookSensitivity) / DEGREES_PER_UNIT
		relativeInput.y = SettingsRules.look_y(relativeInput.y, gameData.mouseMode == 2)

# _physics_process(): turn the stored mouse movement into a target rotation, ease toward it, then clear the input.
# Skipped while frozen or inspecting.
func _physics_process(delta):
	if gameData.freeze || gameData.isInspecting:
		return

	# Pick the sway strength by state: scoped ADS > normal ADS > canted aim (rolls instead of turning) > hip.
	# Mouse right swings the gun left (negative y) so it lags behind your look direction.
	if gameData.isAiming && gameData.isScoped:
		targetRotation = Vector3(
		originalRotation.x + relativeInput.y * aimMultiplier,
		originalRotation.y + - relativeInput.x * aimMultiplier,
		originalRotation.z)
	elif gameData.isAiming:
		targetRotation = Vector3(
		originalRotation.x + relativeInput.y * aimMultiplier,
		originalRotation.y + - relativeInput.x * aimMultiplier,
		originalRotation.z)
	elif gameData.isCanted:
		targetRotation = Vector3(
		originalRotation.x,
		originalRotation.y,
		originalRotation.z + relativeInput.x * cantedMultiplier)
	else:
		targetRotation = Vector3(
		originalRotation.x + relativeInput.y * baseMultiplier,
		originalRotation.y + - relativeInput.x * baseMultiplier,
		originalRotation.z)

	# Ease toward the target, then clear the mouse delta so sway settles back to rest when the mouse stops.
	rotation_degrees = rotation_degrees.lerp(targetRotation, delta * smoothing)
	relativeInput = Vector2.ZERO
