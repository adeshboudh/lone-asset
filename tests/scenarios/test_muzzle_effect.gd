extends GdUnitTestSuite
## Firing a gun shows flash, smoke and a short light at its muzzle; a click that fires no shot shows nothing.

const RIFLE_RIG: String = "res://weapons/ak12/ak12_rig.tscn"
const PISTOL_RIG: String = "res://weapons/glock17/glock17_rig.tscn"

var _game_data: Resource


func before_test() -> void:
	_game_data = load("res://resources/GameData.tres")
	_game_data.set("freeze", false)
	_game_data.set("isAiming", false)
	_game_data.set("isCanted", false)


func after_test() -> void:
	Input.action_release(&"fire")
	_game_data.set("isFiring", false)


func test_first_click_fires_and_shows_flash_smoke_and_light() -> void:
	for path: String in [RIFLE_RIG, PISTOL_RIG]:
		var rig: WeaponRig = await _spawn_rig(path)
		var effect: MuzzleEffect = _effect_of(rig)
		assert_object(effect).is_not_null()
		if effect == null:
			return
		assert_bool(effect.light.visible).is_false()
		await _pull_trigger()
		assert_int(rig.slotData.amount).is_equal(rig.data.get("magazineSize") - 1)
		assert_bool(effect.light.visible).is_true()
		# Not `emitting`: Godot clears it at once for a burst with explosiveness 1. The size proves play() set it up.
		var pistol: bool = path == PISTOL_RIG
		var quad: QuadMesh = effect.flash.draw_pass_1 as QuadMesh
		assert_float(quad.size.x).is_equal_approx(
			0.2 * MuzzleEffectRules.flash_scale(MuzzleEffect.SETTINGS, pistol, false), 0.001)
		assert_bool(effect.smoke.emitting).is_true()
		# Smoke leaves along the barrel: its -Z is the bullet ray's +Z.
		assert_float((-effect.global_basis.z.normalized()).dot(rig.raycast.global_basis.z.normalized())).is_greater(0.99)
		await get_tree().create_timer(0.3).timeout
		assert_bool(effect.light.visible).is_false()
		rig.free()


func test_click_on_empty_chamber_shows_nothing() -> void:
	var rig: WeaponRig = await _spawn_rig(RIFLE_RIG)
	rig.slotData.chamber = false
	var effect: MuzzleEffect = _effect_of(rig)
	await _pull_trigger()
	assert_int(rig.slotData.amount).is_equal(rig.data.get("magazineSize"))
	assert_bool(effect.light.visible).is_false()
	rig.free()


func _spawn_rig(path: String) -> WeaponRig:
	var rig: WeaponRig = (load(path) as PackedScene).instantiate() as WeaponRig
	add_child(rig)
	for i: int in 30:
		await get_tree().physics_frame
	return rig


func _effect_of(rig: WeaponRig) -> MuzzleEffect:
	for child: Node in rig.muzzle.get_children():
		if child is MuzzleEffect:
			return child as MuzzleEffect
	return null


## Press for one physics tick and return right after the rig handled it, inside the 0.05 s light time.
func _pull_trigger() -> void:
	Input.action_press(&"fire")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"fire")
