extends GdUnitTestSuite
## ManualActionRules: pure tube/chamber math for pump/bolt guns (Task 1).


func test_manual_chamber_from_tube() -> void:
	var r: Dictionary = ManualActionRules.next_chamber(&"", [&"rtv_12ga"], &"manual")
	assert_str(String(r["chambered"])).is_equal("rtv_12ga")


func test_insert_refuses_at_max_tube() -> void:
	var r: Dictionary = ManualActionRules.insert_one([&"a", &"b"], 5, 2)
	assert_bool(r["accepted"]).is_false()


func test_pump_leaves_loaded_chamber_alone() -> void:
	var r: Dictionary = ManualActionRules.next_chamber(&"rtv_12ga", [&"rtv_12ga"], &"manual")
	assert_str(String(r["chambered"])).is_equal("rtv_12ga")
	assert_array(r["tube"]).is_equal([&"rtv_12ga"])


func test_pump_with_empty_tube_keeps_chamber_empty() -> void:
	var r: Dictionary = ManualActionRules.next_chamber(&"", [], &"manual")
	assert_str(String(r["chambered"])).is_empty()
	assert_array(r["tube"]).is_empty()


func test_bolt_chambers_like_manual() -> void:
	var r: Dictionary = ManualActionRules.next_chamber(&"", [&"rtv_762x54r"], &"bolt")
	assert_str(String(r["chambered"])).is_equal("rtv_762x54r")
	assert_array(r["tube"]).is_empty()


func test_insert_accepts_below_max() -> void:
	var r: Dictionary = ManualActionRules.insert_one([&"a"], 5, 2)
	assert_bool(r["accepted"]).is_true()
	assert_int((r["tube"] as Array).size()).is_equal(2)
	assert_int(r["reserve"]).is_equal(4)


func test_insert_refuses_with_no_reserve() -> void:
	var r: Dictionary = ManualActionRules.insert_one([&"a"], 0, 2)
	assert_bool(r["accepted"]).is_false()
