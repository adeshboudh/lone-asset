class_name PipPauseBridge
extends RefCounted
## Task 6: pause settles PIP with the aim state (Review Focus row 5).
## The scope picture is driven per-physics-frame by Optic, which freezes with
## the tree while paused: a viewport left enabled would stay lit behind the
## pause menu, and the aim flag would go stale. Settle clears the transient
## aim state (isAiming/isFiring/isScoped) and forces every equipped optic
## viewport dark (disable_3d, cull_mask 0, PIP shader off). On resume Optic
## re-enables purely from the aim state, so no viewport can leak across the
## pause/resume cycle: viewports are only ever toggled, never created.
## Aim state is transient by construction: it lives in the GameData.tres
## runtime flags only, and Saves never reads those flags (persist nothing).

## Called from the Game pause path; safe with no player or no optics.
static func settle_on_pause(tree: SceneTree) -> void:
	if tree == null:
		return
	var gd: Resource = load("res://resources/GameData.tres")
	gd.set("isAiming", false)
	gd.set("isFiring", false)
	gd.set("isScoped", false)
	var player: Node = tree.get_first_node_in_group(&"player")
	if player == null:
		return
	var mount: Node3D = null
	if player is PlayerCore:
		mount = (player as PlayerCore).get_mount()
	else:
		mount = player.get_node_or_null("../Camera/Manager") as Node3D
	if mount == null:
		push_warning("PipPauseBridge: no gun mount under player; PIP viewports left as-is")
		return
	for rig: Node in mount.get_children():
		var attachments: Node = rig.get("attachments") as Node
		if attachments == null:
			continue
		for child: Node in attachments.get_children():
			if child == null or not is_instance_valid(child):
				continue
			var viewport: SubViewport = child.get("viewport") as SubViewport
			if viewport == null or not is_instance_valid(viewport):
				continue
			viewport.disable_3d = true
			var scope_camera: Camera3D = child.get("camera") as Camera3D
			if scope_camera != null and is_instance_valid(scope_camera):
				scope_camera.cull_mask = 0
			var pip: Material = child.get("PIP") as Material
			if pip is ShaderMaterial:
				(pip as ShaderMaterial).set_shader_parameter("active", false)
