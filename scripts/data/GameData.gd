extends Resource
class_name GameData


# GAME STATE BLACKBOARD. Plain variables, no logic: other scripts read and write them.
# Think of it as one big shared status sheet. Each group below is a category.
# --- World / session ---
# Map names and mode toggles (inferred from names): which map, game mode toggles (menu, shelter, tutorial), difficulty, season, time of day, fog.
var zone: String
var currentMap: String
var previousMap: String
var menu = false
var shelter = false
var tutorial = false
var permadeath = false
var flycam = false
var difficulty = 1
var season = 1
var TOD = 1
var fog = false


# --- Vitals ---
# Player stats 0-100. Stamina has two: bodyStamina (name suggests running; not traced) and armStamina (steady aim; low value makes Noise.gd shake more).
var health = 100.0
var energy = 100.0
var hydration = 100.0
var mental = 100.0
var temperature = 100.0
var oxygen = 100.0
var bodyStamina = 100.0
var armStamina = 100.0


# --- Reputation ---
# Standing with the game factions/traders (meaning inferred from the name; not traced).
var reputation = 100.0


# --- Cat companion ---
# Health and status of the cat the player can adopt.
var cat = 100.0
var catFound = false
var catDead = false
var catFeeder = false


# --- Status effects ---
# True while the player suffers this condition (injury, hunger, poison...).
var overweight = false
var starvation = false
var dehydration = false
var bleeding = false
var fracture = false
var burn = false
var frostbite = false
var insanity = false
var poisoning = false
var rupture = false
var headshot = false


# --- Player position / input ---
# Latest movement input and positions, shared so AI and effects can find the player.
var inputDirection = Vector2.ZERO
var cameraPosition = Vector3.ZERO
var playerPosition = Vector3.ZERO
var playerVector = Vector3.ZERO


# --- Camera and look settings ---
# baseFOV = normal field of view; aimFOV = target FOV while aiming (WeaponRig.ADS sets it);
# isScoped = looking through a magnified scope; headbob and the three sensitivities scale motion/mouse speed.
var baseFOV = 70.0
var aimFOV = 70.0
var isScoped = false
var headbob = 1.0
var lookSensitivity = 1.0
var aimSensitivity = 1.0
var scopeSensitivity = 1.0


# --- UI open flags and control options ---
# Which menus are open and the player-chosen control modes (e.g. aimMode 1 = hold to aim, 2 = toggle).
var settings = false
var interface = false
var decor = false
var magnet = false
var mouseMode = 1
var sprintMode = 1
var leanMode = 1
var aimMode = 1
var musicPreset = 1


# --- Interaction feedback ---
# What the HUD shows when the player points at something interactive.
var tooltip = null
var interaction = false
var transition = false
var indicator = false


# --- Environment zones ---
# Environment flags: indoors, near a heat source, at a workbench (inferred from names; not traced).
var indoor = false
var heat = false
var PRX_Heat = false
var PRX_Workbench = false


# --- Weapon / equipment state ---
# Which slot is equipped, the gun's action type, stance (weaponPosition 1 low, 2 high), fire mode
# (1 semi, 2 auto), jam flag, scope picture-in-picture setting, flashlight and night vision.
# Read by Handling.gd, WeaponRig.gd, Optic.gd.
var primary = false
var secondary = false
var knife = false
var grenade1 = false
var grenade2 = false
var weaponAction: String
var weaponPosition = 1
var inspectPosition = 1
var firemode = 1
var jammed = false
var PIP = false
var secondaryOptic = false
var flashlight = false
var NVG = false


