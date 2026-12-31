extends GdUnitTestSuite
## How many trees of which kind a forest gets, and that they keep their distance.


func test_the_number_of_trees_follows_density_and_area() -> void:
	assert_int(ForestRules.tree_count(0.0, 10000.0)).is_equal(0)
	assert_int(ForestRules.tree_count(5.0, 10000.0)).is_equal(330)
	assert_int(ForestRules.tree_count(2.5, 20000.0)).is_equal(330)
	assert_int(ForestRules.tree_count(9.0, 10000.0)).is_equal(330)


func test_kinds_always_add_up(count: int, size: float, dead: float, _test_parameters := [
		[1000, 5.0, 0.1], [7, 3.0, 0.5], [0, 5.0, 0.1], [100, 5.0, 1.0], [1, 0.0, 0.0]]) -> void:
	var kinds: Dictionary = ForestRules.kinds(count, size, dead)
	var sum: int = 0
	for number: int in kinds.values():
		assert_int(number).is_greater_equal(0)
		sum += number
	assert_int(sum).is_equal(count)


func test_only_strong_tree_size_brings_giants() -> void:
	assert_int(ForestRules.kinds(1000, 0.0, 0.1)[ForestRules.Kind.GIANT]).is_equal(0)
	assert_int(ForestRules.kinds(1000, 5.0, 0.1)[ForestRules.Kind.GIANT]).is_equal(160)


func test_trees_keep_their_distance_also_across_cells() -> void:
	var placed: Dictionary = {}
	var most: float = ForestRules.LARGEST_ROOM_M
	ForestRules.place(Vector2(8.3, 0.0), most, placed)
	assert_bool(ForestRules.has_room(Vector2(0.0, 0.0), most, placed)).is_false()
	assert_bool(ForestRules.has_room(Vector2(-0.2, 0.0), most, placed)).is_true()
	assert_bool(ForestRules.has_room(Vector2(3.0, 0.0), 1.0, placed)).is_true()
	assert_bool(ForestRules.has_room(Vector2(3.2, 0.0), 1.0, placed)).is_false()


func test_no_tree_wants_more_room_than_is_looked_at() -> void:
	for room: float in ForestRules.ROOM_M.values():
		assert_float(room).is_less_equal(ForestRules.LARGEST_ROOM_M)


func test_missing_heights_are_those_of_the_neighbour() -> void:
	var ground: PackedFloat32Array = PackedFloat32Array([NAN, NAN, NAN, 1.0, 2.0, NAN, 3.0, 4.0, NAN])
	assert_array(ForestRules.without_gaps(ground, 3)).is_equal(PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 2.0, 2.0, 3.0, 4.0, 4.0]))
