extends Node
## Top-level game flow (design §2.2): title, loading, playing, paused.
## The scene tree is paused in every state except PLAYING and TITLE.
##
## Mouse capture rules (design §4.3):
## - capture is requested from a click or key press;
## - PAUSED -> PLAYING only happens once the capture is confirmed;
## - losing the capture while playing (Esc, alt-tab, tab hidden) pauses the game.

signal state_changed(old_state: GameStateMachine.State, new_state: GameStateMachine.State)

const LOADING_TIMEOUT_S: float = 20.0
const TITLE_SCENE: String = "res://ui-min/title/title_screen.tscn"
const BENCHMARK_SCENE: String = "res://game/benchmark/benchmark.tscn"
const FIRST_LEVEL_SCENE: String = "res://arena/movement_course.tscn"
const PAUSE_MENU_SCENE: PackedScene = preload("res://ui-min/pause/pause_menu.tscn")
const DEATH_SCREEN_SCENE: PackedScene = preload("res://ui-min/death/death_screen.tscn")

var state: GameStateMachine.State:
	get:
		return _machine.state

var _machine: GameStateMachine = GameStateMachine.new()
var _pause_menu: PauseMenu
var _death_screen: DeathScreen
var _loader: LevelLoader = LevelLoader.new()
var _loading_screen: LoadingScreen = LoadingScreen.new()
var _mission_succeeded: bool = false
## True while the benchmark runs: no mouse capture needed, no checkpoints.
var is_benchmark: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_machine.state_changed.connect(_on_state_changed)

	add_child(_loader)
	add_child(_loading_screen)
	_pause_menu = PAUSE_MENU_SCENE.instantiate()
	add_child(_pause_menu)
	_pause_menu.resume_requested.connect(resume)
	_pause_menu.quit_requested.connect(go_to_title)
	_pause_menu.restart_requested.connect(continue_game)

	_death_screen = DEATH_SCREEN_SCENE.instantiate()
	add_child(_death_screen)
	_death_screen.retry_requested.connect(restart_level)
	_death_screen.quit_requested.connect(go_to_title)
	EventBus.player_died.connect(_on_player_died)
	Mission.mission_completed.connect(_on_mission_completed)

	Platform.mouse_captured.connect(_on_mouse_captured)
	Platform.mouse_capture_lost.connect(pause)
	Platform.mouse_capture_failed.connect(_on_mouse_capture_failed)
	Platform.focus_lost.connect(pause)


func _unhandled_input(event: InputEvent) -> void:
	# Esc: pauses the game, and resumes it from the pause menu. A screen on top (settings, loadout) takes the
	# key first in its own _input() and closes itself.
	if event.is_action_pressed(&"pause"):
		if state == GameStateMachine.State.PAUSED:
			resume()
		else:
			pause()
		get_viewport().set_input_as_handled()


## Called by the title screen when it is shown.
func enter_title() -> void:
	if state != GameStateMachine.State.TITLE:
		_machine.transition(GameStateMachine.State.TITLE)
	_read_ahead()


## Reads the level while the player looks at the title screen.
func _read_ahead() -> void:
	# The title screen is drawn first.
	await get_tree().process_frame
	await get_tree().process_frame
	await _loader.draw_baked_light()
	_loader.read(_level_files())


## The level starts with the start gun; a checkpoint then puts its own gun in its place.
func _level_files() -> PackedStringArray:
	var guns: PackedStringArray = [Loadout.START_GUN]
	if Saves.has_checkpoint():
		guns.append(SandboxCheckpoint.gun_of(Saves.read_checkpoint().get("player", {})))
	return LevelLoader.files(FIRST_LEVEL_SCENE, guns)


## Called from the "Play" click, which is the user gesture that allows mouse capture and audio.
func start_game() -> void:
	is_benchmark = false
	Saves.delete_checkpoint()
	Saves.pending = {}
	_load_level()


## Continue / restart from the last checkpoint.
func continue_game() -> void:
	is_benchmark = false
	Saves.pending = Saves.read_checkpoint()
	_load_level()


## Called from the death screen's Retry click.
func restart_level() -> void:
	if Saves.has_checkpoint():
		continue_game()
	else:
		start_game()


## Runs the remote benchmark (design §18.4.1) from the title or pause menu.
func start_benchmark() -> void:
	is_benchmark = true
	Saves.pending = {}
	_load_level(BENCHMARK_SCENE)


## Called by the benchmark when its run is over: the result screen needs the mouse.
func end_benchmark() -> void:
	if state == GameStateMachine.State.PLAYING:
		_machine.transition(GameStateMachine.State.MISSION_END)
		_death_screen.close()


