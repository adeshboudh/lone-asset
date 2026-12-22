@tool
extends Node3D
# OPTIC (sight) ATTACHMENT SCRIPT. Sits on the root of an optic scene such as
# attachments/kobra/Kobra_Active.tscn. It does little for a plain red dot: it only HOLDS data that
# WeaponRig.gd reads when the optic is equipped:
#   attachmentData  -> attachments/kobra/Kobra.tres (scope? variable zoom? reticle sizes)
#   reticle         -> the reticle material (shader shaders/Reticle.gdshader)
#   railMovement / minPosition / maxPosition / defaultPosition
#                   -> can slide along the rail (hold Ctrl + mouse wheel); z limits in metres
#   slideFollow     -> optic rides on the slide bone (used by pistol-style guns)
# The "PIP" block (viewport, camera, mask) is only for magnified picture-in-picture scopes like
# the ACOG; the physics_process below manages that scope camera and is skipped for Kobra
# (no viewport set). `@tool` lets the editor button `calculate` run in the editor.


var gameData = preload("res://resources/GameData.tres")

# --- Exports: set per optic in its scene ---
# attachmentData = stats (scope? reticle sizes); reticle = reticle material; secondary = optional second sight node.
@export var attachmentData: AttachmentData
@export var reticle: Material
@export var secondary: Node3D

# Editor-only button: stores the current z as defaultPosition (and the slide offsets).
@export var calculate: bool = false:
	set = ExecuteCalculate

# Picture-in-picture wiring (only filled in for magnified scopes): mesh = lens MeshInstance3D whose material is
# swapped; viewport/camera = off-screen render; PIP = material showing the viewport; mask = clear-lens material;
# maskIndex = which surface of `mesh` to swap.
@export_group("PIP")
@export var mesh: MeshInstance3D
@export var viewport: SubViewport
@export var camera: Camera3D
@export var PIP: Material
@export var mask: Material
@export var maskIndex: int

# What the optic can do: slide along the rail; follow the gun's slide bone (pistol-style).
@export_group("Abilities")
@export var railMovement = false
@export var slideFollow = false

# Rail slide limits (metres along z).
@export_group("Rail")
@export var minPosition = 0.0
@export var maxPosition = 0.0

# defaultPosition = rest position on the rail; slideOffset* = offset from the slide bone for slide-following optics.
@export_group("Values")
@export var defaultPosition = 0.0
@export var slideOffsetY = 0.0
@export var slideOffsetZ = 0.0

# How often the scope check below runs, in physics frames (10 when visible, 100 when hidden) to save CPU.
var processCycle: int

# ExecuteCalculate(): editor-only button. Records the current z as the default rail position and, for
# slide-following optics, the offset from the slide bone.
func ExecuteCalculate(_value: bool) -> void :
	defaultPosition = position.z

	if slideFollow:
		var skeleton = owner.skeleton
		var slideTransform = skeleton.get_bone_global_pose(owner.slideIndex)
		var slidePosition = skeleton.to_global(slideTransform.origin)
		slideOffsetY = position.y - slidePosition.y
		slideOffsetZ = position.z - slidePosition.z

	calculate = false

# _physics_process(): manage the scope picture. Does nothing in the editor or for optics without a viewport (red dots).
func _physics_process(_delta) -> void :

	if Engine.is_editor_hint():
		return


	if !viewport:
		return


	# Check often when the optic is equipped, rarely when hidden; then only act every processCycle-th frame.
	if visible: processCycle = 10
	else: processCycle = 100


	if Engine.get_physics_frames() % processCycle == 0:

		if visible:

			# Equipped + picture-in-picture ON: put the scope-image material on the lens. While aiming, switch the scope
			# camera on (3D rendering enabled, see layers 1/3/4 but not 2 = gun and optic) and show the image;
			# when not aiming, switch the viewport off and blank the picture to save GPU.
			if gameData.PIP:

				mesh.set_surface_override_material(maskIndex, PIP)

				if gameData.isAiming && !gameData.secondaryOptic:
					viewport.disable_3d = false
					camera.set_cull_mask_value(1, true)
					camera.set_cull_mask_value(2, false)
					camera.set_cull_mask_value(3, true)
					camera.set_cull_mask_value(4, true)
					PIP.set_shader_parameter("active", true)

				else:
					PIP.set_shader_parameter("active", false)
					viewport.disable_3d = true
					camera.cull_mask = 0

			# Equipped + PIP OFF: clear mask lens, camera off (the main camera does the fake zoom instead).
			else:

				mesh.set_surface_override_material(maskIndex, mask)

				PIP.set_shader_parameter("active", false)
				viewport.disable_3d = true
				camera.cull_mask = 0


		# Optic hidden (not equipped): make sure the scope camera is off.
		else:

			PIP.set_shader_parameter("active", false)
			viewport.disable_3d = true
			camera.cull_mask = 0
