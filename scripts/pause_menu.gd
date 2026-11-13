class_name PauseMenu
extends CanvasLayer
## ESC pause menu: Resume, Diary, Controls (every key, from GameInput), Settings (music, effects
## and voice volume, read lines aloud, mute - all saved at once) and Quit. Pauses the whole game
## tree while open; this node keeps running (process_mode Always).

@onready var _main: Control = $Root/Center/Card/Rows/Main
@onready var _controls_page: Control = $Root/Center/Card/Rows/ControlsPage
@onready var _settings_page: Control = $Root/Center/Card/Rows/SettingsPage
@onready var _keys: GridContainer = $Root/Center/Card/Rows/ControlsPage/Keys
@onready var _resume: Button = $Root/Center/Card/Rows/Main/Resume
@onready var _read_aloud: CheckButton = $Root/Center/Card/Rows/SettingsPage/ReadAloud
@onready var _music: HSlider = $Root/Center/Card/Rows/SettingsPage/Music
@onready var _effects: HSlider = $Root/Center/Card/Rows/SettingsPage/Effects
@onready var _voice_volume: HSlider = $Root/Center/Card/Rows/SettingsPage/VoiceVolume
@onready var _mute: CheckButton = $Root/Center/Card/Rows/SettingsPage/Mute


func _ready() -> void:
	visible = false
	_resume.pressed.connect(close)
	($Root/Center/Card/Rows/Main/Controls as Button).pressed.connect(_show_page.bind(_controls_page))
	($Root/Center/Card/Rows/Main/Settings as Button).pressed.connect(_show_page.bind(_settings_page))
	($Root/Center/Card/Rows/Main/Quit as Button).pressed.connect(_quit)
	($Root/Center/Card/Rows/Main/Diary as Button).pressed.connect(_open_diary)
	($Root/Center/Card/Rows/ControlsPage/Back as Button).pressed.connect(_show_page.bind(_main))
	($Root/Center/Card/Rows/SettingsPage/Back as Button).pressed.connect(_show_page.bind(_main))
	_read_aloud.toggled.connect(func(on: bool) -> void: Sound.set_read_aloud(on))
	_music.value_changed.connect(func(value: float) -> void: Sound.set_music_volume(value))
	_effects.value_changed.connect(func(value: float) -> void: Sound.set_sfx_volume(value))
	_voice_volume.value_changed.connect(func(value: float) -> void: Sound.set_voice_volume(value))
	_mute.toggled.connect(func(on: bool) -> void: Sound.set_muted(on))
	Sound.settings_changed.connect(_read_settings)
	_read_aloud.disabled = not Voice.is_available()
	if _read_aloud.disabled:
		_read_aloud.text += " - not on this computer"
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
	for row: Array in GameInput.controls_rows():
		rows.append("%s - %s" % [row[0], row[1]])
	return rows


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause") or event.is_echo() or Diary.is_open():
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
	for pair: Array in GameInput.controls_rows():
		var keys: Label = Label.new()
		keys.text = str(pair[0])
		keys.add_theme_color_override("font_color", Color(0.54, 0.31, 0.85))
		keys.add_theme_font_size_override("font_size", 18)
		var what: Label = Label.new()
		what.text = str(pair[1])
		what.add_theme_font_size_override("font_size", 18)
		_keys.add_child(keys)
		_keys.add_child(what)


func _read_settings() -> void:
	_read_aloud.set_pressed_no_signal(Sound.read_aloud)
	_music.set_value_no_signal(Sound.music_volume)
	_effects.set_value_no_signal(Sound.sfx_volume)
	_voice_volume.set_value_no_signal(Sound.voice_volume)
	_mute.set_pressed_no_signal(Sound.muted)


## The Diary opens on top; closing it comes back here (still paused).
func _open_diary() -> void:
	Diary.open()


func _quit() -> void:
	Sound.quit_game()
