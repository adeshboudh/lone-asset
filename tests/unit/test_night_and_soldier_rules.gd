extends GdUnitTestSuite
## NightRules, SoldierRules, PostSite and the quality levels' night effects (pure logic).


func test_night_grows_with_the_distance_from_the_course() -> void:
	assert_float(NightRules.weight(-10.0, 6.0, 30.0)).is_equal(0.0)
	assert_float(NightRules.weight(6.0, 6.0, 30.0)).is_equal(0.0)
	assert_float(NightRules.weight(18.0, 6.0, 30.0)).is_equal_approx(0.5, 0.001)
	assert_float(NightRules.weight(80.0, 6.0, 30.0)).is_equal(1.0)


func test_rain_always_has_a_drop() -> void:
	assert_int(NightRules.drops(1500, 0.4)).is_equal(600)
	assert_int(NightRules.drops(1500, 0.0)).is_equal(1)


func test_soldier_clip_follows_what_the_guard_does() -> void:
	var calm: SoldierRules.Stance = SoldierRules.stance(GuardState.PATROL)
	var alert: SoldierRules.Stance = SoldierRules.stance(GuardState.SEARCH)
	var fight: SoldierRules.Stance = SoldierRules.stance(GuardState.COMBAT)
	assert_int(SoldierRules.stance(GuardState.INVESTIGATE)).is_equal(alert)
	assert_int(SoldierRules.stance(GuardState.RETURN_TO_PATROL)).is_equal(calm)
	assert_str(SoldierRules.clip(calm, 0.0)).is_equal("idle")
	assert_str(SoldierRules.clip(calm, 1.5)).is_equal("walk")
	assert_str(SoldierRules.clip(alert, 0.0)).is_equal("ready")
	assert_str(SoldierRules.clip(alert, 2.4)).is_equal("ready_walk")
	assert_str(SoldierRules.clip(fight, 0.0)).is_equal("aim")
	assert_str(SoldierRules.clip(fight, 1.5)).is_equal("aim_walk")
	assert_str(SoldierRules.clip(fight, 5.2)).is_equal("run")
	assert_str(SoldierRules.clip(fight, 0.0, true)).is_equal("reload")
	assert_str(SoldierRules.clip(fight, 5.2, true)).is_equal("run")


func test_a_hit_tips_the_body_the_way_the_bullet_flies() -> void:
	var jolt: Vector3 = SoldierRules.flinch(Vector3(0.0, -0.3, 1.0), 18.0)
	assert_float(jolt.length()).is_equal_approx(18.0, 0.001)
	var top: Vector3 = Basis(jolt.normalized(), deg_to_rad(18.0)) * Vector3.UP
	assert_float(top.z).is_greater(0.2)
	assert_vector(SoldierRules.flinch(Vector3.UP, 18.0)).is_equal(Vector3.ZERO)


func test_a_hit_peaks_and_settles_at_any_frame_rate() -> void:
	for fps: int in [30, 240]:
		var state: Array[Vector3] = [Vector3.ZERO, SoldierRules.kick(Vector3.RIGHT * 18.0, 11.0)]
		var peak: float = 0.0
		for i: int in fps:
			state = SoldierRules.settle(state[0], state[1], 11.0, 1.0 / fps)
			peak = maxf(peak, state[0].length())
		assert_float(peak).is_equal_approx(18.0, 0.3)
		assert_float(state[0].length()).is_less(0.05)


func test_searching_head_stays_inside_the_field_of_view() -> void:
	var motion: SoldierMotionSettings = load("res://data/ai/soldier_motion.tres")
	var profile: GuardProfile = load("res://data/ai/guard_default.tres")
	assert_float(motion.look_deg).is_less(profile.primary_fov_deg * 0.5)
	assert_float(SoldierRules.head_sweep(0.85, 3.4, 28.0)).is_equal(28.0)
	assert_float(SoldierRules.head_sweep(2.55, 3.4, 28.0)).is_equal(-28.0)


func test_a_head_shot_pushes_less_but_drops_the_body_faster() -> void:
	var settings: SoldierRagdollSettings = load("res://data/ai/soldier_ragdoll.tres")
	var head: Vector2 = RagdollRules.push_and_buckle(&"head", settings)
	var torso: Vector2 = RagdollRules.push_and_buckle(&"torso", settings)
	assert_float(head.x).is_less(torso.x)
	assert_float(head.y).is_greater(torso.y)
	assert_float(RagdollRules.damping(0.0, settings)).is_equal(settings.stiff_damp)
	assert_float(RagdollRules.damping(9.0, settings)).is_equal_approx(settings.limp_damp, 0.001)


func test_a_joint_bends_the_way_it_is_bent() -> void:
	assert_vector(RagdollRules.hinge_axis(Vector3.DOWN, Vector3.FORWARD, Vector3.UP)).is_equal_approx(
			Vector3.DOWN.cross(Vector3.FORWARD), Vector3.ONE * 0.001)
	assert_vector(RagdollRules.hinge_axis(Vector3.DOWN, Vector3.DOWN, Vector3.LEFT)).is_equal(Vector3.LEFT)


func test_bend_tells_forward_left_and_twist_apart() -> void:
	var bow: Basis = Basis(Vector3.RIGHT, deg_to_rad(30.0))
	assert_float(RagdollRules.bend(bow, Vector3.UP).x).is_equal_approx(30.0, 0.01)
	assert_float(RagdollRules.bend(Basis(Vector3.RIGHT, deg_to_rad(-40.0)), Vector3.DOWN).x).is_equal_approx(40.0, 0.01)
	assert_float(RagdollRules.bend(Basis(Vector3.BACK, deg_to_rad(-20.0)), Vector3.UP).y).is_equal_approx(20.0, 0.01)
	assert_float(RagdollRules.bend(Basis(Vector3.UP, deg_to_rad(15.0)), Vector3.UP).z).is_equal_approx(15.0, 0.01)


func test_steps_match_the_ground() -> void:
	assert_float(SoldierRules.playback_speed(1.5, 1.5)).is_equal(1.0)
	assert_float(SoldierRules.playback_speed(3.0, 1.5)).is_equal(2.0)
	assert_float(SoldierRules.playback_speed(0.0, 0.0)).is_equal(1.0)


func test_every_soldier_clip_exists() -> void:
	var clips: AnimationLibrary = load("res://game/ai/guard/soldier/soldier_clips.res")
	for clip: StringName in [&"idle", &"walk", &"run", &"ready", &"ready_walk", &"aim", &"aim_walk",
			&"reload"]:
		assert_bool(clips.has_animation(clip)).is_true()
	assert_int(clips.get_animation(&"reload").loop_mode).is_equal(Animation.LOOP_NONE)


func test_the_post_stands_on_level_ground() -> void:
	assert_float(PostSite.level_weight(PostSite.CENTER_X + PostSite.HALF, 10.0, 10.0)).is_equal(1.0)
	assert_float(PostSite.level_weight(PostSite.CENTER_X + PostSite.HALF + PostSite.BLEND, 10.0, 10.0)).is_equal(0.0)


func test_every_quality_level_says_the_same_things() -> void:
	var low: Dictionary = SettingsRules.preset(SettingsRules.Quality.LOW)
	for quality: int in SettingsRules.Quality.values():
		assert_array(SettingsRules.preset(quality).keys()).contains_exactly_in_any_order(low.keys())
	assert_bool(low["volumetric_fog"]).is_false()
	assert_bool(SettingsRules.preset(SettingsRules.Quality.ULTRA)["sdfgi"]).is_true()
