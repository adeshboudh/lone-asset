# LASER ATTACHMENT SCRIPT. Port of rtv_full/Scripts/Laser.gd.
# Lives on laser roots like attachments/anpeq/ANPEQ_Active.tscn. Toggles the beam
# (see docs/guides/attachments.md Stage 6). SANDBOX EDIT: preload paths lowercased
# to res://resources/. Used by: laser attachment scenes, WeaponRig via activeLaser.
extends Node3D

var audioLibrary = preload("res://resources/AudioLibrary.tres")
var audioInstance2D = preload("res://resources/AudioInstance2D.tscn")


@onready var laser = $Laser
@onready var point = $Laser / Point
@onready var raycast = $Laser / Raycast


var active = false

func _input(_event):
	if Input.is_action_just_pressed("laser") && visible:
		active = !active

		if active:
			raycast.global_position = owner.raycast.global_position
			laser.show()
			PlayGadget()
		else:
			laser.hide()
			PlayGadget()

func _process(_delta):
	if active:
		if raycast.is_colliding():
			point.global_position = raycast.get_collision_point()
			point.show()
		else:
			point.hide()



func PlayGadget():
	var audio = audioInstance2D.instantiate()
	add_child(audio)
	audio.PlayInstance(audioLibrary.gadget)