func _load_level(scene_path: String = FIRST_LEVEL_SCENE) -> void:
	if not _machine.transition(GameStateMachine.State.LOADING):
		return
	if not is_benchmark:
		Platform.capture_mouse()
	_loader.read(_level_files())
	# The loading screen is drawn before the level stops everything while it is put together.
	await get_tree().process_frame
	await get_tree().process_frame
	if _loader.is_busy():
		await _loader.finished
	_watch_loading()
	var scene: PackedScene = _loader.scene(scene_path)
	var error: Error = get_tree().change_scene_to_packed(scene) if scene != null else get_tree().change_scene_to_file(scene_path)
	if error != OK:
		Log.error(&"game", "Could not load %s (%s)" % [scene_path, error_string(error)])
		_machine.transition(GameStateMachine.State.TITLE)


## A level that never reports ready (a load error) would leave the game frozen and paused; give up
## after a while and return to the title instead.
func _watch_loading() -> void:
	await get_tree().create_timer(LOADING_TIMEOUT_S, true, false, true).timeout
	if state == GameStateMachine.State.LOADING:
		Log.error(&"game", "Level did not become ready within %d s; returning to the title" % int(LOADING_TIMEOUT_S))
		Saves.pending = {}
		go_to_title()


## Called by a level once it is ready to play.
func level_ready() -> void:
	var entered: bool = _machine.transition(GameStateMachine.State.PLAYING)
	# After the transition, so a problem in a checkpoint can never leave the game paused in LOADING.
	if not Saves.pending.is_empty():
		Saves.apply(Saves.pending)
		Saves.pending = {}
	elif Mission.state.definition.carry_over and not is_benchmark:
		_apply_profile()
	Settings.apply_graphics()
	if not entered or is_benchmark:
		return
	if not Platform.is_mouse_captured() and not Platform.is_capture_pending():
		pause()


## The operative from the previous mission replaces the starting loadout (missions with `carry_over`).
## Task 7: the player IS the sandbox Controller; the carried state is a
## SandboxCheckpoint profile (gun + vitals, no place).
func _apply_profile() -> void:
	var profile: Dictionary = ProfileStore.read()
	var player: Controller = get_tree().get_first_node_in_group(&"player") as Controller
	var loadout: Loadout = get_tree().get_first_node_in_group(&"loadout") as Loadout
	if profile.is_empty() or player == null:
		return
	SandboxCheckpoint.apply_profile(player, loadout, profile)


func pause() -> void:
	if state == GameStateMachine.State.PLAYING:
		_machine.transition(GameStateMachine.State.PAUSED)


## Requests mouse capture; the game resumes once it is confirmed.
func resume() -> void:
	if state == GameStateMachine.State.PAUSED:
		Platform.capture_mouse()


func go_to_title() -> void:
	is_benchmark = false
	if _machine.transition(GameStateMachine.State.TITLE):
		get_tree().change_scene_to_file(TITLE_SCENE)


func _on_state_changed(old_state: GameStateMachine.State, new_state: GameStateMachine.State) -> void:
	var playing: bool = new_state == GameStateMachine.State.PLAYING
	var paused: bool = new_state == GameStateMachine.State.PAUSED
	get_tree().paused = not (playing or new_state == GameStateMachine.State.TITLE)
	if not playing:
		Platform.release_mouse()
	if paused:
		# Task 6: pause settles PIP with the aim state (no leaked SubViewports,
		# aim stays transient). Read-only Game-flow logic otherwise.
		PipPauseBridge.settle_on_pause(get_tree())
		_pause_menu.open()
	else:
		_pause_menu.close()
	_loading_screen.visible = new_state == GameStateMachine.State.LOADING
	if new_state == GameStateMachine.State.MISSION_END:
		_death_screen.open(_mission_succeeded, Mission.summary_text() if _mission_succeeded else "")
	else:
		_death_screen.close()

	var name_text: String = GameStateMachine.state_name(new_state)
	Log.info(&"game", "%s -> %s" % [GameStateMachine.state_name(old_state), name_text])
	state_changed.emit(old_state, new_state)


func _on_player_died() -> void:
	if state == GameStateMachine.State.PLAYING:
		_mission_succeeded = false
		_machine.transition(GameStateMachine.State.MISSION_END)


func _on_mission_completed() -> void:
	if state == GameStateMachine.State.PLAYING:
		var player: Controller = get_tree().get_first_node_in_group(&"player") as Controller
		var loadout: Loadout = get_tree().get_first_node_in_group(&"loadout") as Loadout
		if player != null and not is_benchmark:
			ProfileStore.write(player, loadout)
		_mission_succeeded = true
		_machine.transition(GameStateMachine.State.MISSION_END)


func _on_mouse_captured() -> void:
	if state == GameStateMachine.State.PAUSED:
		_machine.transition(GameStateMachine.State.PLAYING)


func _on_mouse_capture_failed() -> void:
	match state:
		GameStateMachine.State.PLAYING:
			pause()
			_pause_menu.show_capture_hint()
		GameStateMachine.State.PAUSED:
			_pause_menu.show_capture_hint()
