class_name MagazineCell
extends LoadoutCell
## One magazine: a drawn magazine filled up to the rounds in it, the count, and the guns that take it.

const BODY: Vector2 = Vector2(30, 64)
const OUTLINE: Color = Color(0.9, 0.91, 0.92, 0.55)
const ROUNDS: Color = Color(0.9, 0.91, 0.92, 0.9)

var _count: Label
var _share: float = -1.0  # how full (0-1); below 0 = no magazine, nothing drawn


func _init() -> void:
	super()
	_count = Label.new()
	_count.theme_type_variation = &"HeaderLabel"
	_count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_count.offset_left = 70.0
	_count.offset_bottom = -24.0
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)


func show_rounds(rounds: int, capacity: int, caption_text: String) -> void:
	_share = float(rounds) / maxi(capacity, 1)
	_count.text = "%d / %d" % [rounds, capacity]
	show_item(null, caption_text)
	queue_redraw()


func show_nothing(caption_text: String) -> void:
	_share = -1.0
	_count.text = ""
	show_item(null, caption_text)
	queue_redraw()


func count_text() -> String:
	return _count.text


func _draw() -> void:
	if _share < 0.0:
		return
	var body: Rect2 = Rect2(Vector2(26.0, (size.y - 24.0 - BODY.y) * 0.5 + 2.0), BODY)
	var fill: Rect2 = body.grow(-4.0)
	var height: float = fill.size.y * _share
	draw_rect(Rect2(fill.position.x, fill.end.y - height, fill.size.x, height), ROUNDS)
	draw_rect(body, OUTLINE, false, 2.0)


func _drag_preview() -> Control:
	var label: Label = Label.new()
	label.theme_type_variation = &"HeaderLabel"
	label.text = _count.text
	return label
