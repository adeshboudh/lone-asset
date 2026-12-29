class_name MuzzleEffect
extends Node3D
## Flash sprite, smoke and a short light at a gun's muzzle. WeaponRig adds one under References/Muzzle, so it
## follows the barrel (and the suppressor offset), and calls play() once per shot.

const SETTINGS: MuzzleEffectSettings = preload("res://data/weapons/muzzle_effect.tres")
const FLASH_SCENE: PackedScene = preload("res://content/effects/muzzle_flash/muzzle_flash.tscn")
const SMOKE_SCENE: PackedScene = preload("res://content/effects/muzzle_smoke/muzzle_smoke.tscn")
## Same render layer as the gun meshes (GunMaterials), which scope cameras leave out.
const GUN_RENDER_LAYER: int = 2

## Set before adding it to the tree. A guard's flash uses the normal layer, so scopes show it.
var render_layer: int = GUN_RENDER_LAYER

var flash: GPUParticles3D
var smoke: GPUParticles3D
var light: OmniLight3D

var _flash_quad_size: Vector2
var _smoke_quad_size: Vector2
var _light_remaining_s: float = 0.0


func _ready() -> void:
	# The barrel points along the marker's +Z; the smoke scene blows along -Z.
	rotation = Vector3(0.0, PI, 0.0)
	flash = _add_particles(FLASH_SCENE)
	_flash_quad_size = (flash.draw_pass_1 as QuadMesh).size
	smoke = _add_particles(SMOKE_SCENE)
	_smoke_quad_size = (smoke.draw_pass_1 as QuadMesh).size
	light = OmniLight3D.new()
	light.light_color = SETTINGS.light_color
	light.omni_range = SETTINGS.light_range_m
	light.visible = false
	add_child(light)


func _process(delta: float) -> void:
	if not light.visible:
		return
	# Test before subtracting, so even a frame longer than the light time draws the light once.
	light.visible = _light_remaining_s > 0.0
	_light_remaining_s -= delta


func play(pistol: bool, suppressed: bool) -> void:
	(flash.draw_pass_1 as QuadMesh).size = _flash_quad_size * MuzzleEffectRules.flash_scale(SETTINGS, pistol, suppressed)
	(smoke.draw_pass_1 as QuadMesh).size = _smoke_quad_size * MuzzleEffectRules.smoke_scale(SETTINGS, pistol)
	light.light_energy = MuzzleEffectRules.light_energy(SETTINGS, pistol, suppressed)
	light.visible = true
	_light_remaining_s = SETTINGS.light_time_s
	flash.restart()
	smoke.restart()


## The quad is copied per gun: billboards ignore node scale, so play() resizes the mesh itself.
func _add_particles(scene: PackedScene) -> GPUParticles3D:
	var particles: GPUParticles3D = scene.instantiate() as GPUParticles3D
	particles.draw_pass_1 = particles.draw_pass_1.duplicate() as Mesh
	particles.layers = render_layer
	add_child(particles)
	return particles
