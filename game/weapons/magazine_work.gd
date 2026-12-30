class_name MagazineWork
extends RefCounted
## Filling or emptying one carried magazine, one bullet at a time (`bullet_move_s` in data/weapons/reload.tres). It can
## stop after any bullet: what has moved stays where it is. Pure.

var magazine: Magazine
var filling: bool

var _supply: CarriedAmmo
var _wait: float = 0.0


static func start(supply: CarriedAmmo, for_magazine: Magazine, fill: bool) -> MagazineWork:
	var work: MagazineWork = MagazineWork.new()
	work._supply = supply
	work.magazine = for_magazine
	work.filling = fill
	return work


## Returns how many bullets moved in this time.
func advance(delta: float) -> int:
	var moved: int = 0
	_wait += delta
	while _wait >= CarriedAmmo.SETTINGS.bullet_move_s and not is_done():
		_wait -= CarriedAmmo.SETTINGS.bullet_move_s
		if filling:
			_supply.fill_one(magazine)
		else:
			_supply.empty_one(magazine)
		moved += 1
	return moved


func is_done() -> bool:
	return not (_supply.can_fill(magazine) if filling else _supply.can_empty(magazine))
