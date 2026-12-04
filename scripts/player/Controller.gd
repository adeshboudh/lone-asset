extends CharacterBody3D
class_name Controller
# CONTROLLER (original game script). The player's body: mouse look, walking, sprinting, crouching,
# jumping, falling, swimming, headbob, surface detection and footsteps. Every physics tick it reads input,
# moves the body and writes the GameData flags (isMoving, isRunning, jump, land...) the gun and camera read.
# Points to: scenes/core.tscn (node Controller and its children), resources/GameData.tres,
# resources/AudioLibrary.tres (which sound event each name means) and AudioInstance2D.tscn (plays one),
# stand_ins/Character.gd (child node Character), ../Camera/Manager (the gun's mount).
# Copied from the original Scripts/Controller.gd. Changed lines are marked SANDBOX EDIT.


# GameData is the shared blackboard; the Play... functions take a sound event from audioLibrary and hand it to a
# new audioInstance2D node.
var gameData = preload("res://resources/GameData.tres")
var audioLibrary = preload("res://resources/AudioLibrary.tres")
var audioInstance2D = preload("res://resources/AudioInstance2D.tscn")


# Child nodes. The camera hangs at the end of Pelvis > Riser > Head > Bob > Impulse > Damage > Noise,
# and each of those adds its own motion. rigManager holds the gun and belongs to the follow camera.
@onready var pelvis = $Pelvis
@onready var head = $Pelvis / Riser / Head
@onready var bob = $Pelvis / Riser / Head / Bob
@onready var camera = $Pelvis / Riser / Head / Bob / Impulse / Damage / Noise / Camera
@onready var character = $Character
@onready var rigManager = $"../Camera/Manager"


# The two body capsules (only one is on) and the four sense rays.
@onready var standCollider = $Stand
@onready var crouchCollider = $Crouch


@onready var above = $Raycasts / Above
@onready var below = $Raycasts / Below
@onready var left = $Raycasts / Left
@onready var right = $Raycasts / Right


# Speeds in metres per second. currentSpeed eases toward the one for the current state.
var currentSpeed = 0.0
var walkSpeed = 2.5
var sprintSpeed = 5.0
var crouchSpeed = 1.0
var swimSpeed = 2.0
var lerpSpeed = 5.0
var inertia = 1.0


# Headbob: how fast and how far the view bobs in each state.
const headbobWalkSpeed = 10.0
const headbobSprintSpeed = 20.0
const headbobCrouchSpeed = 8.0
const headbobSwimSpeed = 6.0
const headbobWalkIntensity = 0.02
const headbobSprintIntensity = 0.05
const headbobCrouchIntensity = 0.02
const headbobSwimIntensity = 0.02
var headbobIndex = 0.0
var headbobIntensity = 0.0
var headbobVector = Vector2.ZERO
var canStep = false


var mouseSensitivity = 0.1
var requireCapture = true   # SANDBOX EDIT: tests turn this off (no window can capture the mouse there)
var movementDirection = Vector3.ZERO
var inputDirection = Vector2.ZERO


# Jump strength, air control, gravity multiplier.
var jumpVelocity = 7.0
var jumpControl = 8.0
var velocityMultiplier = 1.0
# Gravity and fall damage height.
var gravityMultiplier = 2.0
var lastVelocity = Vector3.ZERO


# Timers that keep the jump / land / crouch / stand triggers on for a short time.
var jumpImpulse = 0.0
var jumpImpulseTimer = 0.0
var landImpulse = 0.0
var landImpulseTimer = 0.0
var crouchImpulse = 0.0
var crouchImpulseTimer = 0.0
var standImpulse = 0.0
var standImpulseTimer = 0.0
var hasJumped = false
var hasLanded = true


# Surface scan: every scanCycle seconds.
var surface
var scanTimer = 0.0
var scanCycle = 0.2


var sprintToggle = false


var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
var fallStartLevel = 0.0;
var fallThreshold = 5.0;

