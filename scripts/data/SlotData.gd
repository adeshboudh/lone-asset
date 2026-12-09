extends Resource
class_name SlotData
# SLOT DATA: the CURRENT STATE of one item copy in the player's hands or inventory.
# ItemData/WeaponData say what an item IS (shared by all copies); SlotData says what THIS copy has:
# how many rounds, is one chambered, fire mode, wear. In the real game these are saved to disk.
# In the sandbox WeaponRig.gd creates one SlotData for the AK-12.


# Which item this slot holds (the shared data), plus items attached to it (nested) or inside it (storage).
@export var itemData: ItemData
@export var nested: Array[ItemData]
@export var storage: Array[SlotData]
# State: condition 0-100 (low = jams more), amount (rounds in magazine / stack size),
# position (optic rail offset), mode (1 semi / 2 auto), zoom (scope zoom step),
# chamber (round in the chamber), casing (spent casing still in the gun), state ("Jammed" or "").
@export var condition = 100
@export var amount = 0
@export var position = 0
@export var mode = 1
@export var zoom = 1
@export var chamber: bool
@export var casing: bool
@export var state: String


# Inventory-grid placement (where the item sits in the Tetris-style inventory).
@export var gridPosition: Vector2
@export var gridRotated = false
@export var slot: String

# Update(): copy another slot's state into this one.
func Update(slotData: SlotData):
	itemData = slotData.itemData
	nested = slotData.nested.duplicate()
	storage = slotData.storage.duplicate()
	condition = slotData.condition
	amount = slotData.amount
	position = slotData.position
	mode = slotData.mode
	zoom = slotData.zoom
	chamber = slotData.chamber
	casing = slotData.casing
	state = slotData.state

# Reset(): clear this slot back to an empty default.
func Reset():
	itemData = null
	nested.clear()
	storage.clear()
	condition = 100
	amount = 0
	position = 0
	mode = 1
	zoom = 1
	chamber = false
	casing = false
	state = ""

# GridSave(): remember the item's inventory-grid position and rotation.
func GridSave(UIPosition: Vector2, UIRotation: bool):
	gridPosition = UIPosition
	gridRotated = UIRotation

func SlotSave(slotName):
	slot = slotName
