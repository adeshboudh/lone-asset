class_name ImpactEffects
extends Node3D
## What a bullet does where it lands: hole, chips, puff and sound, by the surface it hit
## (data/surfaces/surface_table.tres). One per level. Bullets calls show_hit() through the group, so rigs also run in
## scenes without one. Everything is pooled.

const GROUP: StringName = &"impact_effects"
const SURFACES: SurfaceTable = preload("res://data/surfaces/surface_table.tres")
const DEBRIS: Texture2D = preload("res://content/effects/impacts/debris.png")
const BULLET_HOLE: Texture2D = preload("res://content/effects/impacts/bullet_hole.png")
const MAX_MARKS: int = 64
const MAX_CHIPS: int = 12
const MAX_PUFFS: int = 12
const MARK_SIZE_M: float = 0.08

var _marks: Array[MeshInstance3D] = []
var _chips: Array[CPUParticles3D] = []
var _puffs: Array[CPUParticles3D] = []
var _next_mark: int = 0
var _next_chip: int = 0
var _next_puff: int = 0
var _mark_mesh: QuadMesh
## One quad per surface (sheet and size), so a puff swaps meshes and not materials.
var _puff_meshes: Dictionary[SurfaceDefinition, QuadMesh] = {}
var _last_sound_frame: int = -1
var _shards: ImpactShards = ImpactShards.new()


func _ready() -> void:
	add_to_group(GROUP)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = BULLET_HOLE
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_mesh = QuadMesh.new()
	_mark_mesh.size = Vector2.ONE * MARK_SIZE_M
	_mark_mesh.material = material
	_build_chips()
	_build_puffs()
	add_child(_shards)
	_warm_up()


## Gives every material used here to the graphics card while the level loads. Otherwise the first hit freezes the
## game for a few tenths of a second.
func _warm_up() -> void:
	var meshes: Array[Mesh] = [_mark_mesh]
	for surface: SurfaceDefinition in SURFACES.surfaces + [SURFACES.default_surface]:
		if surface.flipbook != null:
			meshes.append(_puff_mesh(surface))
	for mesh: Mesh in meshes:
		var warm: MeshInstance3D = MeshInstance3D.new()
		warm.mesh = mesh
		add_child(warm)
		warm.hide()


## `direction` is the way the bullet flew; zero throws everything straight out of the surface.
func show_hit(collider: Node, point: Vector3, normal: Vector3, shooter: Node, direction: Vector3 = Vector3.ZERO) -> void:
	var surface: SurfaceDefinition = surface_of(collider)
	if surface.leaves_mark:
		_place_mark(collider, point, normal)
	var away: Vector3 = ImpactRules.debris_direction(direction, normal)
	_throw_chips(surface, point, normal, away)
	_shards.throw(surface.shard_count, surface.fx_color, surface.fx_speed_m, point, away)
	_play_puff(surface, point, normal)
	if surface.quiet:
		return
	# Shotgun pellets land together: one sound for all of them.
	if Engine.get_physics_frames() == _last_sound_frame:
		return
	_last_sound_frame = Engine.get_physics_frames()
	var sound: StringName = _body_sound(collider, point) if surface.id == &"flesh" else &"impact_world"
	if sound == &"":
		return
	if surface.impact_sound != &"" and Audio.bank.has_sound(surface.impact_sound):
		sound = surface.impact_sound
	Audio.play_3d(sound, point, &"SFX", -2.0, shooter)


## Guards wear a helmet and a vest. The player's own hits are played by the HUD, not from a place in the world.
static func _body_sound(collider: Node, point: Vector3) -> StringName:
	if collider.is_in_group(&"player"):
		return &""
	var part: HitPart = collider as HitPart
	if part != null or collider.is_in_group(&"guards"):
		match part.zone if part != null else GuardTakeHit.zone_at(collider as Node3D, point):
			&"head":
				return &"impact_helmet"
			&"torso":
				return &"impact_vest"
	return &"impact_body"


## A bullet flew past the player's head: a crack when it is faster than sound, else a whizz.
func show_pass(point: Vector3, supersonic: bool) -> void:
	Audio.play_3d(&"bullet_crack" if supersonic else &"bullet_whizz", point, &"SFX", -4.0)


