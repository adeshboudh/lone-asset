extends Node3D
# IMPULSE (5th layer). Short kick when jumping, landing, crouching or standing up.
# GameData.jump / land / crouch / stand are short trigger flags set by the player controller (0.1 s);
# this script turns each into a quick offset+rotation that eases back to zero.
# `camera` export flips the rotation direction so the same script can also drive the camera.


var gameData = preload("res://resources/GameData.tres")

# camera = true flips the rotation directions so the same script can also drive the player camera.
@export var camera = false

# --- Tuning ---
# jumpKick = vertical push (m); jumpXRotation / jumpYRotation = pitch and yaw (radians); *Power = how fast it eases back.
var jumpKick = 0.02
var jumpKickPower = 20.0
var jumpXRotation = 0.1
var jumpYRotation = 0.02
var jumpRotationPower = 5.0

# Current offset and rotation; both decay to zero each frame.
var currentKick = Vector3.ZERO
var currentRotation = Vector3.ZERO

# _physics_process(): ease the current kick back to rest, then react to the one-frame trigger flags
# from GameData (jump, land, crouch, stand). Running doubles-ish the kick (1.5x), crouch/stand are smaller (0.5x).
func _physics_process(delta):
	currentKick = lerp(currentKick, Vector3.ZERO, delta * jumpKickPower)
	currentRotation = lerp(currentRotation, Vector3.ZERO, delta * jumpRotationPower)

	position = lerp(position, currentKick, delta * jumpKickPower)
	rotation = lerp(rotation, currentRotation, delta * jumpRotationPower)

	if gameData.jump:
		if gameData.isRunning:
			JumpKick(1.5)
		else:
			JumpKick(1)

	if gameData.land:
		if gameData.isRunning:
			LandKick(1.5)
		else:
			LandKick(1)

	if gameData.crouch:
		JumpKick(0.5)

	if gameData.stand:
		LandKick(0.5)

# JumpKick(): gun lifts and tips back (used when jumping or crouching).
func JumpKick(multiplier):
	if camera:
		currentRotation = Vector3(jumpXRotation * multiplier, jumpYRotation * multiplier, 0.0)
	else:
		currentRotation = Vector3( - jumpXRotation * multiplier, jumpYRotation * multiplier, 0.0)
	currentKick = Vector3(0.0, jumpKick * multiplier, 0.0)

# LandKick(): gun drops and tips forward (used when landing or standing).
func LandKick(multiplier):
	if camera:
		currentRotation = Vector3( - jumpXRotation * multiplier, jumpYRotation * multiplier, 0.0)
	else:
		currentRotation = Vector3(jumpXRotation * multiplier, jumpYRotation * multiplier, 0.0)
	currentKick = Vector3(0.0, - jumpKick * multiplier, 0.0)
