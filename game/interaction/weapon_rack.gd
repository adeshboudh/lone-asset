class_name WeaponRack
extends Node3D
## The gun rack at the start of the training course. Using it asks for the gun list (LoadoutMenu), which hands out a gun
## with a full starting supply. The level connects `opened`.

signal opened


func _ready() -> void:
	(%Interactable as Interactable).completed.connect(func(_actor: Node) -> void: opened.emit())
