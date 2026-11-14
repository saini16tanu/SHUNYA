class_name SettingsPanelUI
extends CanvasLayer
## Autoload "SettingsPanel": the paper Settings card. Open it with the gear button (top-right), or
## Settings in the pause menu. Every slider shows its value, works at once and is saved at once
## (autoload Sound -> user://settings.cfg). Pauses the game while open. ESC or Close shuts it.

const THEME: Theme = preload("res://art/paper_theme.tres")
const INK: Color = Color(0.294, 0.247, 0.333)
const PURPLE: Color = Color(0.54, 0.31, 0.85)

var _paused_by_me: bool = false
var _sliders: Dictionary = {}  ## name -> HSlider
var _values: Dictionary = {}  ## name -> Label showing the value
var _rows: VBoxContainer
var _style: OptionButton
var _tip: Label
var _test: Button
var _voice_info: Label
var _mute: CheckButton
var _invert: CheckButton


func _ready() -> void:
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = THEME
	add_child(root)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.12, 0.08, 0.2, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(1, 0.98, 0.94)
	style.border_color = INK
	style.set_border_width_all(4)
	style.set_corner_radius_all(10)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 20
	style.content_margin_bottom = 24
	style.shadow_color = Color(0.1, 0.08, 0.15, 0.35)
	style.shadow_size = 1
	style.shadow_offset = Vector2(9, 9)
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	card.add_child(_rows)
	var title: Label = Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 32)
	_rows.add_child(title)
	_slider("master", "Master volume", 0.0, 1.0, func(v: float) -> void: Sound.set_master_volume(v))
	_slider("music", "Music", 0.0, 1.0, func(v: float) -> void: Sound.set_music_volume(v))
	_slider("effects", "Effects", 0.0, 1.0, func(v: float) -> void: Sound.set_sfx_volume(v))
	_slider("voices", "Character voices", 0.0, 1.0, func(v: float) -> void: Sound.set_voice_volume(v))
	_slider("ira_pitch", "Ira voice pitch", 0.6, 1.6, func(v: float) -> void: Sound.set_voice_pitch("Ira", v), true)
	_slider("chhotu_pitch", "Chhotu voice pitch", 0.6, 1.6, func(v: float) -> void: Sound.set_voice_pitch("Chhotu", v), true)
	_slider("mouse", "Mouse sensitivity", 0.2, 3.0, func(v: float) -> void: Sound.set_mouse_sensitivity(v), true)
	_invert = CheckButton.new()
	_invert.text = "Invert mouse Y (mouse up = look down)"
	_invert.toggled.connect(func(on: bool) -> void: Sound.set_invert_y(on))
	_rows.add_child(_invert)
	var style_row: HBoxContainer = HBoxContainer.new()
	style_row.add_theme_constant_override("separation", 14)
	var style_label: Label = Label.new()
	style_label.text = "Voice style"
	style_label.custom_minimum_size = Vector2(200, 0)
	style_label.add_theme_font_size_override("font_size", 19)
	_style = OptionButton.new()
	_style.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item: String in ["Spoken", "Chirps", "Off"]:
		_style.add_item(item)
	_style.item_selected.connect(func(i: int) -> void:
		Sound.set_voice_style(SoundSystem.VOICE_STYLES[i])
		_read_settings())
	_test = Button.new()
	_test.text = "Voice test"
	_test.pressed.connect(func() -> void: Voice.test_voice())
	style_row.add_child(style_label)
	style_row.add_child(_style)
	style_row.add_child(_test)
	_rows.add_child(style_row)
	_voice_info = Label.new()
	_voice_info.add_theme_font_size_override("font_size", 16)
	_rows.add_child(_voice_info)
	_tip = Label.new()
	_tip.text = "Tip: for a real voice, open macOS System Settings > Accessibility > Spoken Content > System voice > Manage Voices > English and download \"Zoe (Premium)\". Restart the game: Ira will use it. Or record her lines: voice/README.md."
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size = Vector2(480, 0)
	_tip.add_theme_color_override("font_color", PURPLE)
	_tip.add_theme_font_size_override("font_size", 15)
	_rows.add_child(_tip)
	_mute = CheckButton.new()
	_mute.text = "Mute everything (M)"
	_mute.toggled.connect(func(on: bool) -> void: Sound.set_muted(on))
	_rows.add_child(_mute)
	var close_button: Button = Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close)
	_rows.add_child(close_button)
	for button: BaseButton in find_children("*", "BaseButton", true, false):
		button.pressed.connect(func() -> void: Sound.play("click"))
	Sound.settings_changed.connect(_read_settings)
	_read_settings()


