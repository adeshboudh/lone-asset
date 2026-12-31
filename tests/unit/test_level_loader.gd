extends GdUnitTestSuite
## Which files are read ahead of the level.

const LEVEL: String = Game.FIRST_LEVEL_SCENE


func test_the_level_comes_first_then_the_guns_in_hand() -> void:
	var files: PackedStringArray = LevelLoader.files(LEVEL, ["ak12", "mosin"])
	assert_str(files[0]).is_equal(LEVEL)
	assert_str(files[1]).is_equal(Loadout.GUNS["ak12"]["scene"])
	assert_str(files[2]).is_equal(Loadout.GUNS["mosin"]["scene"])


func test_every_file_exists_and_is_named_once() -> void:
	var files: PackedStringArray = LevelLoader.files(LEVEL, ["ak12", "ak12"])
	var seen: Dictionary = {}
	for path: String in files:
		assert_bool(ResourceLoader.exists(path)).override_failure_message("missing: " + path).is_true()
		seen[path] = true
	assert_int(seen.size()).is_equal(files.size())


func test_a_gun_that_left_the_game_is_skipped() -> void:
	assert_array(LevelLoader.files(LEVEL, ["ak12", "", "gone"])).is_equal(LevelLoader.files(LEVEL, ["ak12"]))


func test_the_gun_of_a_checkpoint() -> void:
	assert_str(SandboxCheckpoint.gun_of({"rig": {"gun": "svd"}})).is_equal("svd")
	assert_str(SandboxCheckpoint.gun_of({})).is_equal("")
