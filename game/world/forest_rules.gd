class_name ForestRules
extends RefCounted
## Pure rules for growing a forest: how many trees of which kind, and how much room each needs.

enum Kind { GIANT, GROWN, DEAD, YOUNG }

const TREES_PER_HECTARE_AT_5: float = 330.0
const GIANT_SHARE_AT_5: float = 0.16
const YOUNG_SHARE: float = 0.3
## Metres around the trunk in which the crown wants no other trunk.
const ROOM_M: Dictionary = {Kind.GIANT: 3.6, Kind.GROWN: 2.4, Kind.DEAD: 1.8, Kind.YOUNG: 1.0}
## Metres between the trunk and the middle of a path.
const PATH_M: Dictionary = {Kind.GIANT: 5.5, Kind.GROWN: 4.2, Kind.DEAD: 4.0, Kind.YOUNG: 2.8}


static func tree_count(density: float, area_m2: float) -> int:
	return roundi(clampf(density, 0.0, 5.0) / 5.0 * TREES_PER_HECTARE_AT_5 * area_m2 / 10000.0)


## How many of `count` trees are of each kind. The sum is always `count`.
static func kinds(count: int, tree_size: float, dead_share: float) -> Dictionary:
	var giants: int = roundi(count * GIANT_SHARE_AT_5 * clampf(tree_size, 0.0, 5.0) / 5.0)
	var dead: int = mini(roundi(count * clampf(dead_share, 0.0, 1.0)), count - giants)
	var young: int = roundi((count - giants - dead) * YOUNG_SHARE)
	return {Kind.GIANT: giants, Kind.GROWN: count - giants - dead - young, Kind.DEAD: dead, Kind.YOUNG: young}


## True when a tree of `kind` at `at` stands clear of all `placed` ones: Vector2i cell -> Array of [Vector2, Kind].
static func has_room(at: Vector2, kind: Kind, placed: Dictionary) -> bool:
	var home: Vector2i = cell(at)
	for x: int in range(home.x - 1, home.x + 2):
		for y: int in range(home.y - 1, home.y + 2):
			for other: Array in placed.get(Vector2i(x, y), []):
				if at.distance_to(other[0]) < ROOM_M[kind] + ROOM_M[other[1]]:
					return false
	return true


## Cells as wide as the largest distance two trees can ask for.
static func cell(at: Vector2) -> Vector2i:
	return Vector2i((at / (2.0 * ROOM_M[Kind.GIANT])).floor())


static func place(at: Vector2, kind: Kind, placed: Dictionary) -> void:
	placed.get_or_add(cell(at), []).append([at, kind])
