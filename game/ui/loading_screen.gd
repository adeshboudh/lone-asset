class_name LoadingScreen
extends CanvasLayer
## Shown from the click on Play until the level is there.


func _init() -> void:
	layer = 50
	var ground: ColorRect = ColorRect.new()
	ground.color = Color(0.02, 0.03, 0.04, 0.88)
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ground)
	var label: Label = Label.new()
	label.theme_type_variation = &"HeaderLabel"
	label.text = "LOADING"
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(label)
	hide()