func open() -> void:
	Voice.refresh()  # a voice installed while the game runs shows up here
	_read_settings()
	if visible:
		return
	visible = true
	Voice.stop()
	_paused_by_me = not get_tree().paused
	get_tree().paused = true


func close() -> void:
	if not visible:
		return
	visible = false
	if _paused_by_me:
		get_tree().paused = false
	_paused_by_me = false


func is_open() -> bool:
	return visible


## The slider called `name` (master, music, effects, voices, ira_pitch, chhotu_pitch, mouse). Tests use it.
func slider(slider_name: String) -> HSlider:
	return _sliders.get(slider_name) as HSlider


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause") and not event.is_echo():
		close()
		get_viewport().set_input_as_handled()


func _slider(slider_name: String, text: String, low: float, high: float, apply: Callable, pitch: bool = false) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var label: Label = Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(200, 0)
	label.add_theme_font_size_override("font_size", 19)
	var bar: HSlider = HSlider.new()
	bar.min_value = low
	bar.max_value = high
	bar.step = 0.05
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var value: Label = Label.new()
	value.custom_minimum_size = Vector2(60, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_color_override("font_color", PURPLE)
	value.add_theme_font_size_override("font_size", 19)
	bar.value_changed.connect(func(v: float) -> void:
		apply.call(v)
		value.text = _value_text(v, pitch))
	if slider_name.ends_with("pitch"):  # let the player hear the new pitch
		bar.drag_ended.connect(func(_changed: bool) -> void:
			Sound.play_syllable("ira" if slider_name == "ira_pitch" else "chhotu", "hello", Voice.babble_pitch("Ira" if slider_name == "ira_pitch" else "Chhotu")))
	row.add_child(label)
	row.add_child(bar)
	row.add_child(value)
	_rows.add_child(row)
	_sliders[slider_name] = bar
	_values[slider_name] = value


static func _value_text(v: float, pitch: bool) -> String:
	return "x%.2f" % v if pitch else "%d%%" % roundi(v * 100.0)


func _read_settings() -> void:
	var now: Dictionary = {
		"master": Sound.master_volume, "music": Sound.music_volume, "effects": Sound.sfx_volume,
		"voices": Sound.voice_volume, "ira_pitch": Sound.pitch_of("Ira"), "chhotu_pitch": Sound.pitch_of("Chhotu"),
		"mouse": Sound.mouse_sensitivity,
	}
	for key: String in now:
		(_sliders[key] as HSlider).set_value_no_signal(now[key])
		(_values[key] as Label).text = _value_text(float(now[key]), key.ends_with("pitch") or key == "mouse")
	_style.select(maxi(SoundSystem.VOICE_STYLES.find(Sound.voice_style), 0))
	_tip.visible = Voice.needs_voice_tip()
	_voice_info.text = voice_info()


## One line about who speaks how, e.g. "Ira: Zoe (Premium) - Chhotu: chirps".
func voice_info() -> String:
	if Sound.voice_style == "off":
		return "Voices off: subtitles only."
	var ira: String = Voice.voice_name("Ira") if Sound.voice_style == "spoken" and Voice.has_good_voice("Ira") else "cute chirps"
	return "Ira: %s  -  Chhotu: cute chirps (recorded lines play first)" % ira
	_mute.set_pressed_no_signal(Sound.muted)
	_invert.set_pressed_no_signal(Sound.invert_y)
