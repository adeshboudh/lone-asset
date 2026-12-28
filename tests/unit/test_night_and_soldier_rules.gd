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
	assert_str(SoldierRules.clip(false, false, 0.0)).is_equal("idle")
	assert_str(SoldierRules.clip(false, false, 1.5)).is_equal("walk")
	assert_str(SoldierRules.clip(false, true, 0.0)).is_equal("aim")
	assert_str(SoldierRules.clip(false, true, 1.5)).is_equal("aim_walk")
	assert_str(SoldierRules.clip(false, true, 5.2)).is_equal("run")
	assert_str(SoldierRules.clip(true, true, 5.2)).is_equal("death")


func test_steps_match_the_ground() -> void:
	assert_float(SoldierRules.playback_speed(1.5, 1.5)).is_equal(1.0)
	assert_float(SoldierRules.playback_speed(3.0, 1.5)).is_equal(2.0)
	assert_float(SoldierRules.playback_speed(0.0, 0.0)).is_equal(1.0)


func test_every_soldier_clip_exists() -> void:
	var clips: AnimationLibrary = load("res://game/ai/guard/soldier/soldier_clips.res")
	for clip: StringName in [&"idle", &"walk", &"run", &"aim", &"aim_walk", &"death"]:
		assert_bool(clips.has_animation(clip)).is_true()
	assert_int(clips.get_animation(&"death").loop_mode).is_equal(Animation.LOOP_NONE)


func test_the_post_stands_on_level_ground() -> void:
	assert_float(PostSite.level_weight(PostSite.CENTER_X + PostSite.HALF, 10.0, 10.0)).is_equal(1.0)
	assert_float(PostSite.level_weight(PostSite.CENTER_X + PostSite.HALF + PostSite.BLEND, 10.0, 10.0)).is_equal(0.0)


func test_every_quality_level_says_the_same_things() -> void:
	var low: Dictionary = SettingsRules.preset(SettingsRules.Quality.LOW)
	for quality: int in SettingsRules.Quality.values():
		assert_array(SettingsRules.preset(quality).keys()).contains_exactly_in_any_order(low.keys())
	assert_bool(low["volumetric_fog"]).is_false()
	assert_bool(SettingsRules.preset(SettingsRules.Quality.ULTRA)["sdfgi"]).is_true()
