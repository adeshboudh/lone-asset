extends Node
## Developer tool: visits fixed places in the forest, prints how long a picture takes there and saves one picture of
## each to reports/forest/. Run with a window, on mains power, and compare only runs made one after the other:
##   godot --path . --disable-vsync --resolution 1280x720 res://arena/forest/measure_forest.tscn -- <name> [look]
## With `look` it only takes the pictures, by day and by night.

const COURSE: PackedScene = preload("res://arena/movement_course.tscn")
const OUT: String = "res://reports/forest/"
## Name, place (x, z), the point looked at (x, z) and how far above the ground that point is.
const PLACES: Array = [
	["door", Vector2(-36.0, 21.0), Vector2(-60.0, 33.0), 3.0],
	["path", Vector2(-52.0, 32.0), Vector2(-80.0, 34.0), 3.0],
	["wood", Vector2(-120.0, -30.0), Vector2(-160.0, -50.0), 4.0],
	["far", Vector2(-190.0, 60.0), Vector2(-120.0, 10.0), 2.0],
]
## Only photographed: the Warden from above the trees (last number: metres above the ground), and the sky above the
## training course.
const VIEWS: Array = [
	["warden", Vector2(-60.0, 33.0), Vector2(-120.0, 62.0), 45.0, 42.0],
	["course", Vector2(20.0, -10.0), Vector2(-20.0, 10.0), 9.0],
	["moon", Vector2(-60.0, 33.0), Vector2(-28.0, 89.0), 119.0, 42.0],
]
## Quality level and render scale.
const LEVELS: Array = [[0, 0.6], [1, 0.75]]
const SETTLE_S: float = 1.2
const MEASURE_S: float = 2.5

var _course: Node3D
var _camera: Camera3D
var _night: NightMood


func _ready() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var run: String = words[0] if words.size() > 0 else "run"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_course = COURSE.instantiate()
	add_child(_course)
	_course.get_node("Guards").process_mode = PROCESS_MODE_DISABLED
	_night = _course.find_children("*", "NightMood", true, false)[0]
	_camera = Camera3D.new()
	_camera.fov = 70.0
	_camera.far = 1800.0
	add_child(_camera)
	var player: Node3D = (_course.get_node("Core") as PlayerCore).controller
	player.process_mode = PROCESS_MODE_DISABLED
	player.global_position = Vector3(-60.0, 60.0, 35.7)
	await _wait(1.0)
	var forest: Node3D = (_course.get_node("ForestGate") as ForestGate).forest
	forest.get_node("GuardPost/People").process_mode = PROCESS_MODE_DISABLED
	forest.get_node("GuardPost/People").set(&"visible", false)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if words.size() > 1 and words[1] == "look":
		await _look(run, player, forest)
	else:
		for level: Array in LEVELS:
			await _measure(run, level, player, forest)
	get_tree().quit()


func _measure(run: String, level: Array, player: Node3D, forest: Node3D) -> void:
	_quality(level)
	for place: Array in PLACES:
		_stand(place, player, forest)
		await _wait(SETTLE_S)
		var gpu: Array[float] = []
		var frames: int = 0
		var start: int = Time.get_ticks_usec()
		while Time.get_ticks_usec() - start < MEASURE_S * 1e6:
			await get_tree().process_frame
			frames += 1
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
		var sum: float = 0.0
		for one: float in gpu:
			sum += one
		gpu.sort()
		print("%s | %s | %s | %.0f fps | graphics card %.1f ms (average %.1f) | %d draws | %d triangles" % [run,
			["Low", "Medium", "High", "Ultra"][level[0]], place[0], frames * 1e6 / (Time.get_ticks_usec() - start),
			gpu[gpu.size() / 2], sum / gpu.size(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


func _look(run: String, player: Node3D, forest: Node3D) -> void:
	_quality([1, 1.0])
	for night: bool in [false, true]:
		for place: Array in PLACES + VIEWS + [_beside(forest, "Stones", "stone"), _beside(forest, "DeadWood", "log")]:
			_stand(place, player, forest)
			if not night:
				# The mood follows the player's distance from the course.
				player.global_position = Vector3(0.0, 60.0, 0.0)
				(_course.get_node("ForestGate") as Node).process_mode = PROCESS_MODE_DISABLED
				forest.visible = true
			await _wait(0.8)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s%s_%s_%s.png" % [OUT, run, "night" if night else "day", place[0]])


## A place 8 m from the first piece of `body`, looking at it.
func _beside(forest: Node3D, body: String, called: String) -> Array:
	var piece: Vector3 = (forest.get_node(body).get_child(0) as Node3D).global_position
	return [called, Vector2(piece.x + 6.5, piece.z + 4.5), Vector2(piece.x, piece.z), 0.6]


func _quality(level: Array) -> void:
	Settings.quality = level[0]
	Settings.render_scale = level[1]
	Settings.apply_graphics()


func _stand(place: Array, player: Node3D, forest: Node3D) -> void:
	var terrain: Terrain3D = forest.get_node("Terrain")
	var at: Vector2 = place[1]
	var to: Vector2 = place[2]
	var eye: Vector3 = Vector3(at.x, _ground(terrain, at) + (place[4] if place.size() > 4 else 1.65), at.y)
	player.global_position = eye + Vector3.DOWN * 30.0
	_camera.look_at_from_position(eye, Vector3(to.x, _ground(terrain, to) + place[3], to.y))
	_camera.make_current()
	terrain.set_camera(_camera)


## The training course stands beside the land, at height 0.
func _ground(terrain: Terrain3D, at: Vector2) -> float:
	var height: float = terrain.data.get_height(Vector3(at.x, 0.0, at.y))
	return 0.0 if is_nan(height) else height


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
