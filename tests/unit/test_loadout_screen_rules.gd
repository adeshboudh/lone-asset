extends GdUnitTestSuite
## Pure rules of the weapon rack's gun list.

const GUN: Dictionary = {"optics": ["Kobra", "ACOG"], "muzzles": ["PBS"], "lasers": []}


func test_click_fits_swaps_and_takes_off() -> void:
	var selection: Dictionary = LoadoutScreenRules.empty_selection()
	selection = LoadoutScreenRules.toggled(GUN, selection, "optic", "Kobra")
	assert_str(selection["optic"]).is_equal("Kobra")
	selection = LoadoutScreenRules.toggled(GUN, selection, "optic", "ACOG")
	assert_str(selection["optic"]).is_equal("ACOG")
	selection = LoadoutScreenRules.toggled(GUN, selection, "optic", "ACOG")
	assert_str(selection["optic"]).is_empty()


func test_attachment_that_does_not_fit_changes_nothing() -> void:
	var before: Dictionary = {"optic": "Kobra", "muzzle": "", "laser": ""}
	assert_dict(LoadoutScreenRules.toggled(GUN, before, "laser", "OZ5")).is_equal(before)
	assert_dict(LoadoutScreenRules.toggled(GUN, before, "muzzle", "ACOG")).is_equal(before)


func test_changing_gun_keeps_only_what_fits() -> void:
	var before: Dictionary = {"optic": "Kobra", "muzzle": "Hybrid", "laser": "OZ5"}
	assert_dict(LoadoutScreenRules.carried_over(GUN, before)).is_equal({"optic": "Kobra", "muzzle": "", "laser": ""})


func test_guns_group_in_screen_order_and_unknown_type_is_last() -> void:
	var groups: Dictionary = LoadoutScreenRules.grouped({"a": "Pistol", "b": "Launcher", "c": "Rifle", "d": "Pistol"})
	assert_array(groups.keys()).is_equal(["Rifle", "Pistol", "Launcher"])
	assert_array(groups["Pistol"]).is_equal(["a", "d"])
