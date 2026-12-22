class_name PlayerCore
extends Node3D
# CORE (sandbox only). Root of scenes/core.tscn, which mirrors the player part of the original Core.tscn.
# Gives the range what it needs (the gun mount and the view camera), puts the shared flags in a clean state
# at start, and returns the player to the start point after falling off the world. In the original that
# job belongs to other scripts (map loading, Killbox.gd).
# Points to: scripts/player/Controller.gd, Camera.gd, resources/GameData.tres.
# Used by: scripts/range/Range.gd, scripts/range/Loadout.gd.

const FALL_LIMIT := -50.0

var gameData = preload("res://resources/GameData.tres")
var spawnTransform := Transform3D.IDENTITY

@onready var controller: Controller = $Controller
@onready var camera: Camera3D = $Camera
@onready var mount: Node3D = $Camera/Manager

func _ready() -> void:
	spawnTransform = controller.global_transform
	gameData.freeze = false
	gameData.isCrouching = false
	gameData.isFalling = false
	gameData.isSwimming = false
	gameData.isWater = false
	gameData.damage = false

# get_camera(): the camera the player sees through (follows the controller's camera).
func get_camera() -> Camera3D:
	return camera

# get_mount(): where Loadout.gd puts the gun rig.
func get_mount() -> Node3D:
	return mount

func _physics_process(_delta: float) -> void:
	if controller.global_position.y < FALL_LIMIT:
		respawn()

# respawn(): back to the start point, standing, at rest, view level.
func respawn() -> void:
	controller.global_transform = spawnTransform
	controller.velocity = Vector3.ZERO
	controller.movementDirection = Vector3.ZERO
	controller.lastVelocity = Vector3.ZERO
	controller.currentSpeed = 0.0
	controller.inertia = 1.0
	controller.sprintToggle = false
	# Forget the fall, so landing at the start point does no damage.
	controller.fallStartLevel = spawnTransform.origin.y
	controller.hasJumped = false
	controller.hasLanded = true
	controller.head.rotation = Vector3.ZERO
	controller.pelvis.position = Vector3(0.0, 1.0, 0.0)
	controller.pelvis.rotation = Vector3.ZERO
	controller.standCollider.disabled = false
	controller.crouchCollider.disabled = true
	gameData.isCrouching = false
	gameData.isFalling = false
	# The follow camera jumps with the player instead of gliding across the map.
	camera.global_transform = controller.camera.global_transform
