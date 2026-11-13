class_name SoundSystem
extends Node
## Autoload "Sound": sound effects, music and the volume settings.
##
## All sounds are made by tools/make_audio.py (no downloads). Effects play on the "SFX" bus from a
## small pool of players; music plays on the "Music" bus and cross-fades when a new track starts,
## so it fades smoothly from one scene into the next (this node lives across scene changes).
## Settings (music, effects, voice on/off, mute) are saved in user://settings.cfg. M mutes.

signal settings_changed

const SFX_DIR: String = "res://art/sfx/"
const MUSIC_DIR: String = "res://art/music/"
const SFX_NAMES: Array[String] = [
	"step_1", "step_2", "step_3", "jump", "long_jump", "land", "teleport", "fold", "yaad", "crack",
	"wormhole_hum", "gehra_hum", "blip", "vismriti_crackle", "nope", "click", "chapter_end", "rip",
]
const MUSIC_NAMES: Array[String] = ["room_night", "outside"]
const SETTINGS_PATH: String = "user://settings.cfg"
const POOL_SIZE: int = 10
const SILENT_DB: float = -50.0

var music_volume: float = 0.7  ## 0..1
var sfx_volume: float = 0.9  ## 0..1, also the spoken voices
var voice_on: bool = true  ## spoken dialogue (text-to-speech)
var muted: bool = false

var _sfx: Dictionary = {}  ## name -> AudioStream
var _music: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _music_players: Array[AudioStreamPlayer] = []
var _music_current: int = 0
var _music_name: String = ""
var _music_tweens: Array[Tween] = [null, null]
var _silenced: bool = false  ## after stop_all() (quitting): no new sounds start


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # music and M keep working in the pause menu
	get_tree().auto_accept_quit = false  # closing the window goes through quit_game()
	_make_bus("Music")
	_make_bus("SFX")
	for sound: String in SFX_NAMES:
		_sfx[sound] = load(SFX_DIR + sound + ".wav")
	for track: String in MUSIC_NAMES:
		_music[track] = load(MUSIC_DIR + track + ".wav")
	for i: int in POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		_pool.append(player)
	for i: int in 2:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = "Music"
		player.volume_db = SILENT_DB
		add_child(player)
		_music_players.append(player)
	load_settings()
	DimensionManager.dimension_changed.connect(_on_dimension_changed)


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


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply()


func set_voice_on(on: bool) -> void:
	voice_on = on
	_apply()


func toggle_mute() -> void:
	muted = not muted
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute") and not event.is_echo():
		toggle_mute()


# ---- settings file ----------------------------------------------------------------------------

func load_settings() -> void:
	var config: ConfigFile = ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		music_volume = float(config.get_value("audio", "music", music_volume))
		sfx_volume = float(config.get_value("audio", "sfx", sfx_volume))
		voice_on = bool(config.get_value("audio", "voice", voice_on))
		muted = bool(config.get_value("audio", "muted", muted))
	_apply(false)


func _apply(save: bool = true) -> void:
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)
	AudioServer.set_bus_mute(0, muted)
	if save:
		var config: ConfigFile = ConfigFile.new()
		config.set_value("audio", "music", music_volume)
		config.set_value("audio", "sfx", sfx_volume)
		config.set_value("audio", "voice", voice_on)
		config.set_value("audio", "muted", muted)
		config.save(SETTINGS_PATH)
	settings_changed.emit()


func _set_bus_volume(bus: String, value: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))
	AudioServer.set_bus_mute(index, value <= 0.001)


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


## Stops every sound in the game (our players and every 3D player in the scene) and TTS, and
## keeps it quiet from then on. Only for quitting.
func stop_all() -> void:
	_silenced = true
	for player: AudioStreamPlayer in _pool + _music_players:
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
