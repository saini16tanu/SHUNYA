class_name SoundSystem
extends Node
## Autoload "Sound": sound effects, music, the little gibberish voices, and the sound settings.
##
## All sounds are made by tools/make_audio.py (no downloads). Effects play on the "SFX" bus from a
## small pool of players; voices ("babble" syllables, one per word) on the "Voice" bus; music on
## the "Music" bus, cross-fading when a new track starts - so it fades smoothly from one scene into
## the next (this node lives across scene changes).
##
## Settings (music, effects, voice volume, "read lines aloud" TTS, mute) are saved to
## user://settings.cfg on every change and loaded at start. A speaker button in the bottom-right
## corner (or M) mutes and unmutes, everywhere, even in menus.

signal settings_changed

const SFX_DIR: String = "res://art/sfx/"
const MUSIC_DIR: String = "res://art/music/"
const SFX_NAMES: Array[String] = [
	"step_1", "step_2", "step_3", "jump", "long_jump", "land", "teleport", "fold", "yaad", "crack",
	"wormhole_hum", "gehra_hum", "blip", "vismriti_crackle", "nope", "click", "chapter_end", "rip",
]
const BABBLE_VOICES: Array[String] = ["chhotu", "ira"]
const VOWELS: String = "aeiou"
const MUSIC_NAMES: Array[String] = ["room_night", "outside"]
const DEFAULT_SETTINGS_PATH: String = "user://settings.cfg"
const POOL_SIZE: int = 10
const SILENT_DB: float = -50.0
const INK: Color = Color(0.294, 0.247, 0.333)
const PURPLE: Color = Color(0.54, 0.31, 0.85)

var music_volume: float = 0.7  ## 0..1
var sfx_volume: float = 0.9  ## 0..1
var voice_volume: float = 0.8  ## 0..1: the gibberish voices and "read lines aloud"
var read_aloud: bool = false  ## text-to-speech for dialogue (off by default: it sounds robotic)
var muted: bool = false
var settings_path: String = DEFAULT_SETTINGS_PATH  ## tests point this at a scratch file

var _sfx: Dictionary = {}  ## name -> AudioStream
var _music: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _voice_pool: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _music_players: Array[AudioStreamPlayer] = []
var _music_current: int = 0
var _music_name: String = ""
var _music_tweens: Array[Tween] = [null, null]
var _silenced: bool = false  ## after stop_all() (quitting): no new sounds start
var _speaker: Button
var _speaker_icon: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # music and M keep working in the pause menu
	get_tree().auto_accept_quit = false  # closing the window goes through quit_game()
	for bus: String in ["Music", "SFX", "Voice"]:
		_make_bus(bus)
	for sound: String in all_sound_names():
		_sfx[sound] = load(SFX_DIR + sound + ".wav")
	for track: String in MUSIC_NAMES:
		_music[track] = load(MUSIC_DIR + track + ".wav")
	_pool = _make_players("SFX", POOL_SIZE)
	_voice_pool = _make_players("Voice", 3)
	_music_players = _make_players("Music", 2)
	for player: AudioStreamPlayer in _music_players:
		player.volume_db = SILENT_DB
	_make_speaker_button()
	load_settings()
	DimensionManager.dimension_changed.connect(_on_dimension_changed)


## Every effect name, including the babble syllables ("voice_chhotu_a" ... "voice_ira_u").
static func all_sound_names() -> Array[String]:
	var names: Array[String] = SFX_NAMES.duplicate()
	for who: String in BABBLE_VOICES:
		for vowel: String in VOWELS:
			names.append("voice_%s_%s" % [who, vowel])
	return names


## The sound as an AudioStream (for 3D players), or null if there is no such sound.
func stream(sound: String) -> AudioStream:
	return _sfx.get(sound) as AudioStream


func music_stream(track: String) -> AudioStream:
	return _music.get(track) as AudioStream


