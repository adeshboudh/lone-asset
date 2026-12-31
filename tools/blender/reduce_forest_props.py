"""Cuts scanned stones, dead wood and ferns down to game size, each in up to three levels of detail.

The scans are "1k glTF" downloads from Poly Haven (CC0), one folder per model. Run from the project folder:

    blender -b --factory-startup -P tools/blender/reduce_forest_props.py -- <folder of the downloads> [picture folder]

Writes arena/forest/source/props/<name>.glb with the meshes <name>_LOD0, _LOD1, ... and no pictures; then run
arena/forest/build_forest.tscn. With a picture folder it also renders one picture of all reduced models.
"""
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = Path("arena/forest/source/props")
# Name: model, object in it, triangles of each level of detail.
PROPS = {
    "rock_a": ("rock_moss_set_01", "rock_moss_set_01_rock01", (900, 240, 60)),
    "rock_b": ("rock_moss_set_01", "rock_moss_set_01_rock04", (900, 240, 60)),
    "rock_c": ("rock_moss_set_02", "rock_moss_set_02_rock11", (800, 220, 60)),
    "rock_d": ("rock_moss_set_02", "rock_moss_set_02_rock10", (700, 200, 60)),
    "boulder_a": ("rock_moss_set_01", "rock_moss_set_01_rock01", (3000, 800, 160)),
    "boulder_b": ("rock_moss_set_01", "rock_moss_set_01_rock05", (3000, 800, 160)),
    "boulder_c": ("rock_moss_set_02", "rock_moss_set_02_rock11", (2800, 750, 150)),
    "log_a": ("dead_tree_trunk", "dead_tree_trunk", (900, 220, 50)),
    "log_b": ("dead_tree_trunk_02", "dead_tree_trunk_02", (1600, 400, 90)),
    "stump_a": ("tree_stump_01", "tree_stump_01", (1200, 300, 70)),
    "roots": ("pine_roots", "pine_roots_a", (1000, 260)),
    "fern_a": ("fern_02", "fern_02_a", (0,)),
    "fern_b": ("fern_02", "fern_02_b", (0,)),
    "fern_c": ("fern_02", "fern_02_d", (0,)),
}


def triangles(mesh: bpy.types.Mesh) -> int:
    mesh.calc_loop_triangles()
    return len(mesh.loop_triangles)


def reduce(source: bpy.types.Object, name: str, target: int) -> bpy.types.Object:
    """A copy with about `target` triangles; 0 keeps them all."""
    copy = source.copy()
    copy.data = source.data.copy()
    copy.name = copy.data.name = name
    bpy.context.scene.collection.objects.link(copy)
    if target:
        # The file cuts the surface along the seams of its picture; reducing it like that would tear it open there.
        whole = bmesh.new()
        whole.from_mesh(copy.data)
        bmesh.ops.remove_doubles(whole, verts=whole.verts, dist=0.0001)
        whole.to_mesh(copy.data)
        whole.free()
        less = copy.modifiers.new("less", "DECIMATE")
        less.ratio = min(1.0, target / triangles(copy.data))
        bpy.context.view_layer.objects.active = copy
        bpy.ops.object.modifier_apply(modifier="less")
        for face in copy.data.polygons:
            face.use_smooth = True
    return copy


def main() -> None:
    words = sys.argv[sys.argv.index("--") + 1:]
    folder = Path(words[0]).resolve()
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for model in sorted({entry[0] for entry in PROPS.values()}):
        bpy.ops.import_scene.gltf(filepath=str(folder / model / f"{model}.gltf"))
    shown = []
    for name, (_, source_name, levels) in PROPS.items():
        source = bpy.data.objects[source_name].copy()
        source.data = source.data.copy()
        # Standing in the middle of the ground plane.
        source.data.transform(bpy.data.objects[source_name].matrix_world)
        source.matrix_world.identity()
        corners = [Vector(v.co) for v in source.data.vertices]
        low = Vector(min(c[i] for c in corners) for i in range(3))
        high = Vector(max(c[i] for c in corners) for i in range(3))
        source.data.transform(Matrix.Translation((-(low.x + high.x) / 2, -(low.y + high.y) / 2, -low.z)))
        parts = [reduce(source, f"{name}_LOD{i}", target) for i, target in enumerate(levels)]
        bpy.ops.object.select_all(action="DESELECT")
        for part in parts:
            part.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str((OUT / f"{name}.glb").resolve()), export_format="GLB", use_selection=True,
                                  export_materials="NONE", export_yup=True)
        print("PROP", name, [triangles(p.data) for p in parts], [round(v, 2) for v in high - low])
        shown.append((parts, high - low))
    if len(words) > 1:
        picture(shown, words[1])


def picture(shown: list, folder: str) -> None:
    for thing in bpy.data.objects:
        thing.hide_render = True
    for i, (parts, size) in enumerate(shown):
        for level, part in enumerate(parts[:2]):
            part.hide_render = False
            part.scale = (2.0 / max(size),) * 3
            part.location = ((i % 5) * 5.0 + level * 2.3, -(i // 5) * 3.6, 0)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "TEXTURE"
    scene.display.shading.light = "STUDIO"
    scene.render.resolution_x, scene.render.resolution_y = 1500, 800
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    scene.collection.objects.link(camera)
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 26
    camera.location, camera.rotation_euler = (11, -28, 22), (0.87, 0, 0)
    scene.camera = camera
    scene.render.filepath = str(Path(folder) / "props.png")
    bpy.ops.render.render(write_still=True)


main()
