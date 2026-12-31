class_name TreeRules
extends RefCounted
## Pure rules for plants that react: what a trunk withstands, where it falls, and which plants someone touches.

## Cells of the plant grid, in metres. Wider than any plant and walker together, so that nine cells are enough.
const CELL_M: float = 2.0
## Plants more than this far above or below somebody's feet are not touched.
const SAME_GROUND_M: float = 1.2


## Bullet damage after which a trunk of this radius (metres) breaks.
static func strength(radius_m: float, per_cm2: float) -> float:
	return PI * pow(radius_m * 100.0, 2.0) * per_cm2


## Level direction in which a tree falls when it is hit from `direction`; straight shots from above or below push it
## downhill or, on level ground, along `fallback`.
static func fall_direction(direction: Vector3, fallback: Vector3 = Vector3.FORWARD) -> Vector3:
	var level: Vector3 = Vector3(direction.x, 0.0, direction.z)
	return level.normalized() if level.length() > 0.05 else fallback


## Lean of something whose own axis was upright, in degrees.
static func lean_deg(basis: Basis) -> float:
	return rad_to_deg(basis.y.normalized().angle_to(Vector3.UP))


static func cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL_M), floori(at.z / CELL_M))


## Plants by cell: Vector2i -> PackedInt32Array of indices. Each plant is its foot and, in w, its radius.
static func grid(plants: PackedVector4Array) -> Dictionary:
	var cells: Dictionary = {}
	for i: int in plants.size():
		var at: Vector2i = cell(Vector3(plants[i].x, 0.0, plants[i].z))
		var here: PackedInt32Array = cells.get(at, PackedInt32Array())
		here.append(i)
		cells[at] = here
	return cells


## The plants that somebody `radius_m` wide touches, standing at `feet`.
static func touched(feet: Vector3, radius_m: float, plants: PackedVector4Array, cells: Dictionary) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	var home: Vector2i = cell(feet)
	for x: int in range(home.x - 1, home.x + 2):
		for y: int in range(home.y - 1, home.y + 2):
			for i: int in cells.get(Vector2i(x, y), PackedInt32Array()):
				var plant: Vector4 = plants[i]
				if absf(plant.y - feet.y) < SAME_GROUND_M \
						and Vector2(plant.x - feet.x, plant.z - feet.z).length() < plant.w + radius_m:
					found.append(i)
	return found
