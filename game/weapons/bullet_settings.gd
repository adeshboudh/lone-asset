class_name BulletSettings
extends Resource
## Numbers for bullets in flight (data/weapons/bullets.tres).

@export var gravity: float = 9.81
@export var max_distance_m: float = 1000.0
@export var max_age_s: float = 3.0
## A bullet that bounced this often stops at the next hard surface.
@export var max_ricochets: int = 2
## Random turn after a bounce, degrees.
@export var ricochet_scatter_deg: float = 3.0
## Penetration power per step of a gun's `penetration` (1 pistol to 4 rifle). A surface's penetration_cost_per_m
## divided into it is how thick a layer the bullet passes.
@export var power_per_level: float = 15.0
## A bullet is over when less than this share of its damage is left.
@export_range(0.0, 1.0) var min_damage_share: float = 0.1
## A bullet passing closer than this to the camera is heard.
@export var pass_by_m: float = 3.0

@export_group("Calibres")
@export var default_caliber: CaliberDefinition
@export var calibers: Array[CaliberDefinition] = []


## The gun data writes some calibres with a multiplication sign (9×19) and some with an x.
func caliber(id: String) -> CaliberDefinition:
	var wanted: String = id.replace("×", "x")
	for entry: CaliberDefinition in calibers:
		if entry.id == wanted:
			return entry
	return default_caliber
