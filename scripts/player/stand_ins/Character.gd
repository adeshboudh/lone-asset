extends Node3D
# STAND-IN for the original Scripts/Character.gd (571 lines: health, hunger, bleeding, armour, death...).
# Only what Controller.gd asks of it: `heavyGear` (extra rattle in footsteps) and FallDamage().
# Health goes down but nothing kills you and no fracture is added (nothing here could heal it).
# Points to: scenes/core.tscn (node Controller/Character), resources/GameData.tres. Used by Controller.gd.

# How long GameData.damage stays on after a hit; Damage.gd shakes the view meanwhile.
const DAMAGE_SECONDS := 0.5

var gameData = preload("res://resources/GameData.tres")
var heavyGear := false
var damageTimer := 0.0

# FallDamage(): same limits as the original: over 10 m takes all health, over 5 m takes 5 to 20.
func FallDamage(distance: float) -> void:
	if distance > 10:
		gameData.health = 0.0
	elif distance > 5:
		gameData.health = maxf(0.0, gameData.health - randi_range(5, 20))
	else:
		return
	gameData.damage = true
	damageTimer = DAMAGE_SECONDS

# Switch the damage flag off again once the time is up.
func _physics_process(delta: float) -> void:
	if damageTimer > 0.0:
		damageTimer -= delta
		if damageTimer <= 0.0:
			gameData.damage = false
