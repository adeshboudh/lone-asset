class_name CaliberDefinition
extends Resource
## How the round of one calibre flies. Guns name it in WeaponData.caliber.

@export var id: String
## Metres per second at the muzzle.
@export var muzzle_velocity: float = 800.0
## Share of its speed a bullet loses per metre flown. Heavy, slim bullets lose less.
@export var drag_per_m: float = 0.0012
## The sights are set for this distance: the bullet is a little high before it and drops below the sights after it.
@export var zero_m: float = 100.0
