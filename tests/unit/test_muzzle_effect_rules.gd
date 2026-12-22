extends GdUnitTestSuite
## Muzzle flash, smoke and light sizes per kind of gun.


func test_rifle_uses_full_size() -> void:
	var settings: MuzzleEffectSettings = MuzzleEffectSettings.new()
	assert_float(MuzzleEffectRules.flash_scale(settings, false, false)).is_equal_approx(1.0, 0.001)
	assert_float(MuzzleEffectRules.smoke_scale(settings, false)).is_equal_approx(1.0, 0.001)
	assert_float(MuzzleEffectRules.light_energy(settings, false, false)).is_equal_approx(settings.light_energy, 0.001)


func test_pistol_is_smaller_than_rifle() -> void:
	var settings: MuzzleEffectSettings = MuzzleEffectSettings.new()
	assert_float(MuzzleEffectRules.flash_scale(settings, true, false)).is_less(1.0)
	assert_float(MuzzleEffectRules.smoke_scale(settings, true)).is_less(1.0)
	assert_float(MuzzleEffectRules.light_energy(settings, true, false)).is_less(settings.light_energy)


func test_suppressor_dims_flash_and_light() -> void:
	var settings: MuzzleEffectSettings = MuzzleEffectSettings.new()
	for pistol: bool in [false, true]:
		assert_float(MuzzleEffectRules.flash_scale(settings, pistol, true)).is_less(
			MuzzleEffectRules.flash_scale(settings, pistol, false))
		assert_float(MuzzleEffectRules.light_energy(settings, pistol, true)).is_less(
			MuzzleEffectRules.light_energy(settings, pistol, false))
