class_name Magazine
extends RefCounted
## One magazine: which guns take it, which bullets go in, and how many are in it.

var family: String
var caliber: String
var capacity: int
var rounds: int


## A magazine for this gun.
static func of(data: WeaponData, count: int) -> Magazine:
	return create(data.magazineFamily, data.caliber, data.magazineSize, count)


static func create(for_family: String, bullets: String, size: int, count: int) -> Magazine:
	var magazine: Magazine = Magazine.new()
	magazine.family = for_family
	magazine.caliber = bullets
	magazine.capacity = maxi(size, 0)
	magazine.rounds = clampi(count, 0, magazine.capacity)
	return magazine


func fits(data: WeaponData) -> bool:
	return family != "" and family == data.magazineFamily


func save_state() -> Dictionary:
	return {"family": family, "caliber": caliber, "capacity": capacity, "rounds": rounds}


static func from_state(state: Dictionary) -> Magazine:
	return create(String(state.get("family", "")), String(state.get("caliber", "")),
		int(state.get("capacity", 0)), int(state.get("rounds", 0)))
