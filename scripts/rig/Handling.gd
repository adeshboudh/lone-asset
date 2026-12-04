extends Node3D
# HANDLING (outermost wrapper layer). Moves the whole gun between hand poses: low, high,
# aim-down-sights (ADS), canted (tilted aim), inspect, and "pushed back" when the muzzle
# touches a wall. Poses come from WeaponData (weapons/ak12/AK-12.tres Handling group):
# lowPosition/lowRotation, highPosition, aimPosition, cantedPosition, collisionPosition...
# Each physics frame it picks targetPosition/targetRotation from GameData flags, then lerps
# this node there (handlingSpeed = how fast). Child layers (Sway, Noise, ...) add motion on top.
# Reads:  resources/GameData.tres flags (isAiming, isRunning, isInspecting, aimMode ...)
#         owner.data (WeaponData) and owner.collision (RayCast3D) from the rig root script
# Writes: GameData.isAiming / isCanted / isColliding
# Input actions used: weapon_high, weapon_low, aim, canted, rail_movement (project.godot [input])
# SANDBOX EDIT: original looked up /root/Map/Core/Controller to ignore the player in the wall
# raycast; there is no player here, so that lookup is guarded.


var gameData = preload("res://resources/GameData.tres")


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

# _physics_process(): runs every physics tick (60/s). Guns use WeaponPosition + WeaponHandling;
# knives, grenades and fishing rods use the simpler BasicHandling.
func _physics_process(delta):

	if data && data is WeaponData:
		WeaponPosition()
		WeaponHandling(delta)


	if data && data is KnifeData || data is GrenadeData || data is FishingData:
		BasicHandling(delta)

# WeaponPosition(): reads the stance keys (mouse wheel). Wheel up sets gameData.weaponPosition = 2 (high),
# wheel down sets 1 (low). Ignored while frozen, aiming, inspecting, placing, or holding rail_movement.
func WeaponPosition():

	if gameData.freeze || gameData.isAiming || gameData.isInspecting || gameData.isPlacing || Input.is_action_pressed("rail_movement"):
		return


	if Input.is_action_just_pressed("weapon_high"):
		gameData.weaponPosition = 2


	if Input.is_action_just_pressed("weapon_low"):
		gameData.weaponPosition = 1

# WeaponHandling(): the pose picker for guns. Runs top to bottom; the FIRST matching case sets the
# target pose and returns. Order = priority: clearing jam > wall collision > placing > inspect >
# running/reload/check > aiming (hold or toggle) > resting stance.
func WeaponHandling(delta):

	if gameData.freeze:
		return


	# Move toward last frame's target. Position x and z are negated because the rig sits under the 180-degree
	# Manager node. Rotation is in degrees, per axis.
	position = lerp(position, Vector3( - targetPosition.x, targetPosition.y, - targetPosition.z), delta * handlingSpeed)
	rotation_degrees.x = lerp(rotation_degrees.x, targetRotation.x, delta * handlingSpeed)
	rotation_degrees.y = lerp(rotation_degrees.y, targetRotation.y, delta * handlingSpeed)
	rotation_degrees.z = lerp(rotation_degrees.z, targetRotation.z, delta * handlingSpeed)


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
		gameData.weaponPosition = 1
		targetPosition = data.lowPosition
		targetRotation = data.lowRotation
		return


	# 4. Inspecting the gun: hold the inspect pose (the animation clip does the turning).
	if gameData.isInspecting:
		targetPosition = data.inspectPosition
		targetRotation = data.inspectRotation
		return


	# 5. Running, checking ammo, or reloading: use the stance pose (low or high) and cancel aiming.
	if gameData.isRunning || gameData.isChecking || (gameData.isReloading && data.weaponAction != "Manual"):

		if gameData.weaponPosition == 1:
			aimToggle = false
			gameData.isAiming = false
			gameData.isCanted = false
			targetPosition = data.lowPosition
			targetRotation = data.lowRotation
			return

		elif gameData.weaponPosition == 2:
			aimToggle = false
			gameData.isAiming = false
			gameData.isCanted = false
			targetPosition = data.highPosition
			targetRotation = data.highRotation
			return


	# 6a. Aim mode 1 = HOLD the aim button. While held: canted pose if Q was pressed, otherwise ADS.
	# Release: fall back to the stance pose.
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


			if gameData.weaponPosition == 2:
				targetPosition = data.highPosition
				targetRotation = data.highRotation

			elif gameData.weaponPosition == 1:
				targetPosition = data.lowPosition
				targetRotation = data.lowRotation


	# 6b. Aim mode 2 = TOGGLE: each press of aim flips aimToggle, then the same poses as 6a apply.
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


			if gameData.weaponPosition == 2:
				targetPosition = data.highPosition
				targetRotation = data.highRotation

			elif gameData.weaponPosition == 1:
				targetPosition = data.lowPosition
				targetRotation = data.lowRotation

# BasicHandling(): simple version for non-gun items. Same easing; poses: wall > inspect > placing/running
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


	if gameData.isInspecting:
		targetPosition = data.inspectPosition
		targetRotation = data.inspectRotation
		return


	if gameData.isPlacing || gameData.isRunning:
		targetPosition = data.lowPosition
		targetRotation = data.lowRotation
		return


	targetPosition = data.highPosition
	targetRotation = data.highRotation
	return