# _ready(): start standing (tall capsule on), pelvis at 1 m, mouse captured.
func _ready():
	gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
	gameData.isFlying = false
	pelvis.position.y = 1.0
	standCollider.disabled = false
	crouchCollider.disabled = true
	# LONE-ASSET SEAM (Task 4): the guard stack reads health/exposure here.
	# get_node_or_null: the nodes are attached at runtime by
	# PlayerDamageBridge.ensure_on (arena spawn / tests), so the verbatim
	# scene (and the -s sandbox suites, which compile without autoload
	# singletons) run without them.
	health = get_node_or_null("HealthComponent")
	exposure = get_node_or_null("ExposureComponent")

	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	lastVelocity.y = 0.0

# _input(): mouse look. Left/right turns the whole body, up/down tilts only the Head (limited to
# straight up and down). Sensitivity depends on the state: scoped, aiming or free look. mouseMode 2
# inverts up/down.
func _input(event):

	if gameData.freeze || gameData.isCaching: return

	# SANDBOX EDIT: Esc frees the mouse on the range, and a free mouse must not turn the view.
	if requireCapture && Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return


	if event is InputEventMouseMotion && !gameData.freeze:
		if gameData.isAiming && gameData.isScoped:
			if gameData.mouseMode == 2:
				rotate_y(deg_to_rad( - event.relative.x * clampf(gameData.scopeSensitivity, 0.1, 2.0) / 10))
				head.rotate_x(deg_to_rad(event.relative.y * clampf(gameData.scopeSensitivity, 0.1, 2.0) / 10))
				head.rotation.x = clamp(head.rotation.x, deg_to_rad(-90), deg_to_rad(90))
			else:
				rotate_y(deg_to_rad( - event.relative.x * clampf(gameData.scopeSensitivity, 0.1, 2.0) / 10))
				head.rotate_x(deg_to_rad( - event.relative.y * clampf(gameData.scopeSensitivity, 0.1, 2.0) / 10))
				head.rotation.x = clamp(head.rotation.x, deg_to_rad(-90), deg_to_rad(90))
		else:
			if gameData.isAiming:
				if gameData.mouseMode == 2:
					rotate_y(deg_to_rad( - event.relative.x * clampf(gameData.aimSensitivity, 0.1, 2.0) / 10))
					head.rotate_x(deg_to_rad(event.relative.y * clampf(gameData.aimSensitivity, 0.1, 2.0) / 10))
					head.rotation.x = clamp(head.rotation.x, deg_to_rad(-90), deg_to_rad(90))
				else:
					rotate_y(deg_to_rad( - event.relative.x * clampf(gameData.aimSensitivity, 0.1, 2.0) / 10))
					head.rotate_x(deg_to_rad( - event.relative.y * clampf(gameData.aimSensitivity, 0.1, 2.0) / 10))
					head.rotation.x = clamp(head.rotation.x, deg_to_rad(-90), deg_to_rad(90))
			else:
				if gameData.mouseMode == 2:
					rotate_y(deg_to_rad( - event.relative.x * clampf(gameData.lookSensitivity, 0.1, 2.0) / 10))
					head.rotate_x(deg_to_rad(event.relative.y * clampf(gameData.lookSensitivity, 0.1, 2.0) / 10))
					head.rotation.x = clamp(head.rotation.x, deg_to_rad(-90), deg_to_rad(90))
				else:
					rotate_y(deg_to_rad( - event.relative.x * clampf(gameData.lookSensitivity, 0.1, 2.0) / 10))
					head.rotate_x(deg_to_rad( - event.relative.y * clampf(gameData.lookSensitivity, 0.1, 2.0) / 10))
					head.rotation.x = clamp(head.rotation.x, deg_to_rad(-90), deg_to_rad(90))

