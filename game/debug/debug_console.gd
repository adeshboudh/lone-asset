extends Node
## Developer console for the playtest (debug builds only): a one-line prompt
## toggled with F1. Commands: `debug_give_rtv <id>` equips a sandbox gun
## through the scene's Loadout, `help` lists commands. No loadout UI; the game
## never calls this itself.
## (No class_name: the name belongs to the autoload singleton.)

const MAX_LINES: int = 8

var _panel: PanelContainer
var _output: Label
var _entry: LineEdit
var _lines: PackedStringArray = PackedStringArray()


static func parse_command(text: String) -> Array:
	var parts: PackedStringArray = text.strip_edges().split(" ", false)
	if parts.is_empty():
		return [&"", ""]
	var arg: String = parts[1] if parts.size() > 1 else ""
	return [StringName(parts[0]), arg]


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 30
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.visible = false
	var box := VBoxContainer.new()
	_output = Label.new()
	_output.add_theme_color_override(&"font_color", Color(0.7, 1.0, 0.8))
	_output.add_theme_color_override(&"font_shadow_color", Color.BLACK)
	_output.add_theme_constant_override(&"shadow_offset_x", 1)
	_output.add_theme_constant_override(&"shadow_offset_y", 1)
	_entry = LineEdit.new()
	_entry.placeholder_text = "debug_give_rtv <id>  (F1 to close)"
	_entry.text_submitted.connect(_run)
	box.add_child(_output)
	box.add_child(_entry)
	panel.add_child(box)
	layer.add_child(panel)
	add_child(layer)
	_panel = panel


func _unhandled_input(event: InputEvent) -> void:
	if _panel == null:
		return
	if event.is_action_pressed(&"debug_console"):
		_panel.visible = not _panel.visible
		if _panel.visible:
			_entry.text = ""
			_entry.grab_focus()
		else:
			_entry.release_focus()
		get_viewport().set_input_as_handled()


func _run(text: String) -> void:
	var parsed: Array = parse_command(text)
	_entry.text = ""
	match parsed[0]:
		&"debug_give_rtv":
			_give(String(parsed[1]))
		&"help":
			_say("commands: debug_give_rtv <id> | help")
			_say("ids: sandbox gun ids, e.g. ak12 (see Loadout.GUNS)")
		&"":
			pass
		_:
			_say("unknown command: %s" % String(parsed[0]))


func _give(definition_id: String) -> void:
	if definition_id.is_empty():
		_say("usage: debug_give_rtv <id>")
		return
	var loadout: Loadout = get_tree().get_first_node_in_group(&"loadout") as Loadout
	if loadout == null:
		_say("no loadout in this scene")
		return
	if loadout.equip(definition_id, "", "", ""):
		_say("gave %s" % loadout.current_gun)
	else:
		_say("unknown gun or equip failed: %s" % definition_id)


func _say(line: String) -> void:
	_lines.append(line)
	while _lines.size() > MAX_LINES:
		_lines.remove_at(0)
	_output.text = "\n".join(_lines)
