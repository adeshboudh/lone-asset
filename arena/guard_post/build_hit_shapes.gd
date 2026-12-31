extends Node
## Developer tool: makes the shapes bullets hit on a soldier from the soldier's own meshes, clothes and helmet included.
##   godot --headless --path . res://arena/guard_post/build_hit_shapes.tscn
## Run it again whenever the guards get another model or other clothes.

const SOLDIER: String = "res://game/ai/guard/soldier/guard_soldier.tscn"
const OUT: String = "res://game/ai/guard/soldier/hit_shapes.tscn"
## project.godot 3d_physics/layer_3
const HIT_LAYER: int = 1 << 2
## A vertex belongs to every part that moves it at least this much, so that neighbours overlap at the joints.
const MIN_WEIGHT: float = 0.35
## Bone -> zone. Bones that are not listed belong to the nearest listed one above them.
const PARTS: Dictionary[StringName, StringName] = {
	&"Bone.005": &"head",
	&"Bone.004": &"torso", &"Bone.003": &"torso", &"Bone.001": &"torso",
	&"Bone.013": &"limb", &"Bone.014": &"limb", &"Bone.015": &"limb",
	&"Bone.036": &"limb", &"Bone.037": &"limb", &"Bone.038": &"limb",
	&"Bone.007": &"limb", &"Bone.008": &"limb", &"Bone.009": &"limb",
	&"Bone.010": &"limb", &"Bone.011": &"limb", &"Bone.012": &"limb",
}


func _ready() -> void:
	var soldier: Node = (load(SOLDIER) as PackedScene).instantiate()
	var skeleton: Skeleton3D = soldier.find_children("*", "Skeleton3D", true, false)[0]
	var points: Dictionary[StringName, PackedVector3Array] = {}
	for bone: StringName in PARTS:
		points[bone] = PackedVector3Array()
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for s: int in mesh.mesh.get_surface_count():
			_collect(mesh, mesh.mesh.surface_get_arrays(s), skeleton, points)
	var root: Node3D = Node3D.new()
	root.name = "HitShapes"
	root.set_script(load("res://game/ai/guard/soldier/soldier_hit_shapes.gd"))
	for bone: StringName in PARTS:
		_add_part(root, bone, points[bone])
	var scene: PackedScene = PackedScene.new()
	scene.pack(root)
	print("Hit shapes: ", error_string(ResourceSaver.save(scene, OUT)))
	root.free()
	soldier.free()
	get_tree().quit()


## Sorts the vertices by part, each in the space of the part's bone.
func _collect(mesh: MeshInstance3D, arrays: Array, skeleton: Skeleton3D, points: Dictionary[StringName, PackedVector3Array]) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var holder: BoneAttachment3D = mesh.get_parent() as BoneAttachment3D
	if holder != null:  # a stiff piece, such as the helmet
		points[_part_of(skeleton, skeleton.find_bone(holder.bone_name))].append_array(mesh.transform * vertices)
		return
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each: int = bones.size() / vertices.size()
	var parts: Array[StringName] = []
	var to_bone: Array[Transform3D] = []
	for bind: int in mesh.skin.get_bind_count():
		var bone: int = mesh.skin.get_bind_bone(bind)
		if bone < 0:
			bone = skeleton.find_bone(mesh.skin.get_bind_name(bind))
		var part: StringName = _part_of(skeleton, bone)
		parts.append(part)
		var from_part: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone(part)).affine_inverse()
		to_bone.append(from_part * skeleton.get_bone_global_rest(bone) * mesh.skin.get_bind_pose(bind))
	for v: int in vertices.size():
		var shares: Dictionary[StringName, float] = {}
		var places: Dictionary[StringName, Vector3] = {}
		for i: int in range(v * each, (v + 1) * each):
			if weights[i] > 0.0:
				shares[parts[bones[i]]] = shares.get(parts[bones[i]], 0.0) + weights[i]
				places[parts[bones[i]]] = to_bone[bones[i]] * vertices[v]
		for part: StringName in shares:
			if shares[part] >= MIN_WEIGHT:
				points[part].append(places[part])


func _part_of(skeleton: Skeleton3D, bone: int) -> StringName:
	while bone >= 0 and not PARTS.has(StringName(skeleton.get_bone_name(bone))):
		bone = skeleton.get_bone_parent(bone)
	return StringName(skeleton.get_bone_name(bone)) if bone >= 0 else &"Bone.001"


func _add_part(root: Node3D, bone: StringName, points: PackedVector3Array) -> void:
	var cloud: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	# Only the outside matters, and triangles are what the engine makes a hull from.
	while points.size() % 3 != 0:
		points.append(points[0])
	arrays[Mesh.ARRAY_VERTEX] = points
	cloud.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var part: HitPart = HitPart.new()
	part.name = "%s_%s" % [PARTS[bone], String(bone).replace(".", "_")]
	part.bone = bone
	part.zone = PARTS[bone]
	part.collision_layer = HIT_LAYER
	part.collision_mask = 0
	# The parts are placed in the world by SoldierHitShapes.
	part.top_level = true
	part.set_meta(&"surface", &"flesh")
	root.add_child(part)
	part.owner = root
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = cloud.create_convex_shape(true, false)
	part.add_child(shape)
	shape.owner = root
	print(part.name, ": ", points.size(), " vertices, hull of ", (shape.shape as ConvexPolygonShape3D).points.size())