# _physics_process(): the main loop, 60 times a second. Picks flying, swimming or normal movement, calls
# each step in order, then reads the movement keys for the next tick.
func _physics_process(delta):

	if gameData.isCaching: return


	gameData.playerPosition = global_transform.origin
	gameData.playerVector = - camera.global_basis.z


	if gameData.isFlying:
		Fly()
	elif gameData.isSwimming:
		Swim(delta)
		Headbob(delta)
	else:
		SurfaceDetection(delta)
		Movement(delta)
		Inertia(delta)
		Gravity(delta)
		Falling()
		Landing(delta)
		Crouch(delta)
		Jump(delta)
		JumpImpulse(delta)
		LandImpulse(delta)
		CrouchImpulse(delta)
		StandImpulse(delta)
		Headbob(delta)
		MovementStates(delta)


	SwimDetection()


	if gameData.freeze || gameData.vehicle:
		inputDirection = Vector2.ZERO
		currentSpeed = lerp(currentSpeed, 0.0, delta * 5.0)
		return

	InputDirection(delta)



# InputDirection(): read the movement keys as a 2D vector (x = left/right, y = forward/backward,
# forward is negative).
func InputDirection(_delta):

	inputDirection = Input.get_vector("left", "right", "forward", "backward")
	gameData.inputDirection = inputDirection

# MovementStates(): decide idle / walking / running / crouched and ease currentSpeed toward that speed.
# sprintMode 1 = hold Shift, 2 = Shift toggles.
func MovementStates(delta):

	if !gameData.isMoving:
		gameData.isIdle = true
	else:
		gameData.isIdle = false


	if inputDirection != Vector2.ZERO:
		gameData.isMoving = true


		if gameData.isCrouching:


			if gameData.sprintMode == 2 && Input.is_action_just_pressed("sprint"):
				sprintToggle = !sprintToggle

			gameData.isCrouching = true
			gameData.isWalking = false
			gameData.isRunning = false
			currentSpeed = lerp(currentSpeed, crouchSpeed, delta * 2.5)


		else:


			if gameData.sprintMode == 1:


				if Input.is_action_pressed("sprint"):
					currentSpeed = lerp(currentSpeed, sprintSpeed, delta * 1.0)
					gameData.isWalking = false
					gameData.isRunning = true
					gameData.isCrouching = false


				else:
					currentSpeed = lerp(currentSpeed, walkSpeed, delta * 2.5)
					gameData.isWalking = true
					gameData.isRunning = false
					gameData.isCrouching = false


			elif gameData.sprintMode == 2:


				if Input.is_action_just_pressed("sprint"):
					sprintToggle = !sprintToggle


				if sprintToggle:
					currentSpeed = lerp(currentSpeed, sprintSpeed, delta * 1.0)
					gameData.isRunning = true
					gameData.isWalking = false
					gameData.isCrouching = false


				else:
					currentSpeed = lerp(currentSpeed, walkSpeed, delta * 2.5)
					gameData.isWalking = true
					gameData.isRunning = false
					gameData.isCrouching = false


	else:
		currentSpeed = lerp(currentSpeed, 0.0, delta * 5.0)
		gameData.isMoving = false
		gameData.isWalking = false
		gameData.isRunning = false


		if gameData.sprintMode == 2 && Input.is_action_just_pressed("sprint"):
			sprintToggle = !sprintToggle

# Movement(): turn the input into a world direction (eased, weaker control in the air) and move the body.
# Overweight or fracture slow it; razor wire shakes it.
func Movement(delta):

	if is_on_floor():
		gameData.isGrounded = true
		velocityMultiplier = 1.0
		movementDirection = lerp(movementDirection, (transform.basis * Vector3(inputDirection.x, 0, inputDirection.y)).normalized(), delta * lerpSpeed)

	else:
		gameData.isGrounded = false
		velocityMultiplier = 0.8
		if inputDirection != Vector2.ZERO:
			movementDirection = lerp(movementDirection, (transform.basis * Vector3(inputDirection.x, 0, inputDirection.y)).normalized(), delta * lerpSpeed / jumpControl)

	if movementDirection:
		if gameData.overweight || gameData.fracture:
			velocity.x = movementDirection.x * (currentSpeed / 1.5 * velocityMultiplier * inertia)
			velocity.z = movementDirection.z * (currentSpeed / 1.5 * velocityMultiplier * inertia)
		else:
			velocity.x = movementDirection.x * (currentSpeed * velocityMultiplier * inertia)
			velocity.z = movementDirection.z * (currentSpeed * velocityMultiplier * inertia)
	else:
		velocity.x = 0.0
		velocity.z = 0.0


	if gameData.isRazor:
		velocity.x = (velocity.x * 0.3) + randf_range(-1.0, 1.0)
		velocity.z = (velocity.z * 0.3) + randf_range(-1.0, 1.0)

	lastVelocity = velocity
	move_and_slide()

