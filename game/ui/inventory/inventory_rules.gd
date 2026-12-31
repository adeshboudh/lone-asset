class_name InventoryRules
extends RefCounted
## What the player can do with a carried magazine. Each answer is the reason why not, for the screen; "" means yes. Pure.


static func fill_hint(supply: CarriedAmmo, magazine: Magazine) -> String:
	if magazine.rounds >= magazine.capacity:
		return "It is full"
	if supply.bullets_of(magazine.caliber) <= 0:
		return "No loose %s bullets" % magazine.caliber
	return ""


static func empty_hint(supply: CarriedAmmo, magazine: Magazine) -> String:
	if magazine.rounds <= 0:
		return "It is empty"
	if supply.bullets_of(magazine.caliber) >= CarriedAmmo.SETTINGS.bullets_per_caliber:
		return "No room for more %s bullets" % magazine.caliber
	return ""


static func load_hint(magazine: Magazine, gun: WeaponData, gun_ready: bool) -> String:
	if not magazine.fits(gun):
		return "Does not fit this gun"
	if magazine.rounds <= 0:
		return "It is empty"
	return "" if gun_ready else "The gun is busy or jammed"


## Names of the guns that take a magazine family: "AKM, RK-95".
static func guns_for(family: String) -> String:
	var names: Array[String] = []
	for id: String in Loadout.GUNS:
		if family != "" and Loadout.data_of(id).magazineFamily == family:
			names.append(Loadout.GUNS[id]["name"])
	return ", ".join(names)


## Every calibre of the game's guns, in the order of the gun list.
static func calibers() -> Array[String]:
	var found: Array[String] = []
	for id: String in Loadout.GUNS:
		if not found.has(Loadout.data_of(id).caliber):
			found.append(Loadout.data_of(id).caliber)
	return found
