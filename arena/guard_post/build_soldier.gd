extends Node
## Developer tool: makes the soldier look for guards from the agent model, the Kimodo motion clips and the AKM.
##   godot --headless --path . res://arena/guard_post/build_soldier.tscn
## Legs, hips, spine and head come from the clips; the arms are solved so that both hands stay on the rifle.

const OUT: String = "res://game/ai/guard/soldier/"
const CLIPS: String = "res://content/animations/source/kimodo/"
const MODEL: String = "res://content/characters/agent/agent_body.glb"
const RIFLE: String = "res://weapons/akm/MS_AKM_Animated.glb"
const RIFLE_MATERIAL: String = "res://weapons/akm/MT_AKM.tres"
const AGENT: String = "res://content/characters/agent/"
const FPS: float = 30.0
const RELOAD_FRAMES: int = 72
## Left hand on the handguard, and on the front of the magazine: [wrist, fingers, thumb] in the rifle's space.
const SUPPORT: Array[Vector3] = [Vector3(0.055, -0.07, 0.15), Vector3(-0.5, 0.05, 0.85), Vector3(0.85, 0.25, 0.5)]
const ON_MAGAZINE: Array[Vector3] = [Vector3(0.085, -0.17, 0.2), Vector3(-0.95, 0.1, 0.1), Vector3(0.1, 1.0, 0.1)]
## Pouch on the vest that magazines come from, in the soldier's rest pose.
const POUCH: Vector3 = Vector3(0.17, 1.08, 0.2)

## Soldier bone, the clip joint it follows, and the joints giving the direction both must share.
## [bone, bone the segment points at, clip joint, clip joint the segment points at]
const MAP: Array = [
	["Bone", "Bone_003", "Hips", "Chest"],
	["Bone_002", "Bone_003", "Spine2", "Chest"],
	["Bone_003", "Bone_004", "Chest", "Neck1"],
	["Bone_004", "Bone_005", "Neck1", "Head"],
	["Bone_005", "", "Head", ""],
	["Bone_007", "Bone_008", "LeftLeg", "LeftShin"],
	["Bone_008", "Bone_009", "LeftShin", "LeftFoot"],
	["Bone_009", "", "LeftFoot", ""],
	["Bone_010", "Bone_011", "RightLeg", "RightShin"],
	["Bone_011", "Bone_012", "RightShin", "RightFoot"],
	["Bone_012", "", "RightFoot", ""],
]
const FINGERS: Array = [["Bone_019", "Bone_023", "Bone_027", "Bone_031"], ["Bone_020", "Bone_024", "Bone_028", "Bone_032"],
	["Bone_021", "Bone_025", "Bone_029", "Bone_033"], ["Bone_022", "Bone_026", "Bone_030", "Bone_034"]]
const FINGERS_R: Array = [["Bone_042", "Bone_046", "Bone_050", "Bone_054"], ["Bone_043", "Bone_047", "Bone_051", "Bone_055"],
	["Bone_044", "Bone_048", "Bone_052", "Bone_056"], ["Bone_045", "Bone_049", "Bone_053", "Bone_057"]]

var _skeleton: Skeleton3D
var _rest: Array[Transform3D] = []
## Where the skeleton starts, above the ground.
var _base: Vector3
var _joints: Dictionary = {}  # name -> {parent, offset, channel, count}
var _order: Array[String] = []
var _frames: Array[PackedFloat32Array] = []
var _reference: Dictionary = {}
## The clip being made changes the magazine.
var _reloading: bool = false