# Inertia(): a speed multiplier. Backward input (y > 0) is slower than forward.
func Inertia(delta):
	if gameData.isWalking:

		if inputDirection.y >= 0 && inputDirection.y < 0.5:
			inertia = lerp(inertia, 0.8, delta * 2.0)

		elif inputDirection.y > 0.5:
			inertia = lerp(inertia, 0.6, delta * 2.0)

		else:
			inertia = lerp(inertia, 1.0, delta * 2.0)

	elif gameData.isRunning:

		if inputDirection.y >= 0 && inputDirection.y < 0.5:
			inertia = lerp(inertia, 0.7, delta * 2.0)

		elif inputDirection.y > 0.5:
			inertia = lerp(inertia, 0.6, delta * 2.0)

		else:
			inertia = lerp(inertia, 1.0, delta * 2.0)
	else:
		inertia = lerp(inertia, 1.0, delta * 2.0)

# Crouch(): C toggles crouch if nothing is above: swaps the two capsules, starts the crouch or stand
# trigger and lowers or raises the Pelvis.
func Crouch(delta):
	if Input.is_action_just_pressed("crouch") && is_on_floor() && !above.is_colliding() && !gameData.freeze:
		gameData.isCrouching = !gameData.isCrouching

		if !gameData.isFlying:
			if gameData.isCrouching:
				crouchImpulse = 0.1
				standCollider.disabled = true
				crouchCollider.disabled = false
			else:
				standImpulse = 0.1
				standCollider.disabled = false
				crouchCollider.disabled = true

	if gameData.isCrouching:
		pelvis.position.y = lerp(pelvis.position.y, 0.5, delta * 5.0)
	else:
		pelvis.position.y = lerp(pelvis.position.y, 1.0, delta * 5.0)

# Jump(): jump from the floor (not while crouched); uses 10 stamina.
func Jump(_delta):

	if Input.is_action_just_pressed("jump") and is_on_floor() && !gameData.isCrouching && !gameData.freeze:
		hasJumped = true
		hasLanded = false

		if gameData.bodyStamina > 0:
			gameData.bodyStamina -= 10

		if gameData.overweight || gameData.fracture:
			velocity.y = jumpVelocity / 1.2
		else:
			velocity.y = jumpVelocity

		jumpImpulse = 0.1
		PlayFootstepJump()

# Headbob(): moves the Bob node in a wave while moving (faster when running). Each low-then-high pass of
# the wave plays one footstep.
func Headbob(delta):

	if gameData.isWalking:
		headbobIntensity = headbobWalkIntensity * gameData.headbob
		headbobIndex += headbobWalkSpeed * delta
	elif gameData.isRunning:
		headbobIntensity = headbobSprintIntensity * gameData.headbob
		headbobIndex += headbobSprintSpeed * delta
	elif gameData.isCrouching:
		headbobIntensity = headbobCrouchIntensity * gameData.headbob
		headbobIndex += headbobCrouchSpeed * delta
	elif gameData.isSwimming:
		headbobIntensity = headbobSwimIntensity * gameData.headbob
		headbobIndex += headbobSwimSpeed * delta


	if (is_on_floor() || gameData.isSwimming) && inputDirection != Vector2.ZERO:
		headbobVector.x = sin(headbobIndex / 2)
		headbobVector.y = sin(headbobIndex)
		bob.position.x = lerp(bob.position.x, headbobVector.x * headbobIntensity, delta * lerpSpeed)
		bob.position.y = lerp(bob.position.y, headbobVector.y * (headbobIntensity * 2), delta * lerpSpeed)
	else:
		bob.position.x = lerp(bob.position.x, 0.0, delta * lerpSpeed)
		bob.position.y = lerp(bob.position.y, 0.0, delta * lerpSpeed)


	if headbobVector.y < -0.5 && !canStep:
		canStep = true
	if headbobVector.y > 0.5 && canStep:

		if gameData.isSwimming:
			if gameData.isSubmerged:
				PlaySwimSubmerged()
				canStep = false
			else:
				PlaySwimSurface()
				canStep = false
		else:
			PlayFootstep()
			canStep = false



