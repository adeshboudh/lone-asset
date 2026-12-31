extends GdUnitTestSuite
## Reading in the background.

const RIFLE: String = "res://weapons/ak12/AK-12.tres"
const HUD: String = "res://ui-min/min_hud.tscn"

var _loader: LevelLoader


func before_test() -> void:
	_loader = auto_free(LevelLoader.new())
	add_child(_loader)


func test_reads_and_keeps_every_file() -> void:
	_loader.read([HUD, RIFLE])
	assert_bool(_loader.is_busy()).is_true()
	assert_object(_loader.scene(HUD)).is_null()
	await _loader.finished
	assert_bool(_loader.is_busy()).is_false()
	assert_object(_loader.scene(HUD)).is_not_null()
	assert_bool(ResourceLoader.has_cached(RIFLE)).is_true()


func test_nothing_is_read_twice() -> void:
	_loader.read([HUD, HUD])
	await _loader.finished
	_loader.read([HUD])
	assert_bool(_loader.is_busy()).is_false()


func test_a_file_that_cannot_be_read_does_not_hold_up_the_rest() -> void:
	_loader.read(["res://not_there.tscn", HUD])
	await _loader.finished
	assert_object(_loader.scene("res://not_there.tscn")).is_null()
	assert_object(_loader.scene(HUD)).is_not_null()


func test_leaving_in_the_middle_finishes_the_file() -> void:
	_loader.read([HUD])
	while _loader._current == "":
		await await_idle_frame()
	remove_child(_loader)
	assert_object(_loader.scene(HUD)).is_not_null()
	add_child(_loader)


func test_the_loading_screen_shows_only_while_loading() -> void:
	Game._on_state_changed(GameStateMachine.State.TITLE, GameStateMachine.State.LOADING)
	assert_bool(Game._loading_screen.visible).is_true()
	Game._on_state_changed(GameStateMachine.State.LOADING, GameStateMachine.State.PLAYING)
	assert_bool(Game._loading_screen.visible).is_false()