# --- Movement and activity flags (is*) ---
# One boolean per thing the player is doing right now. The rig scripts mostly react to these.
# freeze = pause all rig logic (menus, cutscenes). Written by the player controller
# (in the sandbox: scripts/player/Controller.gd) and by WeaponRig.gd (isFiring, isReloading...).
var freeze = false
var vehicle = false
var isDead = false
var isGrounded = false
var isFalling = false
var isFlying = false
var isWater = false
var isSwimming = false
var isSubmerged = false
var isIdle = false
var isMoving = false
var isWalking = false
var isRunning = false
var isCrouching = false
var isAiming = false
var isCanted = false
var isFiring = false
var isColliding = false
var isReloading = false
var isInspecting = false
var isInserting = false
var isChecking = false
var isClearing = false
var isDrawing = false
var isDragging = false
var isBurning = false
var isPoisoning = false
var isRazor = false
var isOccupied = false
var isCrafting = false
var isTrading = false
var isTransitioning = false
var isCaching = false
var isPlacing = false
var isSleeping = false
var isDrunk = false


# --- One-frame triggers and surface ---
# Short triggers: Controller.gd holds jump / land / crouch / stand true for 0.1 s (a few frames) and then
# clears them; damage is set by Character.gd. Impulse.gd and Damage.gd react. surface = ground type underfoot.
var surface: String
var jump = false
var land = false
var crouch = false
var stand = false
var damage = false
var impact = false


# --- Lean blocking ---
# True when a wall stops the player leaning left/right.
var leanLBlocked = false
var leanRBlocked = false


# --- Rendering ---
# True when running in the simple (Compatibility) renderer.
var compatibility = false

# Reset(): put every variable above back to its starting value (new game / load).
# Keep this list in sync with the variables above.
func Reset():

	zone = ""
	currentMap = ""
	previousMap = ""
	menu = false
	shelter = false
	tutorial = false
	permadeath = false
	flycam = false
	difficulty = 1
	season = 1
	TOD = 1
	fog = false


	health = 100.0
	energy = 100.0
	hydration = 100.0
	mental = 100.0
	temperature = 100.0
	oxygen = 100.0
	bodyStamina = 100.0
	armStamina = 100.0

	cat = 100.0
	catFound = false
	catDead = false
	catFeeder = false


	overweight = false
	starvation = false
	dehydration = false
	bleeding = false
	fracture = false
	burn = false
	frostbite = false
	insanity = false
	poisoning = false
	rupture = false
	headshot = false


	inputDirection = Vector2.ZERO
	cameraPosition = Vector3.ZERO
	playerPosition = Vector3.ZERO
	playerVector = Vector3.ZERO


	baseFOV = 70.0
	aimFOV = 70.0
	isScoped = false
	headbob = 1.0
	lookSensitivity = 1.0
	aimSensitivity = 1.0
	scopeSensitivity = 1.0


	settings = false
	interface = false
	decor = false
	magnet = false
	mouseMode = 1
	sprintMode = 1
	leanMode = 1
	aimMode = 1
	musicPreset = 1


	tooltip = ""
	interaction = false
	transition = false
	indicator = false


	indoor = false
	heat = false
	PRX_Heat = false
	PRX_Workbench = false


	primary = false
	secondary = false
	knife = false
	grenade1 = false
	grenade2 = false
	weaponAction = ""
	weaponPosition = 1
	inspectPosition = 1
	firemode = 1
	jammed = false
	PIP = false
	secondaryOptic = false
	flashlight = false
	NVG = false


	freeze = false
	vehicle = false
	isDead = false
	isGrounded = false
	isFalling = false
	isFlying = false
	isWater = false
	isSwimming = false
	isSubmerged = false
	isIdle = false
	isMoving = false
	isWalking = false
	isRunning = false
	isCrouching = false
	isAiming = false
	isCanted = false
	isFiring = false
	isColliding = false
	isReloading = false
	isInspecting = false
	isInserting = false
	isChecking = false
	isClearing = false
	isDrawing = false
	isDragging = false
	isBurning = false
	isPoisoning = false
	isRazor = false
	isOccupied = false
	isCrafting = false
	isTrading = false
	isTransitioning = false
	isCaching = false
	isPlacing = false
	isSleeping = false
	isDrunk = false


	surface = ""
	jump = false
	land = false
	crouch = false
	stand = false
	damage = false
	impact = false


	leanLBlocked = false
	leanRBlocked = false


	compatibility = false