# StartSwim(): switch to swimming: put the gun away, use the low capsule.
func StartSwim():

	movementDirection = Vector3.ZERO
	lastVelocity = Vector3.ZERO


	if rigManager.has_method("ClearRig") && rigManager.get_child_count() != 0:   # SANDBOX EDIT: no RigManager here
		rigManager.ClearRig()
		rigManager.PlayUnequip()


	crouchImpulse = 0.1
	standCollider.disabled = true
	crouchCollider.disabled = false


	gameData.isSwimming = true
	gameData.isWalking = false
	gameData.isRunning = false

# EndSwim(): leave the water and restore the capsule.
func EndSwim():

	movementDirection = Vector3.ZERO
	lastVelocity = Vector3.ZERO


	if gameData.isCrouching:
		crouchImpulse = 0.1
		standCollider.disabled = true
		crouchCollider.disabled = false
	else:
		standImpulse = 0.1
		standCollider.disabled = false
		crouchCollider.disabled = true


	gameData.isSwimming = false

# Swim(): swimming movement: float at -3 m, move where the camera looks.
func Swim(delta):

	gameData.isWalking = false
	gameData.isRunning = false
	fallStartLevel = global_position.y

	if hasJumped || gameData.isFalling:
		PlayFootstepLand()
		velocity.y = velocity.y * 0.5
		gameData.isFalling = false
		hasJumped = false


	if position.y > -3.0:
		position.y = lerp(position.y, -3.0, delta * 2.0)


	pelvis.position.y = lerp(pelvis.position.y, 0.5, delta * 2.0)


	if gameData.overweight || gameData.fracture:
		swimSpeed = 1.0
	else:
		swimSpeed = 2.0


	if head.rotation_degrees.x > 0 && position.y > -3.0:
		velocity = lerp(velocity, global_basis * Vector3(inputDirection.x, 0, inputDirection.y) * swimSpeed, delta)
	else:
		velocity = lerp(velocity, camera.global_basis * Vector3(inputDirection.x, 0, inputDirection.y) * swimSpeed, delta)


	if inputDirection == Vector2.ZERO:
		velocity = lerp(velocity, Vector3.ZERO, delta)
		gameData.isMoving = false
	else:
		gameData.isMoving = true

	move_and_slide()

# Fly(): debug free flight (GameData.isFlying): E/Q up and down, Shift fast, Ctrl slow.
func Fly():
	var flySpeed: float
	var heightVector: float
	gameData.isFalling = false
	fallStartLevel = global_position.y


	if Input.is_key_pressed(KEY_SHIFT):
		flySpeed = 100.0
	elif Input.is_key_pressed(KEY_CTRL):
		flySpeed = 0.5
	else:
		flySpeed = 1.0


	if Input.is_key_pressed(KEY_E):
		heightVector = 1.0
	if Input.is_key_pressed(KEY_Q):
		heightVector = -1.0


	velocity = camera.global_basis * Vector3(inputDirection.x, heightVector, inputDirection.y) * flySpeed


	if inputDirection == Vector2.ZERO && !Input.is_action_pressed("lean_L") && !Input.is_action_pressed("lean_R"):
		heightVector = 0.0
		velocity = Vector3.ZERO

	move_and_slide()



# Gravity(): fall twice as fast as the project's gravity setting.
func Gravity(delta):
	if !is_on_floor():
		velocity.y -= gravity * delta * gravityMultiplier