func _ready() -> void:
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	add_child(model)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	_base = (_skeleton.get_parent() as Node3D).position
	for i: int in _skeleton.get_bone_count():
		_rest.append(_skeleton.get_bone_global_rest(i))
	_read_clip("idle")
	_reference = _pose(0)
	print("joints: ", ", ".join(_order.filter(func(n: String) -> bool: return not n.contains("Hand"))))
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"idle", _make(0, 240, true, _low()))
	library.add_animation(&"aim", _make(0, 240, true, _aim()))
	library.add_animation(&"ready", _make(0, 240, true, _ready_hold()))
	_reloading = true
	library.add_animation(&"reload", _make(0, RELOAD_FRAMES, false, _aim()))
	_reloading = false
	_read_clip("guard_patrol")
	var loop: Vector2i = _find_loop()
	print("walk loop ", loop, " speed ", _speed(loop))
	library.add_animation(&"walk", _make(loop.x, loop.y, true, _low()))
	library.add_animation(&"aim_walk", _make(loop.x, loop.y, true, _aim()))
	library.add_animation(&"ready_walk", _make(loop.x, loop.y, true, _ready_hold()))
	for clip: StringName in [&"walk", &"aim_walk", &"ready_walk"]:
		library.get_animation(clip).set_meta(&"speed", _speed(loop))
	_read_clip("sprint")
	loop = _find_loop()
	print("run loop ", loop, " speed ", _speed(loop))
	library.add_animation(&"run", _make(loop.x, loop.y, true, _low()))
	library.get_animation(&"run").set_meta(&"speed", _speed(loop))
	print("Clips: ", error_string(ResourceSaver.save(library, OUT + "soldier_clips.res", ResourceSaver.FLAG_COMPRESS)))
	_save_rifle()
	_save_uniform(model)
	get_tree().quit()


# --- Clips --------------------------------------------------------------------------------------------

func _read_clip(clip: String) -> void:
	_joints.clear()
	_order.clear()
	_frames.clear()
	var stack: Array[String] = []
	var name_now: String = ""
	var channel: int = 0
	var motion: bool = false
	for raw: String in FileAccess.get_file_as_string(CLIPS + clip + ".bvh").split("\n"):
		var words: PackedStringArray = raw.strip_edges().replace("\t", " ").split(" ", false)
		if words.is_empty():
			continue
		if motion:
			if words[0] != "Frames:" and words[0] != "Frame":
				var row: PackedFloat32Array = PackedFloat32Array()
				for word: String in words:
					row.append(word.to_float())
				_frames.append(row)
			continue
		match words[0]:
			"ROOT", "JOINT":
				name_now = words[1]
				_joints[name_now] = {"parent": stack.back() if not stack.is_empty() else "", "offset": Vector3.ZERO}
				_order.append(name_now)
			"End":
				name_now = ""
			"{":
				stack.append(name_now)
			"}":
				stack.pop_back()
			"OFFSET":
				if name_now != "":
					_joints[name_now].offset = Vector3(words[1].to_float(), words[2].to_float(), words[3].to_float()) * 0.01
			"CHANNELS":
				_joints[name_now].channel = channel
				_joints[name_now].count = words[1].to_int()
				channel += words[1].to_int()
			"MOTION":
				motion = true


## Every joint's place in the world at a frame.
func _pose(frame: int) -> Dictionary:
	var result: Dictionary = {}
	var row: PackedFloat32Array = _frames[clampi(frame, 0, _frames.size() - 1)]
	for joint: String in _order:
		var info: Dictionary = _joints[joint]
		var at: int = info.channel
		var origin: Vector3 = info.offset
		if info.count == 6:
			origin = Vector3(row[at], row[at + 1], row[at + 2]) * 0.01
			at += 3
		var turn: Basis = Basis(Vector3.BACK, deg_to_rad(row[at])) * Basis(Vector3.UP, deg_to_rad(row[at + 1])) \
			* Basis(Vector3.RIGHT, deg_to_rad(row[at + 2]))
		var local: Transform3D = Transform3D(turn, origin)
		result[joint] = (result[info.parent] as Transform3D) * local if info.parent != "" else local
	return result


## The two frames whose legs match best, one or more whole steps apart.
func _find_loop() -> Vector2i:
	var shapes: Array[PackedVector3Array] = []
	for f: int in _frames.size():
		var pose: Dictionary = _pose(f)
		var points: PackedVector3Array = PackedVector3Array()
		for joint: String in ["LeftShin", "LeftFoot", "RightShin", "RightFoot"]:
			points.append(pose[joint].origin - pose["Hips"].origin)
		shapes.append(points)
	var best: Vector2i = Vector2i(0, _frames.size() - 1)
	var best_error: float = INF
	var last: int = _frames.size() - 12
	for a: int in range(20, last - 16):
		for b: int in range(a + 16, mini(a + 90, last)):
			var error: float = 0.0
			for i: int in 4:
				error += shapes[a][i].distance_to(shapes[b][i])
				error += shapes[a + 2][i].distance_to(shapes[b + 2][i])
			if error < best_error:
				best_error = error
				best = Vector2i(a, b)
	return best


