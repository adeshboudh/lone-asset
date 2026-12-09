extends Camera3D
# SCOPE CAMERA for picture-in-picture optics. Lives inside the optic's SubViewport (see
# attachments/acog/ACOG_Active.tscn). Every physics frame, while the optic is visible, it copies
# the optic's world transform and spins 180 degrees around Y (the optic faces the shooter, the
# camera must look the other way, down the barrel). `owner` = the optic scene root (Optic.gd).
# Optic.gd handles on/off (viewport.disable_3d, cull_mask); this script only follows.

func _physics_process(_delta):
	if owner.visible:
		global_transform = owner.global_transform * Transform3D(Basis(), Vector3.ZERO).rotated(Vector3.UP, PI)
