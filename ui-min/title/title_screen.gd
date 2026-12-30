extends Control
## Title screen: the cover picture with frosted-glass menu buttons (Continue when a checkpoint exists, New game,
## Settings, Exit), a mission card and a tip line. Built in code from the UI theme (data/ui/lone_asset_theme.tres).

const COVER: Texture2D = preload("res://content/ui/menu/menu_cover.jpg")
const MISSION: MissionDefinition = preload("res://data/missions/m1_prototype.tres")
const TIPS: PackedStringArray = [
	"Use cover and the dark: guards react to light, noise and what they see.",
	"Crouch to move quietly. Doors and walls muffle sound.",
	"A weapon rack stands to the right of where you start. It has every gun.",
	"Tab opens the inventory. Empty magazines are worth keeping: you can fill them again.",
	"Reloading early keeps the rounds left in the old magazine.",
	"Scoped optics render picture-in-picture; pausing drops the scope picture.",
]

static var _benchmark_started: bool = false

var _continue_button: GlassButton
var _play_button: GlassButton
var _settings_button: GlassButton


func _ready() -> void:
	_build()
	_continue_button.visible = Saves.has_checkpoint()
	var settings: SettingsPanel = SettingsPanel.new()
	add_child(settings)
	_settings_button.pressed.connect(settings.open)
	settings.closed.connect(_settings_button.grab_focus)
	settings.closed.connect(func() -> void: _continue_button.visible = Saves.has_checkpoint())
	(_continue_button if _continue_button.visible else _play_button).grab_focus()
	# After the first focus, so opening the screen is silent. Before the actions, so a click sounds even when the
	# action leaves the screen.
	UiSounds.wire(self)
	_play_button.pressed.connect(Game.start_game)
	_continue_button.pressed.connect(Game.continue_game)
	Game.enter_title()
	if OS.get_cmdline_user_args().has("--benchmark") and not _benchmark_started:
		_benchmark_started = true
		Game.start_benchmark.call_deferred()
	Platform.mark_ready()


func _build() -> void:
	var cover: TextureRect = TextureRect.new()
	cover.texture = COVER
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The night picture is already dark: shown as it is.
	add_child(cover)
	add_child(_shade())
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 80)
	add_child(margin)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	margin.add_child(row)
	row.add_child(_left_column())
	var gap: Control = Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	row.add_child(_right_column())
	var tip: Label = Label.new()
	tip.theme_type_variation = &"MutedLabel"
	tip.text = "Tip: " + TIPS[randi() % TIPS.size()]
	tip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	tip.position = Vector2(80.0, -73.0)
	add_child(tip)
	var version: Label = Label.new()
	version.theme_type_variation = &"SmallLabel"
	version.text = "build %s" % ProjectSettings.get_setting("application/config/version")
	version.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.position = Vector2(-80.0, -67.0)
	add_child(version)


## Darker toward the left and the bottom, so the menu and the tip stay readable on any picture.
func _shade() -> Control:
	var gradient: Gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color(0.02, 0.03, 0.04, 0.88), Color(0.02, 0.03, 0.04, 0.35), Color(0.02, 0.03, 0.04, 0.0)])
	gradient.offsets = PackedFloat32Array([0.0, 0.42, 0.75])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var shade: TextureRect = TextureRect.new()
	shade.texture = texture
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return shade


func _left_column() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(700.0, 0.0)
	column.add_theme_constant_override("separation", 17)
	var title: Label = Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 73)
	title.text = "LONE ASSET"
	column.add_child(title)
	var subtitle: Label = Label.new()
	subtitle.theme_type_variation = &"AccentLabel"
	subtitle.text = "TACTICAL STEALTH  -  PROTOTYPE"
	column.add_child(subtitle)
	var space: Control = Control.new()
	space.custom_minimum_size = Vector2(0.0, 60.0)
	column.add_child(space)
	_continue_button = _menu_button("Continue", "Resume from the last checkpoint", true)
	_play_button = _menu_button("New game", "Start the mission from the beginning", false)
	_settings_button = _menu_button("Settings", "Graphics, audio and controls", false)
	var exit_button: GlassButton = _menu_button("Exit", "Quit the game", false)
	exit_button.pressed.connect(func() -> void: get_tree().quit())
	for button: GlassButton in [_continue_button, _play_button, _settings_button, exit_button]:
		column.add_child(button)
	return column


func _menu_button(title: String, subtitle: String, highlighted: bool) -> GlassButton:
	var button: GlassButton = GlassButton.new()
	button.title = title
	button.subtitle = subtitle
	button.highlighted = highlighted
	return button


func _right_column() -> Control:
	var card: GlassPanel = GlassPanel.new()
	card.custom_minimum_size = Vector2(567.0, 0.0)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 13)
	card.add_child(box)
	var heading: HBoxContainer = HBoxContainer.new()
	heading.add_theme_constant_override("separation", 13)
	var marker: ColorRect = ColorRect.new()
	marker.custom_minimum_size = Vector2(17.0, 17.0)
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marker.color = Color("3ddc5f")
	heading.add_child(marker)
	var heading_label: Label = Label.new()
	heading_label.theme_type_variation = &"HeaderLabel"
	heading_label.text = "CURRENT MISSION"
	heading.add_child(heading_label)
	box.add_child(heading)
	box.add_child(HSeparator.new())
	var name_label: Label = Label.new()
	name_label.theme_type_variation = &"HeaderLabel"
	name_label.text = MISSION.display_name
	box.add_child(name_label)
	for objective: ObjectiveDefinition in MISSION.objectives:
		var line: Label = Label.new()
		line.theme_type_variation = &"MutedLabel"
		line.text = "-  " + objective.text
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(line)
	return card
