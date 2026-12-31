extends GdUnitTestSuite
## What a thin trunk withstands, where it falls, and which plants somebody touches.


func test_a_thicker_trunk_withstands_more() -> void:
	assert_float(TreeRules.strength(0.05, 1.0)).is_equal_approx(78.54, 0.01)
	assert_float(TreeRules.strength(0.1, 1.0)).is_equal_approx(4.0 * TreeRules.strength(0.05, 1.0), 0.01)


func test_a_tree_falls_away_from_the_shooter_and_never_up_or_down() -> void:
	assert_vector(TreeRules.fall_direction(Vector3(3.0, -4.0, 0.0))).is_equal_approx(Vector3.RIGHT, Vector3.ONE * 0.001)
	assert_vector(TreeRules.fall_direction(Vector3.DOWN, Vector3.BACK)).is_equal(Vector3.BACK)


func test_lean() -> void:
	assert_float(TreeRules.lean_deg(Basis.IDENTITY)).is_equal_approx(0.0, 0.01)
	assert_float(TreeRules.lean_deg(Basis(Vector3.RIGHT, deg_to_rad(70.0)))).is_equal_approx(70.0, 0.01)


func test_only_plants_within_reach_on_the_same_ground_are_touched() -> void:
	var plants: PackedVector4Array = PackedVector4Array([
		Vector4(0.0, 0.0, 0.0, 0.4), Vector4(1.0, 0.0, 0.0, 0.4), Vector4(0.2, 3.0, 0.0, 0.4), Vector4(-1.95, 0.0, 0.0, 0.4)])
	var cells: Dictionary = TreeRules.grid(plants)
	assert_array(TreeRules.touched(Vector3(0.1, 0.1, 0.0), 0.3, plants, cells)).is_equal(PackedInt32Array([0]))
	assert_array(TreeRules.touched(Vector3(0.5, 0.0, 0.0), 0.3, plants, cells)).contains_exactly_in_any_order([0, 1])
	# In the next cell, across the zero line.
	assert_array(TreeRules.touched(Vector3(-1.4, 0.0, 0.0), 0.3, plants, cells)).is_equal(PackedInt32Array([3]))
	assert_array(TreeRules.touched(Vector3(50.0, 0.0, 0.0), 0.3, plants, cells)).is_empty()
