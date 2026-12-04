class_name GunMaterials
# Helper: paints a gun glb with the game's shader materials. The glb has geometry + animation only; the
# shipped rig .tscn stores the material assignments, our rig scenes store the three materials as WeaponRig
# exports (gun_material, sleeve_material, glove_material) and WeaponRig._ready() calls apply() with them.
# Was scripts/rig/ak12_materials.gd (class AK12Materials, AK-12 paths hardcoded); renamed in Task 7 so every gun
# (weapons/ak12/ak12_rig.tscn, weapons/glock17/glock17_rig.tscn, ...) can pass its own material.
# Points to: nothing itself; typical inputs are weapons/<id>/MT_<Gun>.tres, character/MT_Jacket_M62_Sleeves.tres,
# character/MT_Gloves_Leather.tres.

# Every MeshInstance3D under the skeleton: "MS_Arms" gets sleeves on surface 0 and gloves on surface 1 (the
# arms mesh has that name in every gun glb); a mesh named in `per_mesh` (node name -> Material; WeaponRig's
# mesh_materials, e.g. the Mosin bullet -> weapons/mosin/MT_Mosin_Bullet.tres, or a brass stand-in that
# tools/make_rig.py writes when the original material is not in the sandbox) gets that material; every other
# mesh gets `gun_material` as a full override. (Task 9: per_mesh added.) A per_mesh value
# may also be an Array with one material per surface (e.g. the HK416 body).
# Also moves every gun/arm mesh to render layer 2, like the original rig. The scope camera inside a
# picture-in-picture optic hides layer 2, so the gun and the optic do not render into the scope image.
static func apply(skeleton: Skeleton3D, gun_material: Material, sleeves: Material, gloves: Material, per_mesh: Dictionary = {}) -> void:
	for m in skeleton.get_children():
		if m is MeshInstance3D:
			m.layers = 2
			if m.name == "MS_Arms":
				m.set_surface_override_material(0, sleeves)  # sleeves
				m.set_surface_override_material(1, gloves)   # gloves
			elif per_mesh.get(String(m.name)) is Array:   # one material per surface
				var surfaces: Array = per_mesh[String(m.name)]
				for i in surfaces.size():
					m.set_surface_override_material(i, surfaces[i])
			elif per_mesh.has(String(m.name)):
				m.material_override = per_mesh[String(m.name)]
			else:
				m.material_override = gun_material