## Plays a sound effect once. Unknown names are reported, not crashed on.
func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if _silenced:
		return
	var sound_stream: AudioStream = stream(sound)
	if sound_stream == null:
		push_warning("Sound: no sound '%s'" % sound)
		return
	var player: AudioStreamPlayer = _pool[_next_player]
	_next_player = (_next_player + 1) % _pool.size()
	player.stream = sound_stream
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.play()


func play_step() -> void:
	play("step_%d" % randi_range(1, 3), randf_range(0.9, 1.12), -6.0)


## One gibberish syllable for `word`, in voice `babble` ("chhotu" or "ira"). The vowel comes from
## the word and the pitch wobbles with it, so the same word always "sounds" the same.
## Returns the sound name played ("" if none).
func play_syllable(babble: String, word: String, pitch: float = 1.0) -> String:
	if _silenced or not babble in BABBLE_VOICES:
		return ""
	var sound: String = "voice_%s_%s" % [babble, syllable_vowel(word)]
	var player: AudioStreamPlayer = _voice_pool[_next_voice]
	_next_voice = (_next_voice + 1) % _voice_pool.size()
	player.stream = stream(sound)
	player.pitch_scale = pitch * (0.9 + 0.2 * float(absi(hash(word.to_lower())) % 100) / 100.0)
	player.play()
	return sound


static func syllable_vowel(word: String) -> String:
	for letter: String in word.to_lower():
		if letter in VOWELS:
			return letter
		if letter == "y":
			return "i"
	return "a"


## Cross-fades to `track` (does nothing if it is already playing). "" fades the music out.
func play_music(track: String, fade_seconds: float = 2.0) -> void:
	if _silenced or track == _music_name:
		return
	_music_name = track
	var old: int = _music_current
	_fade(old, SILENT_DB, fade_seconds, true)
	if track.is_empty():
		return
	_music_current = 1 - old
	var player: AudioStreamPlayer = _music_players[_music_current]
	player.stream = music_stream(track)
	player.volume_db = SILENT_DB
	player.play()
	_fade(_music_current, 0.0, fade_seconds, false)


func current_music() -> String:
	return _music_name


# ---- settings ---------------------------------------------------------------------------------

func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply()


func set_voice_volume(value: float) -> void:
	voice_volume = clampf(value, 0.0, 1.0)
	_apply()


func set_read_aloud(on: bool) -> void:
	read_aloud = on
	_apply()


func set_muted(on: bool) -> void:
	muted = on
	_apply()


func toggle_mute() -> void:
	set_muted(not muted)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute") and not event.is_echo():
		toggle_mute()
		get_viewport().set_input_as_handled()


## Reads the settings file (missing file = keep the defaults) and applies it.
func load_settings() -> void:
	var config: ConfigFile = ConfigFile.new()
	if config.load(settings_path) == OK:
		music_volume = float(config.get_value("audio", "music", music_volume))
		sfx_volume = float(config.get_value("audio", "sfx", sfx_volume))
		voice_volume = float(config.get_value("audio", "voice_volume", voice_volume))
		read_aloud = bool(config.get_value("audio", "read_aloud", read_aloud))
		muted = bool(config.get_value("audio", "muted", muted))
	_apply(false)


func save_settings() -> Error:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.set_value("audio", "voice_volume", voice_volume)
	config.set_value("audio", "read_aloud", read_aloud)
	config.set_value("audio", "muted", muted)
	return config.save(settings_path)


func _apply(save: bool = true) -> void:
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)
	_set_bus_volume("Voice", voice_volume)
	AudioServer.set_bus_mute(0, muted)
	if save:
		save_settings()
	if _speaker_icon != null:
		_speaker_icon.queue_redraw()
		_speaker.tooltip_text = "Sound off (M)" if muted else "Sound on (M)"
	settings_changed.emit()


func _set_bus_volume(bus: String, value: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))
	AudioServer.set_bus_mute(index, value <= 0.001)


# ---- speaker button ---------------------------------------------------------------------------

