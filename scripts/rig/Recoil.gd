extends Node3D
# RECOIL (6th and innermost layer, parent of Holder > model). WeaponRig.gd calls ApplyRecoil()
# on every shot; this script then eases the gun back to rest each frame.
# Numbers come from WeaponData (weapons/ak12/AK-12.tres Recoil group):
#   verticalRecoil / horizontalRecoil = rotation kick (x pitch, random y yaw)
#   kick = push back along z;  kickPower / rotationPower = speed toward the kick
#   kickRecovery / rotationRecovery   = speed back to rest
# Reads owner.data from the rig root script. GameData.firemode == 1 (semi) gets full vertical kick,
# anything else (auto) half.


var gameData = preload("res://resources/GameData.tres")

# data = WeaponData (recoil numbers). currentKick/currentRotation = the recoil impulse still being applied.
var data: Resource
var currentKick = Vector3.ZERO
var currentRotation = Vector3.ZERO

# _ready(): get the weapon data from the rig root.
func _ready():
	data = owner.data  # WeaponData from the rig root

# _physics_process(): every tick, let the recoil relax. Paused while frozen or in free camera.
func _physics_process(delta):
	if gameData.freeze || gameData.flycam:
		return

	CalculateRecoil(delta)

# CalculateRecoil(): two eases per axis group. First the stored impulse decays toward zero (…Recovery speed),
# then the node moves toward the impulse (…Power speed). Fast power + slower recovery = a quick snap and a smooth return.
func CalculateRecoil(delta):
	currentRotation = lerp(currentRotation, Vector3.ZERO, delta * data.rotationRecovery)
	rotation = lerp(rotation, currentRotation, delta * data.rotationPower)

	currentKick = lerp(currentKick, Vector3.ZERO, delta * data.kickRecovery)
	position = lerp(position, currentKick, delta * data.kickPower)

# ApplyRecoil(): called by WeaponRig.gd on each shot. Sets the impulse: pitch up (verticalRecoil, halved in
# auto), random yaw within horizontalRecoil, and a push straight back (kick).
func ApplyRecoil():
	if gameData.firemode == 1:
		currentRotation = Vector3( - data.verticalRecoil, randf_range( - data.horizontalRecoil, data.horizontalRecoil), 0.0)
	else:
		currentRotation = Vector3( - data.verticalRecoil / 2, randf_range( - data.horizontalRecoil, data.horizontalRecoil), 0.0)
	currentKick = Vector3(0.0, 0.0, - data.kick)
