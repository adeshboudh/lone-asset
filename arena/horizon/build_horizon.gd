extends SceneTree
## Developer tool: makes the ring of far mountains around the level, horizon.tscn, with the Warden in the west.
## Run after changing the numbers:
##   godot --headless --path . -s res://arena/horizon/build_horizon.gd
## Nobody can go there: it has no collision.

const DIR: String = "res://arena/horizon/"
## Middle of the forest and the training course.
const CENTER: Vector2 = Vector2(-112.0, 0.0)
const NEAR_M: float = 40.0
const FAR_M: float = 1450.0
const RINGS: int = 44
## The ring is cut into parts, so that only those in view are drawn.
const PARTS: int = 8
const PART_STEPS: int = 32
## The level's own land and course; the ring hides below them.
const LEVEL: Rect2 = Rect2(-256.0, -128.0, 288.0, 256.0)
const WARDEN: Vector2 = Vector2(-900.0, 450.0)
const WARDEN_HEIGHT: float = 330.0
const WARDEN_WIDTH: float = 430.0

const FOREST: Color = Color(0.05, 0.085, 0.045)
const ROCK: Color = Color(0.23, 0.23, 0.23)
const SNOW: Color = Color(0.8, 0.84, 0.9)

var _ridges: FastNoiseLite = FastNoiseLite.new()
var _hills: FastNoiseLite = FastNoiseLite.new()


func _init() -> void:
	_ridges.seed = 12
	_ridges.frequency = 0.0034
	_ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridges.fractal_octaves = 5
	_hills.seed = 3
	_hills.frequency = 0.006
	var root: Node3D = Node3D.new()
	root.name = "Horizon"
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = load(DIR + "mountains.gdshader")
	ResourceSaver.save(look, DIR + "m_mountains.tres")
	look.take_over_path(DIR + "m_mountains.tres")
	for part: int in PARTS:
		var piece: MeshInstance3D = MeshInstance3D.new()
		piece.name = "Mountains%d" % part
		var path: String = DIR + "mountains_%d.res" % part
		var mesh: ArrayMesh = _part(part)
		ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
		mesh.take_over_path(path)
		piece.mesh = mesh
		piece.material_override = look
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(piece)
		piece.owner = root
	var scene: PackedScene = PackedScene.new()
	scene.pack(root)
	print("Horizon saved: ", error_string(ResourceSaver.save(scene, DIR + "horizon.tscn")))
	root.free()
	quit()


func _height(at: Vector2) -> float:
	var outside: float = maxf(maxf(LEVEL.position.x - at.x, at.x - LEVEL.end.x), maxf(LEVEL.position.y - at.y, at.y - LEVEL.end.y))
	if outside < 0.0:
		return -14.0
	var away: float = at.distance_to(CENTER)
	var valley: float = _hills.get_noise_2dv(at) * 26.0 - 6.0
	var rise: float = smoothstep(330.0, 1000.0, away) * (1.0 - smoothstep(1150.0, FAR_M, away) * 0.6)
	var ridge: float = _ridges.get_noise_2dv(at) * 0.5 + 0.5
	var mountains: float = rise * (45.0 + 150.0 * ridge * ridge)
	# The Warden: one steep peak with ridges running down from it.
	var off: Vector2 = at - WARDEN
	var foot: float = WARDEN_WIDTH * (1.0 + 0.22 * sin(off.angle() * 3.0 + 0.8) + 0.1 * sin(off.angle() * 7.0))
	var up: float = clampf(1.0 - off.length() / foot, 0.0, 1.0)
	var warden: float = WARDEN_HEIGHT * pow(up, 1.35) + 55.0 * (ridge - 0.5) * smoothstep(0.0, 0.3, up) * (1.0 - up)
	return lerpf(-14.0, valley, smoothstep(0.0, 40.0, outside)) + maxf(mountains, warden + mountains * 0.35 * (1.0 - up))


func _part(part: int) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step: int in PART_STEPS + 1:
		var angle: float = TAU * (part + float(step) / PART_STEPS) / PARTS
		var way: Vector2 = Vector2.from_angle(angle)
		for ring: int in RINGS:
			var at: Vector2 = CENTER + way * _radius(ring)
			var height: float = _height(at)
			# Measured, not taken from the triangles: the parts must meet without a seam.
			var normal: Vector3 = Vector3(_height(at + Vector2.LEFT * 6.0) - _height(at + Vector2.RIGHT * 6.0), 12.0,
				_height(at + Vector2.UP * 6.0) - _height(at + Vector2.DOWN * 6.0)).normalized()
			var spots: float = _hills.get_noise_2dv(at * 5.0)
			var color: Color = FOREST.lerp(ROCK, smoothstep(95.0, 135.0, height + spots * 40.0))
			color = color.lerp(ROCK, smoothstep(0.75, 0.55, normal.y))
			color = color.lerp(SNOW, smoothstep(165.0, 200.0, height + spots * 45.0) * smoothstep(0.5, 0.72, normal.y))
			tool.set_color(color)
			tool.set_normal(normal)
			tool.add_vertex(Vector3(at.x, height, at.y))
	for step: int in PART_STEPS:
		for ring: int in RINGS - 1:
			var a: int = step * RINGS + ring
			var b: int = a + RINGS
			for index: int in [a, a + 1, b, b, a + 1, b + 1]:
				tool.add_index(index)
	return tool.commit()


## Rings lie closer together where the ground is near.
func _radius(ring: int) -> float:
	return lerpf(NEAR_M, FAR_M, pow(float(ring) / (RINGS - 1), 1.25))
