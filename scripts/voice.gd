class_name VoiceSystem
extends Node
## Autoload "Voice": how characters talk (Settings > Voice style: Spoken / Chirps / Off).
##
## "spoken", for each line, in this order:
##   1. a RECORDED file: res://voice/<speaker>/<line_id>.wav (speaker folder "ira", "chhotu",
##      "champion_ira"). See voice/README.md for every line_id and how to record.
##   2. a good computer voice: only "(Premium)" or "(Enhanced)" English voices count (for Ira: an
##      en-IN female one first, else Zoe / Ava ...; settings in "voices" in data/dialogue.json).
##      Standard compact voices (Samantha, Rishi, Karen, ...) are BANNED: they hurt the ears.
##      Chhotu never uses a computer voice ("tts": false): he always chirps.
##   3. otherwise CUTE CHIRPS: one soft synthesized chirp per word (Sound.play_syllable).
## "chirps" = always chirps. "off" = silent text (subtitles only).
## The voice list is read again at every game start (and when Settings opens), so a voice installed
## later (e.g. "Zoe (Premium)") is used by itself.

const RECORDED_ROOT: String = "res://voice/"
const BANNED_NAMES: Array[String] = ["Samantha", "Rishi", "Karen", "Daniel", "Moira", "Tessa", "Fred", "Albert", "Alex", "Victoria"]
const TEST_LINE: Dictionary = {"id": "voice_test", "speaker": "Ira", "text": "Hi! I am Ira. Shall we go find some memories?"}

var force_unavailable: bool = false  ## tests set this to check the fallback
## Where recorded lines live. Tests point it at a scratch folder.
var recorded_root: String = RECORDED_ROOT

var _available: bool = false
var _voice_ids: Dictionary = {}  ## speaker -> voice id ("" = no good voice: chirps)
var _voice_names: Dictionary = {}  ## speaker -> voice name, for Settings
var _player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.bus = "Voice"
	add_child(_player)
	refresh()


## Reads the computer's voice list again and picks a voice for each speaker.
func refresh() -> void:
	_available = _detect()
	_voice_ids.clear()
	_voice_names.clear()
	if _available:
		_pick_voices(DisplayServer.tts_get_voices())


func is_available() -> bool:
	return _available and not force_unavailable


## True when voices can be heard at all (style "spoken", not muted, voice volume up).
func _can_speak() -> bool:
	return Sound.voice_style == "spoken" and not Sound.muted and Sound.voice_volume > 0.001


## True when `speaker` has a good (Premium/Enhanced) computer voice to read lines with.
func has_good_voice(speaker: String) -> bool:
	return is_available() and not str(_voice_ids.get(speaker, "")).is_empty()


## True when lines of `speaker` are read by a computer voice right now.
func is_enabled(speaker: String = "Ira") -> bool:
	return _can_speak() and has_good_voice(speaker)


## True when characters should chirp (unless a line has a recording or a good voice).
func babbles() -> bool:
	return Sound.voice_style != "off"


## Settings shows how to install a better voice when Ira has none.
func needs_voice_tip() -> bool:
	return Sound.voice_style == "spoken" and not has_good_voice("Ira")


## Which chirp bank a speaker uses ("chhotu" / "ira"), from data/dialogue.json.
static func babble_of(speaker: String) -> String:
	return str(DialogueData.voice_settings(speaker).get("babble", speaker.to_lower()))


## The data file's chirp pitch times the player's pitch setting for that character.
static func babble_pitch(speaker: String) -> float:
	return float(DialogueData.voice_settings(speaker).get("babble_pitch", 1.0)) * Sound.pitch_of(speaker)


## Folder name for a speaker's recordings: "Champion Ira" -> "champion_ira".
static func folder_of(speaker: String) -> String:
	return speaker.to_lower().replace(" ", "_")


## The recorded file for this line, or null.
func recorded(speaker: String, line_id: String) -> AudioStream:
	if line_id.is_empty():
		return null
	var path: String = "%s%s/%s.wav" % [recorded_root, folder_of(speaker), line_id]
	if path.begins_with("res://"):
		return load(path) as AudioStream if ResourceLoader.exists(path) else null
	if FileAccess.file_exists(path):
		return AudioStreamWAV.load_from_file(path)
	return null


## How this line would be voiced: "recorded", "voice" (good computer voice), "chirps" or "off".
func mode_for(speaker: String, line_id: String) -> String:
	if Sound.voice_style == "off" or Sound.muted:
		return "off"
	if Sound.voice_style == "spoken":
		if recorded(speaker, line_id) != null:
			return "recorded"
		if is_enabled(speaker):
			return "voice"
	return "chirps"


