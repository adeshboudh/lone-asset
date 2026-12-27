extends Node3D
# HANDLING (outermost wrapper layer). Moves the whole gun between hand poses: low, high,
# aim-down-sights (ADS), canted (tilted aim), and "pushed back" when the muzzle
# touches a wall. Poses come from WeaponData (weapons/ak12/AK-12.tres Handling group):
# lowPosition/lowRotation, highPosition, aimPosition, cantedPosition, collisionPosition...
# Each physics frame it picks targetPosition/targetRotation from GameData flags, then lerps
# this node there (handlingSpeed = how fast). Child layers (Sway, Noise, ...) add motion on top.
# Reads:  resources/GameData.tres flags (isAiming, isRunning, aimMode ...)
#         owner.data (WeaponData) and owner.collision (RayCast3D) from the rig root script
# Writes: GameData.isAiming / isCanted / isColliding
# Input actions used: aim, canted (project.godot [input])
# SANDBOX EDIT: original looked up /root/Map/Core/Controller to ignore the player in the wall
# raycast; there is no player here, so that lookup is guarded.


var gameData = preload("res://resources/GameData.tres")
# LONE-ASSET: how fast the gun moves between poses, and the state of that spring. The rotation is kept here because
# reading rotation_degrees back can return the same turn as other angles.
var pace: PaceSettings = preload("res://data/player/pace.tres")
var poseVelocity := Vector3.ZERO
var poseRotation := Vector3.ZERO
var turnVelocity := Vector3.ZERO
# LONE-ASSET: moves every resting gun right and down so it covers less of the view (game/weapons/gun_pose_settings.gd).
var gunPose: GunPoseSettings = preload("res://data/weapons/gun_pose.tres")


# --- References, filled in _ready() from the rig root (WeaponRig.gd) ---
# data = WeaponData with the hand poses; collision = short ray that detects a wall in front of the gun.
var data: Resource
var collision: RayCast3D


# --- Pose goal ---
# Each frame the code below picks targetPosition/targetRotation; the node then lerps toward them.
# handlingSpeed = how fast it eases (higher = snappier).
var targetPosition = Vector3.ZERO
var targetRotation = Vector3.ZERO
var handlingSpeed = 7.5


# --- Aim state ---
# aimToggle remembers toggle-mode aim (aimMode 2); canted = tilted aim pose is active; offset is unused here.
var aimToggle = false
var canted = false
var offset = 0.0


# Player body node, only used to stop the wall ray from hitting the player itself.
var controller

# _ready(): runs once when the rig loads. Grab the data and wall ray from the rig root,
# ignore the player body in the wall ray, and start the gun slightly low and forward so it eases into place.
func _ready():

	# `owner` = root node of the saved rig scene (weapons/ak12/ak12_rig.tscn, script WeaponRig.gd).
	data = owner.data
	collision = owner.collision


	# SANDBOX EDIT: only exclude the player body if one exists at this path.
	controller = get_tree().root.get_node_or_null("Map/Core/Controller")
	if controller:
		collision.add_exception(controller)


	position = Vector3(0.0, -0.5, -0.5)

# _physics_process(): runs every physics tick (60/s). Guns use WeaponHandling;
# knives, grenades and fishing rods use the simpler BasicHandling.
func _physics_process(delta):

	if data && data is WeaponData:
		WeaponHandling(delta)


	if data && data is KnifeData || data is GrenadeData || data is FishingData:
		BasicHandling(delta)