func _speed(loop: Vector2i) -> float:
	var move: Vector3 = _pose(loop.y)["Hips"].origin - _pose(loop.x)["Hips"].origin
	return Vector2(move.x, move.z).length() / ((loop.y - loop.x) / FPS)


# --- Retarget -----------------------------------------------------------------------------------------

## Rifle held low across the body, in the soldier's rest pose (left is +X, forward is +Z).
func _low() -> Transform3D:
	return _held(Vector3(-0.13, 1.17, 0.25), Vector3(0.62, -0.42, 0.66))


## Rifle at the shoulder.
func _aim() -> Transform3D:
	return _held(Vector3(-0.09, 1.45, 0.27), Vector3(0.05, 0.0, 1.0))


## Stock at the shoulder, muzzle lowered: searching.
func _ready_hold() -> Transform3D:
	return _held(Vector3(-0.1, 1.35, 0.27), Vector3(0.12, -0.38, 0.92))


## Rifle pulled in, muzzle up and rolled so the magazine points to the left hand.
func _reload_hold() -> Transform3D:
	var hold: Transform3D = _held(Vector3(-0.12, 1.36, 0.25), Vector3(0.22, 0.3, 0.93))
	return hold * Transform3D(Basis(Vector3.BACK, deg_to_rad(28.0)), Vector3.ZERO)


## 0 to 1 between two moments of the reload, given as shares of its length.
func _during(share: float, from: float, to: float) -> float:
	return smoothstep(from, to, share)


func _held(at: Vector3, muzzle: Vector3) -> Transform3D:
	var z: Vector3 = muzzle.normalized()
	var x: Vector3 = Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), at - _base)


func _make(from: int, to: int, looped: bool, held: Transform3D) -> Animation:
	var animation: Animation = Animation.new()
	var length: int = to - from
	animation.length = length / FPS
	animation.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	var bones: Array[int] = []
	for entry: Array in MAP:
		bones.append(_bone(entry[0]))
	for b: String in ["Bone_006", "Bone_013", "Bone_014", "Bone_015", "Bone_035", "Bone_036", "Bone_037", "Bone_038"]:
		bones.append(_bone(b))
	for chain: Array in FINGERS + FINGERS_R:
		for b: String in chain:
			bones.append(_bone(b))
	var path: String = "Skeleton3D:"
	var tracks: Dictionary = {}
	for b: int in bones:
		var track: int = animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, path + _skeleton.get_bone_name(b))
		tracks[b] = track
	var hips: int = animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(hips, path + _skeleton.get_bone_name(_bone("Bone")))
	var rifle_at: int = animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(rifle_at, "Rifle")
	var rifle_turn: int = animation.add_track(Animation.TYPE_ROTATION_3D)
	animation.track_set_path(rifle_turn, "Rifle")
	# Every clip places the magazine, so one cut short never leaves it in the air.
	var magazine: int = animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(magazine, "Rifle/Kick/Magazine")
	var first: Dictionary = _solve(from, from, to, looped, held)
	var blend: int = 8
	for f: int in range(0, length + 1):
		var solved: Dictionary = _solve(from + f, from, to, looped, held)
		if looped and f > length - blend:
			# Ease the last frames into the ones before the start, so the loop closes without a jump.
			var before: Dictionary = _solve(maxi(from + f - length, 0), from, to, looped, held)
			var w: float = float(f - (length - blend)) / blend
			for key: Variant in solved:
				solved[key] = (solved[key] as Transform3D).interpolate_with(before[key], w)
		if looped and f == length:
			solved = first
		var t: float = f / FPS
		for b: int in bones:
			animation.rotation_track_insert_key(tracks[b], t, (solved[b] as Transform3D).basis.get_rotation_quaternion())
		animation.position_track_insert_key(hips, t, (solved[_bone("Bone")] as Transform3D).origin)
		animation.position_track_insert_key(rifle_at, t, (solved["rifle"] as Transform3D).origin)
		animation.rotation_track_insert_key(rifle_turn, t, (solved["rifle"] as Transform3D).basis.get_rotation_quaternion())
		if _reloading or f == 0:
			animation.position_track_insert_key(magazine, t, (solved["magazine"] as Transform3D).origin)
	return animation


