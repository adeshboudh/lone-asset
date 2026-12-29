extends Node3D
# NOISE (3rd layer). Two jobs: (1) head-bob style position wobble while walking/running, strength
# and speed depend on GameData flags; (2) slow breathing/arm-tremor rotation from a FastNoiseLite
# resource (set in the rig scene as `noise`). Aiming with low armStamina makes the shake grow.
# Reads: GameData (isMoving, isGrounded, isWalking, isRunning, isCrouching, isAiming,
#        isFiring, isCanted, isIdle, freeze, armStamina)


var gameData = preload("res://resources/GameData.tres")


# noise = a FastNoiseLite resource (set in the rig scene). Gives smooth, random-looking values, used as breathing/arm tremor.
@export var noise: FastNoiseLite


# --- Breathing noise state ---
# Offsets scroll through the noise field; weaponNoise = current x/y/z rotation amounts.
var weaponNoiseOffset = Vector3.ZERO
var weaponNoise = Vector3.ZERO
var weaponRotation = Vector3.ZERO
var time


# --- Noise targets ---
# Frequency = how fast the tremor wanders, amplitude = how big. Targets depend on movement state, then ease
# to the final* values with targetLerpSpeed.
var targetFrequency = 0.0
var targetAmplitude = 0.0
var targetLerpSpeed = 0.0
var finalFrequency = 0.0
var finalAmplitude = 0.0


# --- Walk bob state ---
# headbobIndex advances with time while walking; headbobIntensity = how far the gun bobs.
var headbobIndex = 0.0
var headbobIntensity = 0.0
var headbobVector = Vector2.ZERO
var bobLerpSpeed = 5.0
# LONE-ASSET: the gun bobs in step with the head at the speeds of data/player/pace.tres.
var pace: PaceSettings = preload("res://data/player/pace.tres")
var walkRate := PaceRules.step_rate(pace.walk_speed, PaceRules.ANIMATED_WALK)
var sprintRate := PaceRules.step_rate(pace.sprint_speed, PaceRules.ANIMATED_SPRINT)
var crouchRate := PaceRules.step_rate(pace.crouch_speed, PaceRules.ANIMATED_CROUCH)


# armMultiplier grows when armStamina is low while aiming, making the shake worse.
var armMultiplier = 1.0
var gunPose: GunPoseSettings = preload("res://data/weapons/gun_pose.tres")  # LONE-ASSET

# _physics_process(): two effects combined on this node's transform:
#   (1) POSITION = walk/run bob (sine waves),  (2) ROTATION = breathing tremor from noise.
func _physics_process(delta):


	# (1) Walk bob. Pick intensity and speed from the state (aiming, crouching, walking, running), advance the
	# phase, then ease position x/y toward a sine value. Canted aim uses a shifted phase.
	if gameData.isMoving && gameData.isGrounded && !gameData.freeze:

		if gameData.isAiming && !gameData.isCrouching && !gameData.isRunning:
			headbobIntensity = 0.004
			headbobIndex += 10.0 * walkRate * delta

		elif gameData.isAiming && gameData.isCrouching && !gameData.isRunning:
			headbobIntensity = 0.005
			headbobIndex += 8.0 * crouchRate * delta

		elif gameData.isAiming && gameData.isRunning:
			headbobIntensity = 0.01
			headbobIndex += 15.0 * sprintRate * delta

		elif gameData.isWalking:
			headbobIntensity = 0.005
			headbobIndex += 10.0 * walkRate * delta

		elif gameData.isRunning:
			headbobIntensity = 0.01
			headbobIndex += 15.0 * sprintRate * delta

		elif gameData.isCrouching:
			headbobIntensity = 0.005
			headbobIndex += 8.0 * crouchRate * delta


		# Horizontal bob at half the vertical rate makes a figure-eight path; vertical bob is doubled.
		if gameData.isCanted:
			headbobVector.x = sin(headbobIndex + 1.5)
			headbobVector.y = sin(headbobIndex - 1.5)
			position.x = lerp(position.x, headbobVector.x * headbobIntensity, delta * bobLerpSpeed)
			position.y = lerp(position.y, headbobVector.y * headbobIntensity, delta * bobLerpSpeed)
		else:
			headbobVector.x = sin(headbobIndex / 2)
			headbobVector.y = sin(headbobIndex)
			position.x = lerp(position.x, headbobVector.x * headbobIntensity, delta * bobLerpSpeed)
			position.y = lerp(position.y, headbobVector.y * (headbobIntensity * 2), delta * bobLerpSpeed)


	# Not moving: ease the bob back to centre.
	else:
		position.x = lerp(position.x, 0.0, delta * bobLerpSpeed)
		position.y = lerp(position.y, 0.0, delta * bobLerpSpeed)



	# (2) Breathing tremor targets by state. Idle = slow and weak, walking/running = faster/bigger, aiming = tiny and
	# quick-settling, firing = strong. In the air: fast change to idle values.
	if gameData.isGrounded:

		if gameData.freeze:
			targetFrequency = 0.2
			targetAmplitude = 0.05
			targetLerpSpeed = 2.0

		else:

			if gameData.isIdle:
				targetFrequency = 0.2
				targetAmplitude = 0.05
				targetLerpSpeed = 2.0

			if gameData.isWalking:
				targetFrequency = 1.0
				targetAmplitude = 0.04
				targetLerpSpeed = 2.0

			if gameData.isRunning:
				targetFrequency = 2.0
				targetAmplitude = 0.08
				targetLerpSpeed = 2.0

			if gameData.isCrouching && gameData.isMoving:
				targetFrequency = 1.0
				targetAmplitude = 0.05
				targetLerpSpeed = 2.0

			if gameData.isAiming:
				targetFrequency = 0.5
				targetAmplitude = 0.005
				targetLerpSpeed = 4.0

			if gameData.isFiring:
				targetFrequency = 4.0
				targetAmplitude = 0.02
				targetLerpSpeed = 1.0
	else:
		targetFrequency = 0.2
		targetAmplitude = 0.05
		targetLerpSpeed = 50.0


	# Tired arms: the lower armStamina, the larger the multiplier (up to 3x), so held aim trembles more.
	if gameData.isAiming && !gameData.isFiring:
		var armInversion = inverse_lerp(100, 0, gameData.armStamina)
		armMultiplier = 1 + armInversion * 2.0
	else:
		armMultiplier = 1.0


	# Ease the real frequency/amplitude toward the targets, then scroll the noise and sample x/y/z values.
	finalFrequency = lerp(finalFrequency, targetFrequency * armMultiplier, delta * targetLerpSpeed)
	var steadiness = 1.0 if gameData.isAiming else gunPose.hip_drift  # LONE-ASSET
	finalAmplitude = lerp(finalAmplitude, targetAmplitude * armMultiplier * steadiness, delta * targetLerpSpeed)
	var weaponScrollOffset = delta * finalFrequency


	weaponNoiseOffset.x += weaponScrollOffset
	weaponNoiseOffset.y += weaponScrollOffset
	weaponNoiseOffset.z += weaponScrollOffset
	weaponNoise.x = noise.get_noise_2d(weaponNoiseOffset.x, 0.0)
	weaponNoise.y = noise.get_noise_2d(weaponNoiseOffset.y, 1.0)
	weaponNoise.z = noise.get_noise_2d(weaponNoiseOffset.z, 2.0)
	weaponNoise *= finalAmplitude
	# Apply the noise as a small rotation on this node.
	rotation.x = weaponNoise.x
	rotation.y = weaponNoise.y
	rotation.z = weaponNoise.z