# WeaponHandling(): the pose picker for guns. Runs top to bottom; the FIRST matching case sets the
# target pose and returns. Order = priority: clearing jam > wall collision > placing >
# running/reload/check > aiming (hold or toggle) > resting (high) pose.
# LONE-ASSET: the low stance is removed; guns always rest in the high pose. lowPosition is only for placing.
func WeaponHandling(delta):

	if gameData.freeze:
		return


	# Move toward last frame's target. Position x and z are negated because the rig sits under the 180-degree
	# Manager node. Rotation is in degrees, per axis.
	# LONE-ASSET: a spring instead of the original lerp, which jumped to full speed and only eased out.
	var omega := AdsRules.spring_omega(pace.pose_time_s)
	var move := AdsRules.spring_vector(position, poseVelocity, Vector3( - targetPosition.x, targetPosition.y, - targetPosition.z), omega, delta)
	position = move[0]
	poseVelocity = move[1]
	var turn := AdsRules.spring_vector(poseRotation, turnVelocity, targetRotation, omega, delta)
	poseRotation = turn[0]
	turnVelocity = turn[1]
	rotation_degrees = poseRotation


	# 1. Clearing a jam: hold the collision pose (gun tilted away while the hands work).
	if gameData.isClearing:
		targetPosition = data.collisionPosition
		targetRotation = data.collisionRotation
		return


	# 2. Wall in front: pull the gun back (collisionPosition/Rotation), cancel aiming, set isColliding.
	if collision.is_colliding():
		targetPosition = data.collisionPosition
		targetRotation = data.collisionRotation
		gameData.isColliding = true
		gameData.isAiming = false
		gameData.isCanted = false
		return
	else:
		gameData.isColliding = false


	# 3. Placing an item in the world: lowered pose.
	if gameData.isPlacing:
		targetPosition = data.lowPosition
		targetRotation = data.lowRotation
		return


	# 4. Running, checking ammo, or reloading: use the high pose and cancel aiming.
	if gameData.isRunning || gameData.isChecking || (gameData.isReloading && data.weaponAction != "Manual"):

		aimToggle = false
		gameData.isAiming = false
		gameData.isCanted = false
		targetPosition = data.highPosition + gunPose.hip_offset
		targetRotation = data.highRotation
		return


	# 5a. Aim mode 1 = HOLD the aim button. While held: canted pose if Q was pressed, otherwise ADS.
	# Release: fall back to the high pose.
	if gameData.aimMode == 1:

		if Input.is_action_pressed(("aim")):

			if Input.is_action_just_pressed(("canted")) && !gameData.interaction:
				canted = !canted


			if canted:
				gameData.isCanted = true
				gameData.isAiming = false
				targetPosition = data.cantedPosition
				targetRotation = data.cantedRotation

			else:
				gameData.isCanted = false
				gameData.isAiming = true


				# ADS pose. With an optic fitted, lower the gun by the optic's height (aimOffset) so the sight is centred;
				# with iron sights use aimPosition from the data.
				if get_parent().activeOptic: targetPosition = Vector3(0.0, 0.0 - get_parent().aimOffset, data.aimPosition.z)
				else: targetPosition = data.aimPosition
				targetRotation = data.aimRotation


				# Fake-zoom scope (PIP off): pull the gun back 0.1 so the narrowed FOV does not clip it.
				if gameData.isScoped && !gameData.PIP:
					targetPosition -= Vector3(0.0, 0.0, 0.1)


		elif !gameData.isColliding:

			gameData.isAiming = false
			gameData.isCanted = false


			targetPosition = data.highPosition + gunPose.hip_offset
			targetRotation = data.highRotation


	# 5b. Aim mode 2 = TOGGLE: each press of aim flips aimToggle, then the same poses as 5a apply.
	elif gameData.aimMode == 2:

		if Input.is_action_just_pressed(("aim")):
			aimToggle = !aimToggle


		if aimToggle:

			if Input.is_action_just_pressed(("canted")) && !gameData.interaction:
				canted = !canted


			if canted:
				gameData.isCanted = true
				gameData.isAiming = false
				targetPosition = data.cantedPosition
				targetRotation = data.cantedRotation

			else:
				gameData.isCanted = false
				gameData.isAiming = true


				if get_parent().activeOptic: targetPosition = Vector3(0.0, 0.0 - get_parent().aimOffset, data.aimPosition.z)
				else: targetPosition = data.aimPosition
				targetRotation = data.aimRotation
				targetRotation = data.aimRotation


				if gameData.isScoped && !gameData.PIP:
					targetPosition -= Vector3(0.0, 0.0, 0.1)


		else:

			gameData.isAiming = false
			gameData.isCanted = false


			targetPosition = data.highPosition + gunPose.hip_offset
			targetRotation = data.highRotation

# BasicHandling(): simple version for non-gun items. Same easing; poses: wall > placing/running
# (low) > otherwise high. No aiming.
func BasicHandling(delta):
	position = lerp(position, Vector3( - targetPosition.x, targetPosition.y, - targetPosition.z), delta * handlingSpeed)
	rotation_degrees.x = lerp(rotation_degrees.x, targetRotation.x, delta * handlingSpeed)
	rotation_degrees.y = lerp(rotation_degrees.y, targetRotation.y, delta * handlingSpeed)
	rotation_degrees.z = lerp(rotation_degrees.z, targetRotation.z, delta * handlingSpeed)


	if collision.is_colliding():
		targetPosition = data.collisionPosition
		targetRotation = data.collisionRotation
		gameData.isColliding = true
		return
	else:
		gameData.isColliding = false


	if gameData.isPlacing || gameData.isRunning:
		targetPosition = data.lowPosition
		targetRotation = data.lowRotation
		return


	targetPosition = data.highPosition
	targetRotation = data.highRotation
	return
