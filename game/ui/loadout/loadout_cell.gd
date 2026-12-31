class_name LoadoutCell
extends GlassButton
## One inventory cell of the loadout screen: a picture with a name under it. It can be dragged and dropped on, and
## holds no rules: the screen sets `payload` (what dragging it carries; empty = not draggable), `accepts` and
## `dropped`.

## The item pictures are dark on the dark glass; this lifts them.
const PICTURE_TINT: Color = Color(1.7, 1.7, 1.7)

var payload: Dictionary = {}
## func(payload: Dictionary) -> bool
var accepts: Callable
## func(payload: Dictionary) -> void
var dropped: Callable

var _picture: TextureRect
var _caption: Label


func _init() -> void:
	super()
	focus_mode = Control.FOCUS_NONE
	_picture = TextureRect.new()
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.offset_left = 8.0
	_picture.offset_top = 6.0
	_picture.offset_right = -8.0
	_picture.offset_bottom = -24.0
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.self_modulate = PICTURE_TINT
	add_child(_picture)
	_caption = Label.new()
	_caption.theme_type_variation = &"SmallLabel"
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption.offset_left = 4.0
	_caption.offset_top = -24.0
	_caption.offset_right = -4.0
	_caption.offset_bottom = -2.0
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_caption)


func show_item(picture: Texture2D, caption: String) -> void:
	_picture.texture = picture
	_caption.text = caption


static func part_icon(part: String) -> Texture2D:
	return (load(part_path(part)) as ItemData).icon


static func part_path(part: String) -> String:
	return "res://attachments/%s/%s.tres" % [part.to_lower(), part]


func caption() -> String:
	return _caption.text


func _get_drag_data(_at_position: Vector2) -> Variant:
	if payload.is_empty():
		return null
	set_drag_preview(_drag_preview())
	return payload


func _drag_preview() -> Control:
	var preview: TextureRect = TextureRect.new()
	preview.texture = _picture.texture
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.size = _picture.size
	return preview


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and accepts.is_valid() and bool(accepts.call(data))


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	dropped.call(data)
