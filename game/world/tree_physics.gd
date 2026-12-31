class_name TreePhysics
extends Resource
## How thin trees break and fall, and how plants give way (data/world/tree_physics.tres). Decisions: TreeRules.

@export_group("Breaking")
## Bullet damage a trunk takes for each square centimetre of its cross-section.
@export var strength_per_cm2: float = 1.3
## More trees than this never fall at once; further ones wait for their turn.
@export var max_falling: int = 4

@export_group("Falling")
## Speed at which the tree starts to tip over, in radians per second.
@export var tip_speed: float = 0.55
## The last fibres hold the trunk on its stump until it leans this far.
@export var tear_angle_deg: float = 62.0
## A tree that still moves after this many seconds is put to rest.
@export var longest_fall_s: float = 7.0
## How far guards hear it land.
@export var fall_noise_m: float = 45.0

@export_group("Plants")
## A plant leans away when its foot is nearer to a walker than this, in metres.
@export var push_radius_m: float = 1.0
## Shortest time between two rustles of the same walker.
@export var rustle_pause_s: float = 0.38
## Slower than this nothing rustles, in metres per second.
@export var rustle_min_speed: float = 0.4
## Guards farther from the player than this neither bend plants nor rustle.
@export var walkers_within_m: float = 45.0
