class_name PauseMenu
extends CanvasLayer
## ESC pause menu: Resume, Controls (every key, read from GameInput), Settings (voices on/off,
## music and effects volume, mute) and Quit. Pauses the whole game tree while open; this node keeps
## running (process_mode Always).

## What each action does, in the order the Controls page lists them.
const ACTION_NAMES: Array[Array] = [
	["move_forward", "Walk forward"], ["move_back", "Walk back"], ["move_left", "Walk left"],
	["move_right", "Walk right"], ["jump", "Jump"], ["dash", "Tap: Tez-Keeda teleport"],
	["teleport", "Tez-Keeda teleport"], ["dimension", "Aayam Chakra (3D / 2D)"],
	["camera_left", "Turn camera left"], ["camera_right", "Turn camera right"],
	["advance", "Next line (hold: skip)"], ["pause", "Pause"], ["mute", "Mute"], ["toggle_fps", "FPS counter"],
]

@onready var _main: Control = $Root/Center/Card/Rows/Main
@onready var _controls_page: Control = $Root/Center/Card/Rows/ControlsPage
@onready var _settings_page: Control = $Root/Center/Card/Rows/SettingsPage
@onready var _keys: GridContainer = $Root/Center/Card/Rows/ControlsPage/Keys
@onready var _resume: Button = $Root/Center/Card/Rows/Main/Resume
@onready var _voice: CheckButton = $Root/Center/Card/Rows/SettingsPage/Voice
@onready var _music: HSlider = $Root/Center/Card/Rows/SettingsPage/Music
@onready var _effects: HSlider = $Root/Center/Card/Rows/SettingsPage/Effects
@onready var _mute: CheckButton = $Root/Center/Card/Rows/SettingsPage/Mute


func _ready() -> void:
	visible = false
	_resume.pressed.connect(close)
	($Root/Center/Card/Rows/Main/Controls as Button).pressed.connect(_show_page.bind(_controls_page))
	($Root/Center/Card/Rows/Main/Settings as Button).pressed.connect(_show_page.bind(_settings_page))
	($Root/Center/Card/Rows/Main/Quit as Button).pressed.connect(_quit)
	($Root/Center/Card/Rows/ControlsPage/Back as Button).pressed.connect(_show_page.bind(_main))
	($Root/Center/Card/Rows/SettingsPage/Back as Button).pressed.connect(_show_page.bind(_main))
	_voice.toggled.connect(func(on: bool) -> void: Sound.set_voice_on(on))
	_music.value_changed.connect(func(value: float) -> void: Sound.set_music_volume(value))
	_effects.value_changed.connect(func(value: float) -> void: Sound.set_sfx_volume(value))
	_mute.toggled.connect(func(on: bool) -> void:
		if on != Sound.muted:
			Sound.toggle_mute())
	Sound.settings_changed.connect(_read_settings)
	_voice.disabled = not Voice.is_available()
	_fill_keys()
	_read_settings()
	for button: BaseButton in find_children("*", "BaseButton", true, false):
		button.pressed.connect(func() -> void: Sound.play("click"))


func open() -> void:
	if visible:
		return
	visible = true
	get_tree().paused = true
	Voice.stop()
	_show_page(_main)


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false


func is_open() -> bool:
	return visible


## Text of the Controls page, one "keys - what it does" row per action (tests read it).
func controls_rows() -> Array[String]:
	var rows: Array[String] = []
	for pair: Array in ACTION_NAMES:
		rows.append("%s - %s" % [keys_for(str(pair[0])), str(pair[1])])
	return rows


static func keys_for(action: String) -> String:
	var names: Array[String] = []
	for key: Key in GameInput.KEYS.get(action, []):
		var key_name: String = OS.get_keycode_string(key)
		names.append({"Up": "Up arrow", "Down": "Down arrow", "Left": "Left arrow", "Right": "Right arrow",
			"Kp Enter": "Keypad Enter", "Escape": "ESC"}.get(key_name, key_name))
	return " / ".join(names)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if not visible:
		open()
	elif not _main.visible:
		_show_page(_main)  # ESC on a sub-page goes back
	else:
		close()


func _show_page(page: Control) -> void:
	for each: Control in [_main, _controls_page, _settings_page]:
		each.visible = each == page
	var first: Control = page.find_children("*", "BaseButton", true, false).front() as Control
	if first != null:
		first.grab_focus.call_deferred()


func _fill_keys() -> void:
	for pair: Array in ACTION_NAMES:
		var keys: Label = Label.new()
		keys.text = keys_for(str(pair[0]))
		keys.add_theme_color_override("font_color", Color(0.54, 0.31, 0.85))
		keys.add_theme_font_size_override("font_size", 18)
		var what: Label = Label.new()
		what.text = str(pair[1])
		what.add_theme_font_size_override("font_size", 18)
		_keys.add_child(keys)
		_keys.add_child(what)


func _read_settings() -> void:
	_voice.set_pressed_no_signal(Sound.voice_on)
	_music.set_value_no_signal(Sound.music_volume)
	_effects.set_value_no_signal(Sound.sfx_volume)
	_mute.set_pressed_no_signal(Sound.muted)


func _quit() -> void:
	Sound.quit_game()
