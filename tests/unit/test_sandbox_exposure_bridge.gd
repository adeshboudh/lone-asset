extends GdUnitTestSuite
## Task 5: SandboxExposureBridge — GameData flags → guard perception inputs,
## and shot-noise class (suppressed 14–18 m vs loud 80 m). Guard rules untouched.

const MP5SD_DATA: WeaponData = preload("res://weapons/mp5sd/MP5SD.tres")
const AK12_DATA: WeaponData = preload("res://weapons/ak12/AK-12.tres")


func test_suppressed_shot_emits_quiet_radius() -> void:
	assert_float(SandboxExposureBridge.shot_radius(true)).is_less_equal(18.0)
	assert_float(SandboxExposureBridge.shot_radius(true)).is_greater_equal(14.0)


func test_loud_shot_emits_loud_radius() -> void:
	assert_float(SandboxExposureBridge.shot_radius(false)).is_equal(80.0)


func test_shot_type_matches_suppression() -> void:
	assert_str(SandboxExposureBridge.shot_type(true)).is_equal(NoiseEvent.SHOT_SUPPRESSED)
	assert_str(SandboxExposureBridge.shot_type(false)).is_equal(NoiseEvent.SHOT)


func test_firing_stance_maps_to_full_exposure() -> void:
	var game_data := GameData.new()
	game_data.isFiring = true
	game_data.isCrouching = true
	game_data.isAiming = true
	assert_float(SandboxExposureBridge.stance_factor(game_data)).is_equal(1.0)


func test_crouched_stance_matches_guard_rule() -> void:
	var game_data := GameData.new()
	game_data.isCrouching = true
	assert_float(SandboxExposureBridge.stance_factor(game_data)).is_equal(SuspicionRules.stance_factor(true))


func test_standing_stance_is_full_exposure() -> void:
	var game_data := GameData.new()
	assert_float(SandboxExposureBridge.stance_factor(game_data)).is_equal(1.0)


func test_motion_maps_from_game_data_flags() -> void:
	var game_data := GameData.new()
	assert_int(SandboxExposureBridge.motion_of(game_data)).is_equal(PerceptionRules.Motion.STILL)
	game_data.isMoving = true
	game_data.isWalking = true
	assert_int(SandboxExposureBridge.motion_of(game_data)).is_equal(PerceptionRules.Motion.WALK)
	game_data.isRunning = true
	assert_int(SandboxExposureBridge.motion_of(game_data)).is_equal(PerceptionRules.Motion.SPRINT)


func test_integral_suppressor_counts_as_suppressed() -> void:
	var rig := WeaponRig.new()
	rig.data = MP5SD_DATA
	assert_bool(SandboxExposureBridge.is_suppressed(rig)).is_true()
	rig.data = AK12_DATA
	assert_bool(SandboxExposureBridge.is_suppressed(rig)).is_false()
	rig.queue_free()


func test_fitted_muzzle_counts_as_suppressed() -> void:
	var rig := WeaponRig.new()
	rig.data = AK12_DATA
	rig.activeMuzzle = Node3D.new()
	assert_bool(SandboxExposureBridge.is_suppressed(rig)).is_true()
	rig.activeMuzzle.queue_free()
	rig.queue_free()


func test_muzzle_world_falls_back_to_rig_without_muzzle() -> void:
	var rig := WeaponRig.new()
	# Tree-less nodes report a zero global transform, so this pins the fallback
	# branch (rig origin, no crash on the null muzzle export). Absolute muzzle
	# positions are covered in-tree by the scenario hearing tests.
	assert_vector(SandboxExposureBridge.muzzle_world(rig)).is_equal(rig.global_position)
	rig.queue_free()
