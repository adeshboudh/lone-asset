extends GdUnitTestSuite
## Esc in every state: pause, resume, and close the settings screen without leaving the menu below it.

var _previous_state: GameStateMachine.State


func before_test() -> void:
	_previous_state = Game._machine.state
	Game._machine.state = GameStateMachine.State.PLAYING


func after_test() -> void:
	Platform.release_mouse()
	Game._pause_menu.close()
	Game._machine.state = _previous_state
	get_tree().paused = false


func test_escape_pauses_then_resumes() -> void:
	await _press_escape()
	assert_int(Game.state).is_equal(GameStateMachine.State.PAUSED)
	assert_bool(Game._pause_menu.visible).is_true()
	await _press_escape()
	# Headless has no window to capture the mouse in: confirm the request by hand.
	if Game.state == GameStateMachine.State.PAUSED:
		assert_bool(Platform.is_capture_pending()).is_true()
		Platform.mouse_captured.emit()
	assert_int(Game.state).is_equal(GameStateMachine.State.PLAYING)
	assert_bool(Game._pause_menu.visible).is_false()
	assert_bool(get_tree().paused).is_false()


func test_escape_in_settings_returns_to_the_pause_menu() -> void:
	Game.pause()
	var settings: SettingsPanel = Game._pause_menu._settings
	settings.open()
	await _press_escape()
	assert_bool(settings.visible).is_false()
	assert_bool(Game._pause_menu.visible).is_true()
	assert_int(Game.state).is_equal(GameStateMachine.State.PAUSED)
	assert_bool(Platform.is_capture_pending()).is_false()
	assert_object(get_viewport().gui_get_focus_owner()).is_equal(Game._pause_menu._settings_button)


func test_escape_on_the_end_screen_does_not_pause_or_resume() -> void:
	Game._machine.state = GameStateMachine.State.MISSION_END
	await _press_escape()
	assert_int(Game.state).is_equal(GameStateMachine.State.MISSION_END)
	assert_bool(Platform.is_capture_pending()).is_false()


func _press_escape() -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await get_tree().process_frame
