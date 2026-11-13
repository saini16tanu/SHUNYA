class_name VoiceSystem
extends Node
## Autoload "Voice": how characters "talk".
##
## By default they babble: one tiny synthesized syllable per word (Sound.play_syllable), like
## Animal Crossing - Chhotu high and bubbly, Ira softer and lower ("babble" in data/dialogue.json).
## With Settings > "Read lines aloud" on, lines are spoken by the computer's text-to-speech voices
## instead (macOS voices, nothing downloaded; "prefer"/"pitch"/"rate" in the same file). If TTS is
## missing (headless, no voices) speak() returns false and everyone babbles.

var force_unavailable: bool = false  ## tests set this to check the fallback

var _available: bool = false
var _voice_ids: Dictionary = {}  ## speaker -> voice id


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_available = _detect()
	if _available:
		_pick_voices()


func is_available() -> bool:
	return _available and not force_unavailable


## True when lines will be read aloud by TTS (it works, the player turned it on, not muted).
func is_enabled() -> bool:
	return is_available() and Sound.read_aloud and not Sound.muted and Sound.voice_volume > 0.001


## Which babble syllables a speaker uses ("chhotu" / "ira"), from data/dialogue.json.
static func babble_of(speaker: String) -> String:
	return str(DialogueData.voice_settings(speaker).get("babble", speaker.to_lower()))


## The data file's babble pitch times the player's pitch setting for that character.
static func babble_pitch(speaker: String) -> float:
	return float(DialogueData.voice_settings(speaker).get("babble_pitch", 1.0)) * Sound.pitch_of(speaker)


## A whole line on its own (no dialogue box, e.g. a memory flash): read aloud, or babbled word by
## word. Returns "voice" or "babble".
func say(speaker: String, text: String) -> String:
	if speak(speaker, text):
		return "voice"
	var words: PackedStringArray = text.split(" ", false)
	for i: int in words.size():
		if i > 0:
			await get_tree().create_timer(0.13).timeout
		Sound.play_syllable(babble_of(speaker), words[i], babble_pitch(speaker))
	return "babble"


## Speaks `text` as `speaker`, cutting off any line still being spoken. False = not spoken.
func speak(speaker: String, text: String) -> bool:
	if not is_enabled():
		return false
	var settings: Dictionary = DialogueData.voice_settings(speaker)
	var voice_id: String = str(_voice_ids.get(speaker, _voice_ids.get("", "")))
	if voice_id.is_empty():
		return false
	DisplayServer.tts_speak(_spoken_text(text), voice_id, int(Sound.voice_volume * 100.0),
		clampf(float(settings.get("pitch", 1.0)) * Sound.pitch_of(speaker), 0.0, 2.0), float(settings.get("rate", 1.0)), 0, true)
	return true


func stop() -> void:
	if is_available():
		DisplayServer.tts_stop()


func is_speaking() -> bool:
	return is_available() and DisplayServer.tts_is_speaking()


func voice_name(speaker: String) -> String:
	return str(_voice_ids.get(speaker, ""))


## TTS needs the project setting audio/general/text_to_speech and a display server with voices.
func _detect() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return false
	return not DisplayServer.tts_get_voices().is_empty()


## For each speaker, the first voice from its "prefer" list that this computer has; otherwise any
## English voice (a different one per speaker where possible).
func _pick_voices() -> void:
	var voices: Array[Dictionary] = DisplayServer.tts_get_voices()
	var english: Array[Dictionary] = []
	for voice: Dictionary in voices:
		if str(voice.get("language", "")).begins_with("en"):
			english.append(voice)
	if english.is_empty():
		english = voices
	_voice_ids[""] = str(english[0].get("id", ""))
	var used: Array[String] = []
	for speaker: String in DialogueData.speakers():
		var wanted: Array = DialogueData.voice_settings(speaker).get("prefer", [])
		var chosen: String = ""
		for wanted_name: Variant in wanted:
			for voice: Dictionary in english:
				if str(voice.get("name", "")).begins_with(str(wanted_name)):
					chosen = str(voice.get("id", ""))
					break
			if not chosen.is_empty():
				break
		if chosen.is_empty():
			for voice: Dictionary in english:
				if not str(voice.get("id", "")) in used:
					chosen = str(voice.get("id", ""))
					break
		if chosen.is_empty():
			chosen = _voice_ids[""]
		used.append(chosen)
		_voice_ids[speaker] = chosen


## Small fixes so the English voice says the Hindi words a bit better.
static func _spoken_text(text: String) -> String:
	return text.replace("...", ",").replace("=", " is ")
