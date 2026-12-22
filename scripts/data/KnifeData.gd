# Sibling of WeaponData: item data for another rig type. Copied only because scripts/rig/Handling.gd
# type-checks against it (data is KnifeData / GrenadeData / FishingData). Not used otherwise yet.
extends ItemData
class_name KnifeData

@export_group("Parameters")
@export var damage = 0.0
@export var collisionSize = Vector3.ZERO

@export_group("Audio")
@export var slash: AudioEvent
@export var stab: AudioEvent

@export_group("Handling")
@export var highPosition = Vector3.ZERO
@export var highRotation = Vector3.ZERO
@export var lowPosition = Vector3.ZERO
@export var lowRotation = Vector3.ZERO
@export var inspectPosition = Vector3.ZERO
@export var inspectRotation = Vector3.ZERO
@export var collisionPosition = Vector3.ZERO
@export var collisionRotation = Vector3.ZERO