## Anything with health is flesh; otherwise the `surface` metadata on the collider or a near parent.
static func surface_of(collider: Node) -> SurfaceDefinition:
	# The forest's scattered rocks are bodies without a node (ProtonScatter makes them in the physics server).
	if collider == null:
		return SURFACES.lookup(&"concrete")
	if HealthComponent.of(collider) != null:
		return SURFACES.lookup(&"flesh")
	var node: Node = collider
	for i: int in 3:
		if node == null:
			break
		if node.has_meta(&"surface"):
			return SURFACES.lookup(node.get_meta(&"surface"))
		node = node.get_parent()
	return SURFACES.default_surface


func mark_count() -> int:
	return _marks.size()


func _place_mark(collider: Node, point: Vector3, normal: Vector3) -> void:
	# Marks ride on doors. Never under CSG geometry: a child change makes it rebuild its mesh, a 20 ms hitch.
	var parent: Node = collider if collider is AnimatableBody3D else self
	var mark: MeshInstance3D
	if _marks.size() < MAX_MARKS:
		mark = MeshInstance3D.new()
		mark.mesh = _mark_mesh
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mark)
		_marks.append(mark)
	else:
		mark = _marks[_next_mark]
		_next_mark = (_next_mark + 1) % MAX_MARKS
		if mark.get_parent() != parent:
			mark.reparent(parent, false)
	var up_hint: Vector3 = Vector3.FORWARD if absf(normal.y) > 0.99 else Vector3.UP
	var facing: Basis = Basis.looking_at(-normal, up_hint)
	mark.global_transform = Transform3D(facing.rotated(normal, randf() * TAU), point + normal * 0.005)


## Sparks, dust or splash.
func _throw_chips(surface: SurfaceDefinition, point: Vector3, normal: Vector3, away: Vector3) -> void:
	var chips: CPUParticles3D = _chips[_next_chip]
	_next_chip = (_next_chip + 1) % MAX_CHIPS
	chips.global_position = point + normal * 0.02
	chips.direction = away
	chips.amount = surface.fx_count
	chips.lifetime = surface.fx_lifetime_s
	chips.initial_velocity_min = surface.fx_speed_m * 0.5
	chips.initial_velocity_max = surface.fx_speed_m
	chips.scale_amount_min = surface.fx_size_m
	chips.scale_amount_max = surface.fx_size_m * 1.6
	chips.color = surface.fx_color
	chips.restart()


## Plays the surface's flipbook once. The particle lives one frame time per sheet frame.
func _play_puff(surface: SurfaceDefinition, point: Vector3, normal: Vector3) -> void:
	if surface.flipbook == null:
		return
	var puff: CPUParticles3D = _puffs[_next_puff]
	_next_puff = (_next_puff + 1) % MAX_PUFFS
	puff.mesh = _puff_mesh(surface)
	puff.global_position = point + normal * 0.05
	puff.lifetime = float(surface.flipbook_grid * surface.flipbook_grid) / surface.flipbook_fps
	puff.color = surface.flipbook_tint
	puff.restart()


func _build_chips() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	# Without this the billboard ignores the particle scale and every chunk is a metre wide.
	material.billboard_keep_scale = true
	material.albedo_texture = DEBRIS
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = material
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	for i: int in MAX_CHIPS:
		var chips: CPUParticles3D = _one_shot(fade)
		chips.mesh = quad
		chips.spread = 55.0
		chips.gravity = Vector3(0.0, -6.0, 0.0)
		_chips.append(chips)


func _build_puffs() -> void:
	# Holds full opacity for the first half, then fades, so a single image (blood) does not pop out.
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	for i: int in MAX_PUFFS:
		var puff: CPUParticles3D = _one_shot(fade)
		puff.amount = 1
		puff.gravity = Vector3.ZERO
		puff.anim_speed_min = 1.0
		puff.anim_speed_max = 1.0
		_puffs.append(puff)


func _one_shot(fade: Gradient) -> CPUParticles3D:
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.explosiveness = 1.0
	particles.color_ramp = fade
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
	return particles


func _puff_mesh(surface: SurfaceDefinition) -> QuadMesh:
	if not _puff_meshes.has(surface):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.vertex_color_use_as_albedo = true
		material.albedo_texture = surface.flipbook
		material.particles_anim_h_frames = surface.flipbook_grid
		material.particles_anim_v_frames = surface.flipbook_grid
		material.particles_anim_loop = false
		var quad: QuadMesh = QuadMesh.new()
		# Size lives in the quad: the particle billboard mode ignores the particle scale.
		quad.size = Vector2.ONE * surface.flipbook_size_m
		quad.material = material
		_puff_meshes[surface] = quad
	return _puff_meshes[surface]
