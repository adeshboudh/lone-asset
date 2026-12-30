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
	ForestRules.place(Vector2(7.1, 0.0), ForestRules.Kind.GIANT, placed)
	assert_bool(ForestRules.has_room(Vector2(0.0, 0.0), ForestRules.Kind.GIANT, placed)).is_false()
	assert_bool(ForestRules.has_room(Vector2(-0.2, 0.0), ForestRules.Kind.GIANT, placed)).is_true()
	assert_bool(ForestRules.has_room(Vector2(2.4, 0.0), ForestRules.Kind.YOUNG, placed)).is_true()
	assert_bool(ForestRules.has_room(Vector2(2.6, 0.0), ForestRules.Kind.YOUNG, placed)).is_false()
