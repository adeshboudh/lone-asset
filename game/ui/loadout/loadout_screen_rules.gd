class_name LoadoutScreenRules
extends RefCounted
## Pure rules of the weapon rack's gun list: which attachment goes in which slot, what a click does to the
## selection, and what stays fitted when another gun is picked. A selection is slot name -> attachment name
## ("" = empty). A gun is an entry of Loadout.GUNS.

const SLOTS: Array[String] = ["optic", "muzzle", "laser"]
## Order of the gun groups on screen (WeaponData.weaponType).
const TYPE_ORDER: Array[String] = ["Rifle", "SMG", "Bolt", "Shotgun", "Pistol"]
const TYPE_TITLES: Dictionary = {
	"Rifle": "RIFLES", "SMG": "SUBMACHINE GUNS", "Bolt": "BOLT ACTION", "Shotgun": "SHOTGUNS", "Pistol": "PISTOLS",
}


static func empty_selection() -> Dictionary:
	return {"optic": "", "muzzle": "", "laser": ""}


## The attachments a gun takes in a slot.
static func options(gun: Dictionary, slot: String) -> Array:
	return gun.get(slot + "s", []) as Array


static func fits(gun: Dictionary, slot: String, attachment: String) -> bool:
	return options(gun, slot).has(attachment)


## Clicking an attachment fits it; clicking the fitted one takes it off. One that does not fit changes nothing.
static func toggled(gun: Dictionary, selection: Dictionary, slot: String, attachment: String) -> Dictionary:
	var result: Dictionary = selection.duplicate()
	if String(selection.get(slot, "")) == attachment:
		result[slot] = ""
	elif fits(gun, slot, attachment):
		result[slot] = attachment
	return result


## The selection after changing to another gun: attachments the new gun also takes stay on.
static func carried_over(gun: Dictionary, selection: Dictionary) -> Dictionary:
	var result: Dictionary = empty_selection()
	for slot: String in SLOTS:
		var attachment: String = String(selection.get(slot, ""))
		if fits(gun, slot, attachment):
			result[slot] = attachment
	return result


## Gun ids per weapon type in screen order. `types` is gun id -> weapon type; a type not in TYPE_ORDER goes last.
static func grouped(types: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for type: String in TYPE_ORDER:
		if types.values().has(type):
			result[type] = []
	for id: String in types:
		var type: String = String(types[id])
		if not result.has(type):
			result[type] = []
		(result[type] as Array).append(id)
	return result