# Falling(): remember where a fall started; on landing from more than fallThreshold (5 m) call
# Character.FallDamage().
func Falling():
	if is_on_floor():
		if gameData.isFalling:
			gameData.isFalling = false


			if global_position.y < fallStartLevel - fallThreshold:
				character.FallDamage(fallStartLevel - global_position.y)
				print("FALL " + str(fallStartLevel - global_position.y))

				if !hasJumped:
					hasJumped = true
					hasLanded = false


			if global_position.y < fallStartLevel - 0.5:
				if !hasJumped:
					hasJumped = true
					hasLanded = false
	else:
		if !gameData.isFalling:
			gameData.isFalling = true
			fallStartLevel = global_position.y

# Landing(): after a jump or drop, start the land trigger and play the landing sound.
func Landing(_delta):
	if is_on_floor():
		if lastVelocity.y < 0.0 && hasJumped:
			landImpulse = 0.1

			if !hasLanded:
				PlayFootstepLand()

			hasLanded = true
			hasJumped = false



# JumpImpulse(): keeps GameData.jump true for jumpImpulse (0.1 s). Impulse.gd reacts to it.
func JumpImpulse(delta):
	if jumpImpulseTimer < jumpImpulse:
		gameData.jump = true
		jumpImpulseTimer += delta
	else:
		gameData.jump = false
		jumpImpulseTimer = 0.0
		jumpImpulse = 0.0

# LandImpulse(): the same for GameData.land.
func LandImpulse(delta):
	if landImpulseTimer < landImpulse:
		gameData.land = true
		landImpulseTimer += delta
	else:
		gameData.land = false
		landImpulseTimer = 0.0
		landImpulse = 0.0

# CrouchImpulse(): the same for GameData.crouch.
func CrouchImpulse(delta):
	if crouchImpulseTimer < crouchImpulse:
		gameData.crouch = true
		crouchImpulseTimer += delta
	else:
		gameData.crouch = false
		crouchImpulseTimer = 0.0
		crouchImpulse = 0.0

# StandImpulse(): the same for GameData.stand.
func StandImpulse(delta):
	if standImpulseTimer < standImpulse:
		gameData.stand = true
		standImpulseTimer += delta
	else:
		gameData.stand = false
		standImpulseTimer = 0.0
		standImpulse = 0.0



# SwimDetection(): start or stop swimming from the water flag and the height.
func SwimDetection():

	if !gameData.isSwimming && gameData.isWater && position.y < -2.5:
		StartSwim()

	elif gameData.isSwimming && position.y > -2.2:
		EndSwim()

# SurfaceDetection(): five times a second, ask the body under the feet for its `surface` (see
# scripts/range/Surface.gd) and check for walls left and right that block leaning.
func SurfaceDetection(delta):

	scanTimer += delta


	if scanTimer > scanCycle:

		if below.is_colliding():

			surface = below.get_collider().get("surface")

			if surface == "Grass": gameData.surface = "Grass"
			elif surface == "Dirt": gameData.surface = "Dirt"
			elif surface == "Asphalt": gameData.surface = "Asphalt"
			elif surface == "Rock": gameData.surface = "Rock"
			elif surface == "Wood": gameData.surface = "Wood"
			elif surface == "Metal": gameData.surface = "Metal"
			elif surface == "Concrete": gameData.surface = "Concrete"
			elif surface == "Generic": gameData.surface = "Generic"
			else: gameData.surface = "Generic"


		if left.is_colliding(): gameData.leanLBlocked = true
		else: gameData.leanLBlocked = false

		if right.is_colliding(): gameData.leanRBlocked = true
		else: gameData.leanRBlocked = false


		scanTimer = 0.0