## Local bone poses (and the rifle's place) for one frame.
func _solve(frame: int, from: int, to: int, looped: bool, held: Transform3D) -> Dictionary:
	var pose: Dictionary = _pose(frame)
	var scale_up: float = (_rest[_bone("Bone_007")].origin.y + _base.y) / _reference["LeftLeg"].origin.y
	var global: Dictionary = {}
	for entry: Array in MAP:
		var b: int = _bone(entry[0])
		var delta: Basis = pose[entry[2]].basis * (_reference[entry[2]].basis as Basis).inverse()
		var align: Basis = Basis.IDENTITY
		if entry[1] != "" and not entry[0] in ["Bone", "Bone_002", "Bone_003", "Bone_004"]:
			var mine: Vector3 = _rest[_bone(entry[1])].origin - _rest[b].origin
			var theirs: Vector3 = _reference[entry[3]].origin - _reference[entry[2]].origin
			align = Basis(Quaternion(mine.normalized(), theirs.normalized()))
		global[b] = Transform3D(delta * align * _rest[b].basis, Vector3.ZERO)
	# Hips follow the clip up and down and side to side, not forward.
	var root: int = _bone("Bone")
	var home: Vector3 = _reference["Hips"].origin
	var hips: Vector3 = pose["Hips"].origin
	var start: Vector3 = _pose(from)["Hips"].origin
	var end: Vector3 = _pose(to)["Hips"].origin
	var travel: Vector3 = start.lerp(end, float(frame - from) / (to - from)) if looped else start
	var move: Vector3 = Vector3(hips.x - travel.x, hips.y - home.y, hips.z - travel.z) * scale_up
	# The model's first bone sits behind and above the real hip joint, so turn it about the joint.
	var joint: Vector3 = (_rest[_bone("Bone_007")].origin + _rest[_bone("Bone_010")].origin) * 0.5
	var turned: Basis = (global[root] as Transform3D).basis * _rest[root].basis.inverse()
	global[root] = Transform3D((global[root] as Transform3D).basis, joint + move + turned * (_rest[root].origin - joint))
	var result: Dictionary = {}
	for b: int in _skeleton.get_bone_count():
		var parent: int = _skeleton.get_bone_parent(b)
		var local: Transform3D = _skeleton.get_bone_rest(b)
		if parent < 0:
			if not global.has(b):
				global[b] = local
		elif global.has(b) and b != root:
			global[b] = Transform3D((global[b] as Transform3D).basis, (global[parent] as Transform3D) * local.origin)
		elif b != root:
			global[b] = (global[parent] as Transform3D) * local
	var chest: int = _bone("Bone_003")
	var on_chest: Transform3D = (global[chest] as Transform3D) * _rest[chest].affine_inverse()
	var share: float = float(frame - from) / (to - from)
	var away: float = _during(share, 0.0, 0.2) * (1.0 - _during(share, 0.8, 1.0)) if _reloading else 0.0
	var rifle: Transform3D = on_chest * held.interpolate_with(_reload_hold(), away)
	if _reloading:
		# The new magazine is pushed home.
		rifle.origin += on_chest.basis.y * 0.02 * _during(share, 0.69, 0.73) * (1.0 - _during(share, 0.73, 0.8))
	var left: Array[Vector3] = SUPPORT.duplicate()
	if _reloading:
		var on_magazine: float = _during(share, 0.08, 0.22) * (1.0 - _during(share, 0.76, 0.92))
		for i: int in 3:
			left[i] = SUPPORT[i].lerp(ON_MAGAZINE[i], on_magazine)
		# Out of the rifle, down to the pouch, and back up with a full one.
		var out: float = _during(share, 0.24, 0.3) * (1.0 - _during(share, 0.64, 0.71))
		var to_pouch: float = _during(share, 0.28, 0.43) * (1.0 - _during(share, 0.5, 0.66))
		left[0] += Vector3(0.0, -0.09, 0.02) * out
		left[0] = left[0].lerp(rifle.affine_inverse() * (on_chest * (POUCH - _base)), to_pouch)
	_arm(global, ["Bone_036", "Bone_037", "Bone_038"], rifle, Vector3(-0.035, -0.075, -0.13), Vector3(0.1, -0.35, 1.0),
		Vector3.UP, -1.0, on_chest.basis * Vector3(-0.75, -0.8, -0.35), 1.0)
	_arm(global, ["Bone_013", "Bone_014", "Bone_015"], rifle, left[0], left[1],
		left[2], 1.0, on_chest.basis * Vector3(0.6, -0.9, -0.1), 1.0)
	_curl(global, FINGERS, 1.0, 1.0)
	_curl(global, FINGERS_R, -1.0, 1.0)
	for b: int in _skeleton.get_bone_count():
		var parent: int = _skeleton.get_bone_parent(b)
		result[b] = (global[parent] as Transform3D).affine_inverse() * (global[b] as Transform3D) if parent >= 0 else global[b]
	result["rifle"] = rifle
	# The magazine goes where the hand really got to.
	var carried: Vector3 = Vector3.ZERO
	if _reloading and share > 0.23 and share < 0.72:
		carried = rifle.affine_inverse() * (global[_bone("Bone_015")] as Transform3D).origin - ON_MAGAZINE[0]
	result["magazine"] = Transform3D(Basis.IDENTITY, carried)
	return result


