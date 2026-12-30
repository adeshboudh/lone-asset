extends GdUnitTestSuite
## Filling and emptying a carried magazine, and what the inventory screen allows.

const CALIBER: String = "7.62x39"

var _akm: WeaponData = load("res://weapons/akm/AKM.tres")
var _m4a1: WeaponData = load("res://weapons/m4a1/M4A1.tres")
var _step: float = CarriedAmmo.SETTINGS.bullet_move_s + 0.0001
var _supply: CarriedAmmo
var _magazine: Magazine


func before_test() -> void:
	_supply = CarriedAmmo.new()
	_magazine = Magazine.of(_akm, 10)
	_supply.add_magazine(_magazine)
	_supply.add_bullets(CALIBER, 5)


func _total() -> int:
	return _magazine.rounds + _supply.bullets_of(CALIBER)


func test_fills_a_bullet_at_a_time_until_there_are_none() -> void:
	var work: MagazineWork = MagazineWork.start(_supply, _magazine, true)
	assert_int(work.advance(_step * 0.5)).is_equal(0)
	assert_int(work.advance(_step * 0.5)).is_equal(1)
	assert_int(_magazine.rounds).is_equal(11)
	for i: int in 3:
		work.advance(_step)
		assert_int(_total()).is_equal(15)
	assert_bool(work.is_done()).is_false()
	assert_int(work.advance(10.0)).is_equal(1)
	assert_bool(work.is_done()).is_true()
	assert_array([_magazine.rounds, _supply.bullets_of(CALIBER)]).is_equal([15, 0])


func test_stops_at_a_full_magazine() -> void:
	_supply.add_bullets(CALIBER, 100)
	assert_int(MagazineWork.start(_supply, _magazine, true).advance(60.0)).is_equal(20)
	assert_array([_magazine.rounds, _supply.bullets_of(CALIBER)]).is_equal([30, 85])


func test_empties_until_no_more_bullets_can_be_carried() -> void:
	assert_int(MagazineWork.start(_supply, _magazine, false).advance(60.0)).is_equal(10)
	assert_array([_magazine.rounds, _supply.bullets_of(CALIBER)]).is_equal([0, 15])
	_magazine.rounds = 30
	_supply.set_bullets(CALIBER, CarriedAmmo.SETTINGS.bullets_per_caliber - 4)
	assert_int(MagazineWork.start(_supply, _magazine, false).advance(60.0)).is_equal(4)
	assert_int(_magazine.rounds).is_equal(26)


func test_other_calibres_do_not_go_in() -> void:
	_supply.set_bullets(CALIBER, 0)
	_supply.add_bullets("9x19", 50)
	assert_bool(MagazineWork.start(_supply, _magazine, true).is_done()).is_true()
	assert_str(InventoryRules.fill_hint(_supply, _magazine)).contains(CALIBER)


func test_the_hint_is_empty_exactly_when_it_is_allowed() -> void:
	for rounds: int in [0, 10, 30]:
		for bullets: int in [0, 5, CarriedAmmo.SETTINGS.bullets_per_caliber]:
			_magazine.rounds = rounds
			_supply.set_bullets(CALIBER, bullets)
			assert_bool(InventoryRules.fill_hint(_supply, _magazine) == "").is_equal(_supply.can_fill(_magazine))
			assert_bool(InventoryRules.empty_hint(_supply, _magazine) == "").is_equal(_supply.can_empty(_magazine))


func test_only_a_magazine_that_fits_and_has_rounds_goes_into_the_gun() -> void:
	assert_str(InventoryRules.load_hint(_magazine, _akm, true)).is_empty()
	assert_str(InventoryRules.load_hint(_magazine, _akm, false)).is_not_empty()
	assert_str(InventoryRules.load_hint(_magazine, _m4a1, true)).is_not_empty()
	_magazine.rounds = 0
	assert_str(InventoryRules.load_hint(_magazine, _akm, true)).is_not_empty()


func test_the_screen_names_the_guns_and_the_calibres() -> void:
	assert_str(InventoryRules.guns_for("ak_762")).is_equal("AKM, RK-95")
	assert_str(InventoryRules.guns_for("")).is_empty()
	assert_array(InventoryRules.calibers()).has_size(7)


func test_a_chosen_magazine_and_dropping_one() -> void:
	_supply.add_magazine(Magazine.of(_akm, 30))
	assert_int(_supply.swap(_akm, 2, true, _magazine)).is_equal(10)
	assert_array(_supply.rounds_for(_akm)).is_equal([30, 2])
	_supply.drop(_supply.magazines[0])
	assert_array(_supply.rounds_for(_akm)).is_equal([2])