# PlayFootstep(): play the step sound for the surface and season (plus gear and razor wire sounds).
func PlayFootstep():

	var footstep = audioInstance2D.instantiate()
	add_child(footstep)


	if character.heavyGear && randi_range(1, 2) == 1: PlayMovementGear()


	if gameData.isRazor:
		var razor = audioInstance2D.instantiate()
		add_child(razor)
		razor.PlayInstance(audioLibrary.footstepRazor)


	if gameData.isWater:
		footstep.PlayInstance(audioLibrary.footstepWater)
	else:
		if gameData.season == 1:
			if gameData.surface == "Grass": footstep.PlayInstance(audioLibrary.footstepGrass)
			elif gameData.surface == "Dirt": footstep.PlayInstance(audioLibrary.footstepDirt)
			elif gameData.surface == "Wood": footstep.PlayInstance(audioLibrary.footstepWood)
			elif gameData.surface == "Metal": footstep.PlayInstance(audioLibrary.footstepMetal)
			elif gameData.surface == "Concrete": footstep.PlayInstance(audioLibrary.footstepConcrete)
			elif gameData.surface == "Generic": footstep.PlayInstance(audioLibrary.footstepGeneric)
			else: footstep.PlayInstance(audioLibrary.footstepGeneric)
		elif gameData.season == 2:
			if gameData.surface == "Grass": footstep.PlayInstance(audioLibrary.footstepSnow)
			elif gameData.surface == "Dirt": footstep.PlayInstance(audioLibrary.footstepSnow)
			elif gameData.surface == "Wood": footstep.PlayInstance(audioLibrary.footstepWood)
			elif gameData.surface == "Metal": footstep.PlayInstance(audioLibrary.footstepMetal)
			elif gameData.surface == "Concrete": footstep.PlayInstance(audioLibrary.footstepConcrete)
			elif gameData.surface == "Generic": footstep.PlayInstance(audioLibrary.footstepGeneric)
			else: footstep.PlayInstance(audioLibrary.footstepGeneric)

# PlayFootstepJump(): the take-off sound, with cloth and gear noise.
func PlayFootstepJump():

	var footstep = audioInstance2D.instantiate()
	add_child(footstep)


	PlayMovementCloth()
	if character.heavyGear: PlayMovementGear()


	if gameData.isWater:
		footstep.PlayInstance(audioLibrary.footstepWater)
	else:
		if gameData.season == 1:
			if gameData.surface == "Grass": footstep.PlayInstance(audioLibrary.footstepGrass)
			elif gameData.surface == "Dirt": footstep.PlayInstance(audioLibrary.footstepDirt)
			elif gameData.surface == "Wood": footstep.PlayInstance(audioLibrary.footstepWood)
			elif gameData.surface == "Metal": footstep.PlayInstance(audioLibrary.footstepMetal)
			elif gameData.surface == "Concrete": footstep.PlayInstance(audioLibrary.footstepConcrete)
			elif gameData.surface == "Generic": footstep.PlayInstance(audioLibrary.footstepGeneric)
			else: footstep.PlayInstance(audioLibrary.footstepGeneric)
		elif gameData.season == 2:
			if gameData.surface == "Grass": footstep.PlayInstance(audioLibrary.footstepSnow)
			elif gameData.surface == "Dirt": footstep.PlayInstance(audioLibrary.footstepSnow)
			elif gameData.surface == "Wood": footstep.PlayInstance(audioLibrary.footstepWood)
			elif gameData.surface == "Metal": footstep.PlayInstance(audioLibrary.footstepMetal)
			elif gameData.surface == "Concrete": footstep.PlayInstance(audioLibrary.footstepConcrete)
			elif gameData.surface == "Generic": footstep.PlayInstance(audioLibrary.footstepGeneric)
			else: footstep.PlayInstance(audioLibrary.footstepGeneric)

