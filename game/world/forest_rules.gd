class_name ForestRules
extends RefCounted
## Pure rules for growing a forest: how many trees of which kind, and how much room each needs.

enum Kind { GIANT, GROWN, DEAD, YOUNG }

const TREES_PER_HECTARE_AT_5: float = 330.0
const GIANT_SHARE_AT_5: float = 0.16
## The most room anything in the forest wants (a boulder).
const LARGEST_ROOM_M: float = 4.2
const YOUNG_SHARE: float = 0.3
## Metres around the trunk in which the crown wants no other trunk.
const ROOM_M: Dictionary = {Kind.GIANT: 3.6, Kind.GROWN: 2.4, Kind.DEAD: 1.8, Kind.YOUNG: 1.0}
## Metres between the trunk and the middle of a path.
const PATH_M: Dictionary = {Kind.GIANT: 5.5, Kind.GROWN: 4.2, Kind.DEAD: 4.0, Kind.YOUNG: 2.8}


static func tree_count(density: float, area_m2: float) -> int:
	return count(TREES_PER_HECTARE_AT_5, density, area_m2)


## Pieces on `area_m2` when there are `at_5` on a hectare at strength 5.
static func count(at_5: float, strength: float, area_m2: float) -> int:
	return roundi(clampf(strength, 0.0, 5.0) / 5.0 * at_5 * area_m2 / 10000.0)


## How many of `trees` trees are of each kind. The sum is always `trees`.
static func kinds(trees: int, tree_size: float, dead_share: float) -> Dictionary:
	var giants: int = roundi(trees * GIANT_SHARE_AT_5 * clampf(tree_size, 0.0, 5.0) / 5.0)
	var dead: int = mini(roundi(trees * clampf(dead_share, 0.0, 1.0)), trees - giants)
	var young: int = roundi((trees - giants - dead) * YOUNG_SHARE)
	return {Kind.GIANT: giants, Kind.GROWN: trees - giants - dead - young, Kind.DEAD: dead, Kind.YOUNG: young}


## True when something that wants `room` metres stands clear of all `placed` ones: Vector2i cell -> Array of
## [Vector2, room].
static func has_room(at: Vector2, room: float, placed: Dictionary) -> bool:
	var home: Vector2i = cell(at)
	for x: int in range(home.x - 1, home.x + 2):
		for y: int in range(home.y - 1, home.y + 2):
			for other: Array in placed.get(Vector2i(x, y), []):
				if at.distance_to(other[0]) < room + (other[1] as float):
					return false
	return true


## Cells as wide as the largest distance two things can ask for.
static func cell(at: Vector2) -> Vector2i:
	return Vector2i((at / (2.0 * LARGEST_ROOM_M)).floor())


static func place(at: Vector2, room: float, placed: Dictionary) -> void:
	placed.get_or_add(cell(at), []).append([at, room])


## `heights` of a ground shape, `width` in a row, in which every missing height (not a number) has that of its neighbour.
static func without_gaps(heights: PackedFloat32Array, width: int) -> PackedFloat32Array:
	var mended: PackedFloat32Array = heights.duplicate()
	for i: int in mended.size():
		if not is_nan(mended[i]):
			continue
		for other: int in [i - 1 if i % width > 0 else -1, i - width, i + 1 if i % width < width - 1 else -1, i + width]:
			if other >= 0 and other < mended.size() and not is_nan(mended[other]):
				mended[i] = mended[other]
				break
	return mended
