extends GdUnitTestSuite

var _akm: WeaponData = load("res://weapons/akm/AKM.tres")
var _rk95: WeaponData = load("res://weapons/rk95/RK-95.tres")
var _m4a1: WeaponData = load("res://weapons/m4a1/M4A1.tres")
var _mosin: WeaponData = load("res://weapons/mosin/Mosin.tres")
var _svd: WeaponData = load("res://weapons/svd/SVD.tres")


func _carrying(akm: Array[int], m4a1: Array[int]) -> CarriedAmmo:
	var supply: CarriedAmmo = CarriedAmmo.new()
	supply.set_rounds_for(_akm, akm)
	supply.set_rounds_for(_m4a1, m4a1)
	return supply


func _rounds(supply: CarriedAmmo) -> int:
	return supply.magazines.reduce(func(sum: int, magazine: Magazine) -> int: return sum + magazine.rounds, 0)


func test_only_guns_of_the_family_take_the_magazine() -> void:
	var supply: CarriedAmmo = _carrying([30, 12], [25])
	assert_array(supply.rounds_for(_rk95)).is_equal([30, 12])
	assert_array(supply.rounds_for(_m4a1)).is_equal([25])
	assert_array(supply.rounds_for(_mosin)).is_empty()
	assert_int(supply.swap(_svd, 3, true)).is_equal(-1)
	assert_int(supply.magazines.size()).is_equal(3)


func test_swap_takes_the_fullest_and_keeps_the_old_one_even_empty() -> void:
	var supply: CarriedAmmo = _carrying([8, 30, 12], [30])
	assert_int(supply.swap(_rk95, 0, true)).is_equal(30)
	assert_array(supply.rounds_for(_akm)).is_equal([8, 12, 0])
	assert_int(supply.swap(_akm, 5, true)).is_equal(12)
	assert_array(supply.rounds_for(_akm)).is_equal([8, 0, 5])
	assert_int(_rounds(supply)).is_equal(43)
	assert_int(supply.swap(_akm, 0, false)).is_equal(8)
	assert_array(supply.rounds_for(_akm)).is_equal([0, 5])


func test_empty_magazines_are_no_help() -> void:
	assert_int(_carrying([0, 0], [30]).swap(_akm, 4, true)).is_equal(-1)


func test_slots_and_bullets_have_a_limit() -> void:
	var supply: CarriedAmmo = CarriedAmmo.new()
	for i: int in CarriedAmmo.SETTINGS.magazine_slots:
		assert_bool(supply.add_magazine(Magazine.of(_akm, 30))).is_true()
	assert_bool(supply.add_magazine(Magazine.of(_akm, 30))).is_false()
	# A swap works with every slot taken: one out, one in.
	assert_int(supply.swap(_akm, 7, true)).is_equal(30)
	assert_int(supply.magazines.size()).is_equal(CarriedAmmo.SETTINGS.magazine_slots)
	assert_int(supply.add_bullets("9x19", 290)).is_equal(290)
	assert_int(supply.add_bullets("9x19", 25)).is_equal(10)


func test_bullets_belong_to_a_calibre() -> void:
	var supply: CarriedAmmo = CarriedAmmo.new()
	supply.add_bullets(_mosin.caliber, 1)
	assert_int(supply.bullets_of(_svd.caliber)).is_equal(1)
	assert_bool(supply.take_bullet(_akm.caliber)).is_false()
	assert_bool(supply.take_bullet(_svd.caliber)).is_true()
	assert_bool(supply.take_bullet(_svd.caliber)).is_false()


func test_save_and_load_through_text() -> void:
	var supply: CarriedAmmo = _carrying([30, 0], [11])
	supply.add_bullets("9x19", 47)
	var loaded: CarriedAmmo = CarriedAmmo.new()
	loaded.add_bullets("12/70", 5)
	loaded.load_state(SaveRules.from_text(SaveRules.to_text(supply.save_state())))
	assert_dict(loaded.save_state()).is_equal(supply.save_state())
	loaded.load_state({"magazines": [{"family": "ak_762", "caliber": "7.62x39", "capacity": 30, "rounds": 999}, 4]})
	assert_array(loaded.rounds_for(_akm)).is_equal([30])
