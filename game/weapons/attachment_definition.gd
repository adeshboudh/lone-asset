class_name AttachmentDefinition
extends Resource
## One mountable attachment (design §5.1): an optic, muzzle device or laser.
## Ported from the sandbox attachment stats (`tools/weapons/import_rtv.py`); the
## mount itself (which gun, where on the rail) lives in the gun's viewmodel data.

@export var id: StringName
@export var display_name: String

## Optic, muzzle or laser (the sandbox `subtype`).
@export var subtype: StringName = &"optic"

@export_group("Optics")
## True magnification (picture-in-picture scope); false is a plain dot sight.
@export var scope: bool = false
@export var variable_zoom: bool = false
@export var secondary_sight: bool = false
## Needs the gun's rail adapter instead of its own mount.
@export var needs_rail_adapter: bool = false
## Height of the flip-up secondary sight above the optic origin (m): counts
## toward the aim offset while flipped (HMR 0.038). 0 = no second sight.
@export var secondary_height_m: float = 0.0
## Collimator dot size on plain sights (xyz in the sandbox file), and the same
## inside a scope picture.
@export var reticle_size: Vector3 = Vector3(0.1, 0.2, 0.3)
@export var reticle_size_pip: Vector3 = Vector3(0.1, 0.2, 0.3)

## Rail slide limits (m along z). 0/0 = fixed mount (every shipped optic).
@export var rail_min_m: float = 0.0
@export var rail_max_m: float = 0.0

@export_group("Presentation")
@export var icon: Texture2D
## The attachment model and one material per mesh surface, in order.
@export var mesh: Mesh
@export var surface_materials: Array[Material] = []
## Picture-in-picture scope (renders its own view) or laser (draws a beam).
@export var has_pip_view: bool = false
@export var is_laser: bool = false
## The beam mesh of a laser (its material is surface 0 of the file's material).
@export var beam_mesh: Mesh
