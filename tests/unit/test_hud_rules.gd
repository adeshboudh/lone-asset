extends GdUnitTestSuite
## Pure rules of the in-game HUD.

const MISSION: MissionDefinition = preload("res://data/missions/m1_prototype.tres")
const AREA: Rect2 = Rect2(100.0, 100.0, 1720.0, 800.0)


func test_alert_says_what_the_guard_knows() -> void:
	assert_int(HudRules.alert_of(GuardState.PATROL, false, 0.0, 3.0)).is_equal(HudRules.Alert.NONE)
	assert_int(HudRules.alert_of(GuardState.PATROL, false, 12.0, 3.0)).is_equal(HudRules.Alert.NOTICING)
	assert_int(HudRules.alert_of(GuardState.INVESTIGATE, true, 45.0, 3.0)).is_equal(HudRules.Alert.NOTICING)
	assert_int(HudRules.alert_of(GuardState.SEARCH, false, 0.0, 3.0)).is_equal(HudRules.Alert.SEARCHING)
	assert_int(HudRules.alert_of(GuardState.COMBAT, true, 100.0, 3.0)).is_equal(HudRules.Alert.SPOTTED)
	assert_int(HudRules.alert_of(GuardState.COMBAT, false, 100.0, 3.0)).is_equal(HudRules.Alert.SEARCHING)
	assert_int(HudRules.alert_of(GuardState.DEAD, true, 100.0, 3.0)).is_equal(HudRules.Alert.NONE)


func test_screen_angle() -> void:
	assert_float(HudRules.screen_angle(Vector3.FORWARD, Vector3(0, 3, -5))).is_equal_approx(-PI * 0.5, 0.001)
	assert_float(HudRules.screen_angle(Vector3.FORWARD, Vector3(5, 0, 0))).is_equal_approx(0.0, 0.001)


func test_arc_lines_fill_from_the_middle_and_soften_at_the_ends() -> void:
	assert_float(HudRules.tick_fade(10, 21, 0.15)).is_equal_approx(1.0, 0.001)
	assert_float(HudRules.tick_fade(0, 21, 0.15)).is_equal_approx(0.15, 0.001)
	assert_float(HudRules.tick_fade(20, 21, 0.15)).is_equal_approx(0.15, 0.001)
	for i: int in 21:
		assert_float(HudRules.tick_lit(i, 21, 0.0)).is_equal(0.0)
		assert_float(HudRules.tick_lit(i, 21, 1.0)).is_equal_approx(1.0, 0.001)
	assert_float(HudRules.tick_lit(10, 21, 0.4)).is_equal(1.0)
	assert_float(HudRules.tick_lit(0, 21, 0.4)).is_equal(0.0)
	assert_float(HudRules.tick_lit(4, 21, 0.6)).is_equal_approx(HudRules.tick_lit(16, 21, 0.6), 0.001)


func test_ammo_notice() -> void:
	assert_int(HudRules.ammo_notice(8, 30, 3, false, 0.25)).is_equal(HudRules.AmmoNotice.NONE)
	assert_int(HudRules.ammo_notice(7, 30, 3, false, 0.25)).is_equal(HudRules.AmmoNotice.RELOAD)
	assert_int(HudRules.ammo_notice(7, 30, 0, false, 0.25)).is_equal(HudRules.AmmoNotice.LAST_MAGAZINE)
	assert_int(HudRules.ammo_notice(0, 30, 0, false, 0.25)).is_equal(HudRules.AmmoNotice.NO_MAGAZINES)
	assert_int(HudRules.ammo_notice(30, 30, 3, true, 0.25)).is_equal(HudRules.AmmoNotice.JAMMED)


func test_weapon_line_adds_only_what_needs_attention() -> void:
	assert_str(HudRules.weapon_line("M4A1", "Semi-Auto", 2, true, 100, 50)).is_equal("M4A1, auto")
	assert_str(HudRules.weapon_line("Mosin", "Manual", 1, true, 100, 50)).is_equal("Mosin")
	assert_str(HudRules.weapon_line("M4A1", "Semi-Auto", 1, false, 40, 50)).is_equal("M4A1, semi, chamber empty, condition 40%")


func test_objective_follows_the_mission() -> void:
	var state: MissionState = MissionState.new()
	state.start(MISSION)
	assert_str(HudRules.current_objective(state).text).is_equal("Reach the compound")
	assert_str(HudRules.optional_text(state)).is_equal("Optional: stay out of combat")
	state.on_trigger(&"compound_inner")
	assert_str(HudRules.current_objective(state).text).is_equal("Download the data at the terminal")
	state.on_combat_reached()
	assert_str(HudRules.optional_text(state)).is_equal("Stay out of combat: failed")
	state.on_interaction(&"terminal_01")
	state.on_trigger(&"extraction_zone")
	assert_object(HudRules.current_objective(state)).is_null()


func test_marker_stays_on_the_target_or_slides_to_its_edge() -> void:
	assert_vector(HudRules.marker_point(Vector2(400, 300), false, AREA)).is_equal(Vector2(400, 300))
	assert_vector(HudRules.marker_point(Vector2(5000, 500), false, AREA)).is_equal_approx(Vector2(1820, 500), Vector2.ONE)
	# Behind the camera the projection is mirrored: a point on the left means the target is to the right.
	assert_vector(HudRules.marker_point(Vector2(500, 500), true, AREA)).is_equal_approx(Vector2(1820, 500), Vector2.ONE)
	assert_vector(HudRules.marker_point(AREA.get_center(), true, AREA)).is_equal_approx(Vector2(960, 900), Vector2.ONE)


func test_crosshair_opens_at_once_and_eases_shut() -> void:
	var settings: HudSettings = HudSettings.new()
	assert_float(HudRules.crosshair_gap(0.0, 0.0, settings, 0.016)).is_equal(settings.cross_min_gap)
	var open: float = HudRules.crosshair_gap(5.0, 40.0, settings, 0.016)
	assert_float(open).is_equal(settings.cross_min_gap + 40.0)
	var closing: float = HudRules.crosshair_gap(open, 0.0, settings, 0.016)
	assert_float(closing).is_between(settings.cross_min_gap + 0.1, open - 0.1)
	assert_float(HudRules.crosshair_gap(5.0, 9999.0, settings, 0.016)).is_equal(settings.cross_max_gap)


func test_an_angle_becomes_pixels_on_the_screen() -> void:
	# Half the field of view is half the screen height.
	assert_float(HudRules.angle_to_pixels(deg_to_rad(35.0), deg_to_rad(70.0), 1080.0)).is_equal_approx(540.0, 0.01)
	assert_float(HudRules.angle_to_pixels(0.0, deg_to_rad(70.0), 1080.0)).is_equal(0.0)