## A small paper button in the bottom-right corner, on top of everything (also in menus).
func _make_speaker_button() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_speaker = Button.new()
	_speaker.focus_mode = Control.FOCUS_NONE
	_speaker.anchor_left = 1.0
	_speaker.anchor_top = 1.0
	_speaker.anchor_right = 1.0
	_speaker.anchor_bottom = 1.0
	_speaker.offset_left = -60.0
	_speaker.offset_top = -60.0
	_speaker.offset_right = -16.0
	_speaker.offset_bottom = -16.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(1, 0.98, 0.94)
	style.border_color = INK
	style.set_border_width_all(3)
	style.set_corner_radius_all(22)
	var hover: StyleBoxFlat = style.duplicate() as StyleBoxFlat
	hover.border_color = PURPLE
	hover.bg_color = Color(0.95, 0.91, 1.0)
	for state: String in ["normal", "focus", "disabled"]:
		_speaker.add_theme_stylebox_override(state, style)
	for state: String in ["hover", "pressed", "hover_pressed"]:
		_speaker.add_theme_stylebox_override(state, hover)
	_speaker.pressed.connect(toggle_mute)
	layer.add_child(_speaker)
	_speaker_icon = Control.new()
	_speaker_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speaker_icon.draw.connect(_draw_speaker)
	_speaker.add_child(_speaker_icon)


func speaker_button() -> Button:
	return _speaker


func _draw_speaker() -> void:
	var c: Vector2 = Vector2(22, 22)
	var body: PackedVector2Array = PackedVector2Array([
		c + Vector2(-10, -4), c + Vector2(-5, -4), c + Vector2(2, -10), c + Vector2(2, 10),
		c + Vector2(-5, 4), c + Vector2(-10, 4)])
	_speaker_icon.draw_colored_polygon(body, INK)
	if muted:
		_speaker_icon.draw_line(c + Vector2(6, -5), c + Vector2(14, 5), PURPLE, 3.0)
		_speaker_icon.draw_line(c + Vector2(14, -5), c + Vector2(6, 5), PURPLE, 3.0)
	else:
		_speaker_icon.draw_arc(c + Vector2(2, 0), 7, -0.9, 0.9, 8, PURPLE, 2.5)
		_speaker_icon.draw_arc(c + Vector2(2, 0), 12, -0.9, 0.9, 10, PURPLE, 2.5)


# ---- quitting ---------------------------------------------------------------------------------

## Stops every sound in the game (our players and every 3D player in the scene) and TTS, and
## keeps it quiet from then on. Only for quitting.
func stop_all() -> void:
	_silenced = true
	for player: AudioStreamPlayer in _pool + _voice_pool + _music_players:
		player.stop()
	for node: Node in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		(node as AudioStreamPlayer3D).stop()
	_music_name = ""
	Voice.stop()


## Use this instead of get_tree().quit(). Godot frees a stopped sound one frame later; quitting
## while sounds still play makes it report "ObjectDB instances leaked at exit".
func quit_game(exit_code: int = 0) -> void:
	stop_all()
	get_tree().paused = false
	for i: int in 15:  # the audio thread fades each stopped sound out, then lets go of it
		await get_tree().process_frame
	get_tree().quit(exit_code)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()  # the window's close button


# ---- helpers ----------------------------------------------------------------------------------

func _make_players(bus: String, count: int) -> Array[AudioStreamPlayer]:
	var players: Array[AudioStreamPlayer] = []
	for i: int in count:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		players.append(player)
	return players


func _make_bus(bus: String) -> void:
	if AudioServer.get_bus_index(bus) != -1:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, "Master")


func _fade(index: int, to_db: float, seconds: float, stop_after: bool) -> void:
	if _music_tweens[index] != null and _music_tweens[index].is_valid():
		_music_tweens[index].kill()
	var player: AudioStreamPlayer = _music_players[index]
	var tween: Tween = create_tween()
	tween.tween_property(player, "volume_db", to_db, seconds).set_trans(Tween.TRANS_SINE)
	if stop_after:
		tween.tween_callback(player.stop)
	_music_tweens[index] = tween


func _on_dimension_changed(_old_dim: DimensionSystem.Dim, _new_dim: DimensionSystem.Dim) -> void:
	play("fold", randf_range(0.95, 1.05))