## Bends an arm so the wrist reaches `wrist` on the rifle, with the elbow towards `pole`.
func _arm(global: Dictionary, names: Array, rifle: Transform3D, wrist: Vector3, fingers: Vector3, thumb: Vector3,
		side: float, pole: Vector3, weight: float) -> void:
	var upper: int = _bone(names[0])
	var lower: int = _bone(names[1])
	var hand: int = _bone(names[2])
	var shoulder: Vector3 = global[upper].origin
	var target: Vector3 = rifle * wrist
	var a: float = _rest[upper].origin.distance_to(_rest[lower].origin)
	var b: float = _rest[lower].origin.distance_to(_rest[hand].origin)
	var reach: Vector3 = target - shoulder
	var distance: float = clampf(reach.length(), 0.05, (a + b) * 0.995)
	var along: Vector3 = reach.normalized()
	var out: Vector3 = (pole - along * pole.dot(along)).normalized()
	var cosine: float = clampf((a * a + distance * distance - b * b) / (2.0 * a * distance), -1.0, 1.0)
	var elbow: Vector3 = shoulder + along * a * cosine + out * a * sqrt(1.0 - cosine * cosine)
	var end: Vector3 = shoulder + along * distance
	var before: Array[Basis] = [global[upper].basis, global[lower].basis, global[hand].basis]
	var up: Basis = Basis(Quaternion(before[0] * _toward(upper, lower), (elbow - shoulder).normalized())) * before[0]
	up = before[0].slerp(up, weight)
	global[upper] = Transform3D(up.orthonormalized(), shoulder)
	var elbow_now: Vector3 = shoulder + (global[upper].basis as Basis) * _toward(upper, lower) * a
	var fore: Basis = global[upper].basis * _rest[upper].basis.inverse() * _rest[lower].basis
	fore = Basis(Quaternion((fore * _toward(lower, hand)).normalized(), (end - elbow_now).normalized())) * fore
	global[lower] = Transform3D(before[1].slerp(fore.orthonormalized(), weight).orthonormalized(), elbow_now)
	var wrist_now: Vector3 = elbow_now + (global[lower].basis as Basis) * _toward(lower, hand) * b
	# The hand's own frame at rest: fingers, thumb side and palm.
	var knuckles: String = "Bone_024" if side > 0.0 else "Bone_047"
	var rest_frame: Basis = _frame(_rest[_bone(knuckles)].origin - _rest[hand].origin, Vector3.BACK)
	var want: Basis = rifle.basis * _frame(fingers, thumb)
	var hand_basis: Basis = want * rest_frame.inverse() * _rest[hand].basis
	global[hand] = Transform3D(before[2].slerp(hand_basis.orthonormalized(), weight).orthonormalized(), wrist_now)


func _frame(fingers: Vector3, thumb: Vector3) -> Basis:
	var f: Vector3 = fingers.normalized()
	var t: Vector3 = (thumb - f * thumb.dot(f)).normalized()
	return Basis(f, t, f.cross(t))


## Direction from one bone to the next, in the first bone's own space.
func _toward(from: int, to: int) -> Vector3:
	return (_rest[from].basis.inverse() * (_rest[to].origin - _rest[from].origin)).normalized()


