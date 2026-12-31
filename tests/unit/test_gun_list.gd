extends GdUnitTestSuite
## The guns in the game, and which magazines and bullets they take.

## Gun: [magazine family ("" = loads single rounds), calibre, rounds].
const GUNS: Dictionary = {
	"akm": ["ak_762", "7.62x39", 30], "rk95": ["ak_762", "7.62x39", 30],
	"ak12": ["ak_545", "5.45x39", 30], "aks74u": ["ak_545", "5.45x39", 30],
	"m4a1": ["stanag", ".223", 30], "mk18": ["stanag", ".223", 30],
	"mp5": ["mp5", "9x19", 30], "mp5sd": ["mp5", "9x19", 30],
	"glock17": ["glock_9", "9x19", 17],
	"svd": ["svd", "7.62x54R", 10], "mosin": ["", "7.62x54R", 5],
	"vss": ["vss", "9x39", 20], "remington870": ["", "12/70", 8],
}


func test_the_game_has_these_guns() -> void:
	assert_array(Loadout.GUNS.keys()).contains_exactly_in_any_order(GUNS.keys())


func test_magazine_family_calibre_and_rounds() -> void:
	for id: String in GUNS:
		var data: WeaponData = load(Loadout.GUNS[id]["data"])
		var manual: bool = data.weaponAction == "Manual"
		assert_array([data.magazineFamily, data.caliber, data.maxAmount if manual else data.magazineSize]) \
			.override_failure_message("%s: %s %s" % [id, data.magazineFamily, data.caliber]).is_equal(GUNS[id])
		assert_bool(data.magazineFamily == "").override_failure_message(id).is_equal(manual)


func test_guns_of_one_family_take_the_same_magazine() -> void:
	var seen: Dictionary = {}
	for id: String in Loadout.GUNS:
		var data: WeaponData = load(Loadout.GUNS[id]["data"])
		if data.magazineFamily == "":
			continue
		var magazine: Array = [data.caliber, data.magazineSize]
		assert_array(magazine).override_failure_message(id).is_equal(seen.get_or_add(data.magazineFamily, magazine))


## The build holds the guns of the list and no others.
func test_exports_leave_out_the_other_guns() -> void:
	var presets: ConfigFile = ConfigFile.new()
	assert_int(presets.load("res://export_presets.cfg")).is_equal(OK)
	for section: String in ["preset.0", "preset.1"]:
		var filter: String = presets.get_value(section, "exclude_filter")
		for folder: String in DirAccess.get_directories_at("res://weapons"):
			assert_bool(filter.contains("weapons/%s/*" % folder)).override_failure_message("%s %s" % [section, folder]) \
				.is_equal(not Loadout.GUNS.has(folder))
