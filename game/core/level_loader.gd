class_name LevelLoader
extends Node
## Reads the level and what it loads when it starts in the background, while the title screen is shown, so that Play
## has little left to wait for. Keeps everything it has read: starting the level again needs no reading.

signal finished

const PIECES: PackedStringArray = [
	"res://scenes/loadout_menu.tscn",
	"res://ui-min/min_hud.tscn",
]
## Any baked light does.
const BAKED_LIGHT: String = "res://arena/movement_course.lmbake"

static var _light_drawn: bool = false

## Path -> what was read, null when it could not be read.
var _read: Dictionary = {}
var _waiting: PackedStringArray = []
var _current: String = ""


## The files of a level started with these guns in hand (ids of Loadout.GUNS; unknown ones are left out).
static func files(level: String, guns: PackedStringArray) -> PackedStringArray:
	var paths: PackedStringArray = [level]
	for gun: String in guns:
		if Loadout.GUNS.has(gun) and not paths.has(Loadout.GUNS[gun]["scene"]):
			paths.append(Loadout.GUNS[gun]["scene"])
	paths.append_array(PIECES)
	# The gun list shows a picture of every gun and part.
	for gun: Dictionary in Loadout.GUNS.values():
		paths.append(gun["data"])
	for gun: Dictionary in Loadout.GUNS.values():
		for part: String in gun["optics"] + gun["muzzles"] + gun["lasers"]:
			if not paths.has(LoadoutCell.part_path(part)):
				paths.append(LoadoutCell.part_path(part))
	return paths


func _ready() -> void:
	set_process(false)


## Reads `paths` one after another; what has been read or is waiting already is not read again.
func read(paths: PackedStringArray) -> void:
	for path: String in paths:
		if not _read.has(path) and path != _current and not _waiting.has(path):
			_waiting.append(path)
	set_process(is_busy())


func is_busy() -> bool:
	return _current != "" or not _waiting.is_empty()


## The scene once it has been read, otherwise null.
func scene(path: String) -> PackedScene:
	return _read.get(path) as PackedScene


func _process(_delta: float) -> void:
	if _current != "":
		if ResourceLoader.load_threaded_get_status(_current) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		_keep()
	if not _waiting.is_empty():
		_current = _waiting[0]
		_waiting.remove_at(0)
		if ResourceLoader.load_threaded_request(_current, "", true) != OK:
			_read[_current] = null
			_current = ""
	elif _current == "":
		set_process(false)
		finished.emit()


func _keep() -> void:
	_read[_current] = ResourceLoader.load_threaded_get(_current)
	if _read[_current] == null:
		Log.error(&"game", "Could not read %s" % _current)
	_current = ""


## Leaving the game in the middle of a file would make the engine report it as broken.
func _exit_tree() -> void:
	if _current != "":
		_keep()


## The first picture with baked light makes Godot build more variants of its shaders, which stops the game for one to
## two seconds. Drawn here out of sight, that happens while the title screen appears and not when the level starts.
func draw_baked_light() -> void:
	if _light_drawn:
		return
	_light_drawn = true
	var baked: LightmapGIData = load(BAKED_LIGHT)
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(16, 16)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(Camera3D.new())
	var box: MeshInstance3D = MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.position.z = -3.0
	view.add_child(box)
	add_child(view)
	var light: RID = RenderingServer.instance_create2(baked.get_rid(), view.find_world_3d().scenario)
	RenderingServer.instance_geometry_set_lightmap(box.get_instance(), light, Rect2(0.0, 0.0, 1.0, 1.0), 0)
	for i: int in 3:
		await get_tree().process_frame
	RenderingServer.free_rid(light)
	view.queue_free()