# PlayFootstepLand(): the landing sound for the surface.
func PlayFootstepLand():

	var footstep = audioInstance2D.instantiate()
	add_child(footstep)


	PlayMovementCloth()
	if character.heavyGear: PlayMovementGear()


	if gameData.isWater:
		footstep.PlayInstance(audioLibrary.footstepWaterLand)
	else:
		if gameData.season == 1:
			if gameData.surface == "Grass": footstep.PlayInstance(audioLibrary.footstepGrassLand)
			elif gameData.surface == "Dirt": footstep.PlayInstance(audioLibrary.footstepDirtLand)
			elif gameData.surface == "Wood": footstep.PlayInstance(audioLibrary.footstepWoodLand)
			elif gameData.surface == "Metal": footstep.PlayInstance(audioLibrary.footstepMetalLand)
			elif gameData.surface == "Concrete": footstep.PlayInstance(audioLibrary.footstepConcreteLand)
			elif gameData.surface == "Generic": footstep.PlayInstance(audioLibrary.footstepGenericLand)
			else: footstep.PlayInstance(audioLibrary.footstepGenericLand)
		elif gameData.season == 2:
			if gameData.surface == "Grass": footstep.PlayInstance(audioLibrary.footstepSnowLand)
			elif gameData.surface == "Dirt": footstep.PlayInstance(audioLibrary.footstepSnowLand)
			elif gameData.surface == "Wood": footstep.PlayInstance(audioLibrary.footstepWoodLand)
			elif gameData.surface == "Metal": footstep.PlayInstance(audioLibrary.footstepMetalLand)
			elif gameData.surface == "Concrete": footstep.PlayInstance(audioLibrary.footstepConcreteLand)
			elif gameData.surface == "Generic": footstep.PlayInstance(audioLibrary.footstepGenericLand)
			else: footstep.PlayInstance(audioLibrary.footstepGenericLand)

# PlaySwimSurface(): swim stroke at the surface.
func PlaySwimSurface():
	var swimSurface = audioInstance2D.instantiate()
	add_child(swimSurface)
	swimSurface.PlayInstance(audioLibrary.swimSurface)

# PlaySwimSubmerged(): swim stroke under water.
func PlaySwimSubmerged():
	var swimSubmerged = audioInstance2D.instantiate()
	add_child(swimSubmerged)
	swimSubmerged.PlayInstance(audioLibrary.swimSubmerged)

# PlayMovementCloth(): clothing rustle.
func PlayMovementCloth():
	var movementCloth = audioInstance2D.instantiate()
	add_child(movementCloth)
	movementCloth.PlayInstance(audioLibrary.movementCloth)

# PlayMovementGear(): heavy equipment rattle.
func PlayMovementGear():
	var movementGear = audioInstance2D.instantiate()
	add_child(movementGear)
	movementGear.PlayInstance(audioLibrary.movementGear)

# --- LONE-ASSET SEAM (Task 4; Task 5 owns the real perception mapping) --------
# The guard stack was retyped off the retired Player class onto this body, so
# the surface it reads lives here: health/exposure (objects), is_crouched and
# is_sprinting (stance), horizontal_speed, and perception_points() (vision
# sample points that follow the stand/crouch capsule). Guard rules are unchanged.
# health/exposure stay UNTYPED on purpose: naming the HealthComponent /
# ExposureComponent classes here would force compiling them (and the EventBus /
# Log autoload singletons they use) in the -s sandbox suites, which compile
# without autoloads. They hold those components at runtime (arena/tests attach
# them via PlayerDamageBridge.ensure_on); the typed guard-side access still
# resolves through the components' own classes.

var health  # HealthComponent at runtime (PlayerDamageBridge.ensure_on).
var exposure  # ExposureComponent at runtime (PlayerDamageBridge.ensure_on).

var is_crouched: bool:
	get:
		return gameData.isCrouching
var is_sprinting: bool:
	get:
		return gameData.isRunning
var horizontal_speed: float:
	get:
		return Vector2(velocity.x, velocity.z).length()

# The sandbox capsule sizes (core.tscn Capsule_stand h1.85 / Capsule_crouch
# h1.2, radius 0.3): head, chest and feet points for the vision checks.
func perception_points() -> PackedVector3Array:
	var top: float = 1.2 if gameData.isCrouching else 1.85
	var base: Vector3 = global_position
	return PackedVector3Array([
		base + Vector3(0.0, top, 0.0),
		base + Vector3(0.0, top * 0.5, 0.0),
		base + Vector3(0.0, 0.1, 0.0),
	])