## Speaks one line as `speaker` (a recording or a good computer voice), cutting off any line still
## playing. Returns "recorded", "voice", or "" when it was not spoken (the caller chirps instead).
func speak(speaker: String, text: String, line_id: String = "") -> String:
	stop()
	match mode_for(speaker, line_id):
		"recorded":
			_player.stream = recorded(speaker, line_id)
			_player.play()
			return "recorded"
		"voice":
			var settings: Dictionary = DialogueData.voice_settings(speaker)
			DisplayServer.tts_speak(_spoken_text(text), str(_voice_ids[speaker]), int(Sound.voice_volume * 100.0),
				clampf(float(settings.get("pitch", 1.0)) * Sound.pitch_of(speaker), 0.0, 2.0), float(settings.get("rate", 1.0)), 0, true)
			return "voice"
	return ""


## A whole line on its own (no dialogue box: a memory flash, the Settings voice test): spoken, or
## chirped word by word. Returns "recorded", "voice", "chirps" or "off".
func say(speaker: String, text: String, line_id: String = "") -> String:
	var spoken: String = speak(speaker, text, line_id)
	if not spoken.is_empty():
		return spoken
	if not babbles() or Sound.muted:
		return "off"
	_chirp_words(speaker, text)
	return "chirps"


func _chirp_words(speaker: String, text: String) -> void:
	var words: PackedStringArray = text.split(" ", false)
	for i: int in words.size():
		if i > 0:
			await get_tree().create_timer(0.13).timeout
		Sound.play_syllable(babble_of(speaker), words[i], babble_pitch(speaker))


## Settings > "Voice test": Ira says a sample line in the current style.
func test_voice() -> String:
	return say(str(TEST_LINE["speaker"]), str(TEST_LINE["text"]), str(TEST_LINE["id"]))


func stop() -> void:
	if _player != null and _player.playing:
		_player.stop()
	if is_available():
		DisplayServer.tts_stop()


func is_speaking() -> bool:
	return (_player != null and _player.playing) or (is_available() and DisplayServer.tts_is_speaking())


## The chosen computer voice's name for `speaker`, or "" (chirps).
func voice_name(speaker: String) -> String:
	return str(_voice_names.get(speaker, ""))


## TTS needs the project setting audio/general/text_to_speech and a display server with voices.
func _detect() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return false
	return not DisplayServer.tts_get_voices().is_empty()


func _pick_voices(voices: Array[Dictionary]) -> void:
	var good: Array[String] = []
	for voice: Dictionary in voices:
		if is_good_voice(voice):
			good.append(str(voice.get("name", "")))
	if OS.is_debug_build():
		print("Voice: Premium/Enhanced English voices: %s" % (", ".join(good) if not good.is_empty() else "none (characters chirp)"))
	for speaker: String in DialogueData.speakers():
		var chosen: Dictionary = choose_voice(voices, DialogueData.voice_settings(speaker))
		_voice_ids[speaker] = str(chosen.get("id", ""))
		_voice_names[speaker] = str(chosen.get("name", ""))
		if OS.is_debug_build():
			print("Voice: %s -> %s" % [speaker, _voice_names[speaker] if not _voice_names[speaker].is_empty() else "chirps"])


## True for an English "(Premium)" / "(Enhanced)" voice that is not on the banned list. macOS names
## the quality in the voice id ("com.apple.voice.premium.en-US.Zoe") or the name ("Zoe (Premium)").
static func is_good_voice(voice: Dictionary) -> bool:
	var language: String = str(voice.get("language", "")).replace("_", "-")
	if not language.begins_with("en"):
		return false
	var title: String = str(voice.get("name", ""))
	for banned: String in BANNED_NAMES:
		if title.begins_with(banned):
			return false
	var label: String = (title + " " + str(voice.get("id", ""))).to_lower()
	return label.contains("premium") or label.contains("enhanced")


## The best voice for one speaker's settings, or {} (= chirps). Only good voices count:
## 1. an en-IN voice named in "india", 2. a voice named in "prefer" (in that order).
## "tts": false (Chhotu) never gets a computer voice.
static func choose_voice(voices: Array[Dictionary], settings: Dictionary) -> Dictionary:
	if not bool(settings.get("tts", true)):
		return {}
	var good: Array[Dictionary] = []
	for voice: Dictionary in voices:
		if is_good_voice(voice):
			good.append(voice)
	for wanted: Variant in settings.get("india", []):
		for voice: Dictionary in good:
			if str(voice.get("language", "")).replace("_", "-").begins_with("en-IN") and str(voice.get("name", "")).begins_with(str(wanted)):
				return voice
	for wanted: Variant in settings.get("prefer", []):
		for voice: Dictionary in good:
			if str(voice.get("name", "")).begins_with(str(wanted)):
				return voice
	return {}


## Small fixes so the English voice says the Hindi words a bit better.
static func _spoken_text(text: String) -> String:
	return text.replace("...", ",").replace("=", " is ")