## Closes the fingers towards the palm.
func _curl(global: Dictionary, chains: Array, side: float, weight: float) -> void:
	for chain: Array in chains:
		var first: int = _bone(chain[0])
		var hand: int = _skeleton.get_bone_parent(first)
		var knuckle: int = _bone(chain[1])
		var fingers: Vector3 = (_rest[knuckle].origin - _rest[hand].origin).normalized()
		var palm: Vector3 = fingers.cross(Vector3.BACK).normalized() * side
		var axis: Vector3 = fingers.cross(palm).normalized()
		var hand_turn: Basis = (global[hand].basis as Basis) * _rest[hand].basis.inverse()
		var bend: float = 0.0
		for i: int in chain.size():
			var b: int = _bone(chain[i])
			var parent: int = _skeleton.get_bone_parent(b)
			bend += [0.0, 0.75, 0.8, 0.5][i] * (0.35 + 0.65 * weight)
			var at: Vector3 = (global[parent] as Transform3D) * _skeleton.get_bone_rest(b).origin
			global[b] = Transform3D((hand_turn * Basis(axis, bend) * _rest[b].basis).orthonormalized(), at)


func _bone(bone: String) -> int:
	var index: int = _skeleton.find_bone(bone)
	if index < 0:
		index = _skeleton.find_bone(bone.replace("_", "."))
	assert(index >= 0, "No bone " + bone)
	return index


# --- Rifle --------------------------------------------------------------------------------------------

## The player's AKM as still meshes, without arms, with lower-detail versions for distance. The magazine is its own
## mesh so that a reload can take it out.
func _save_rifle() -> void:
	var source: Node = (load(RIFLE) as PackedScene).instantiate()
	var parts: Array[Node] = source.find_children("MS_AKM_*", "MeshInstance3D", true, false)
	_save_parts(parts.filter(func(part: Node) -> bool: return part.name != &"MS_AKM_Magazine"), "guard_rifle.res")
	_save_parts(parts.filter(func(part: Node) -> bool: return part.name == &"MS_AKM_Magazine"), "guard_magazine.res")
	source.free()


func _save_parts(parts: Array[Node], file: String) -> void:
	var importer: ImporterMesh = ImporterMesh.new()
	for part: MeshInstance3D in parts:
		for s: int in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(s)
			arrays[Mesh.ARRAY_BONES] = null
			arrays[Mesh.ARRAY_WEIGHTS] = null
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, load(RIFLE_MATERIAL))
	importer.generate_lods(25.0, 60.0, [])
	print(file, ": ", error_string(ResourceSaver.save(importer.get_mesh(), OUT + file, ResourceSaver.FLAG_COMPRESS)))


# --- Uniform ------------------------------------------------------------------------------------------

## The guards serve nobody real: the flags on the agent's sleeves and chest become plain dark patches.
func _save_uniform(model: Node3D) -> void:
	for entry: Array in [["jaket", [Rect2i(285, 670, 100, 110), Rect2i(1835, 460, 95, 105)]], ["bproof", [Rect2i(1564, 176, 100, 56)]]]:
		var image: Image = Image.load_from_file(AGENT + "agent_body_pol_%s_a.jpg" % entry[0])
		image.convert(Image.FORMAT_RGB8)
		for box: Rect2i in entry[1]:
			for y: int in range(box.position.y, box.end.y):
				for x: int in range(box.position.x, box.end.x):
					var c: Color = image.get_pixel(x, y)
					if c.r > c.g * 1.45 or c.get_luminance() > 0.4 and c.s < 0.25:
						image.set_pixel(x, y, Color(0.1, 0.105, 0.095) * (0.8 + c.v * 0.4))
		var texture: Texture2D = ForestTextures.save(image, OUT + "t_soldier_%s.res" % entry[0])
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var material: BaseMaterial3D = part.get_active_material(0)
			if material.albedo_texture != null and material.albedo_texture.resource_path.contains("pol_%s_" % entry[0]):
				var own: BaseMaterial3D = material.duplicate()
				own.albedo_texture = texture
				print("Uniform: ", part.name, " ", error_string(ResourceSaver.save(own, OUT + "m_soldier_%s.tres" % entry[0])))
