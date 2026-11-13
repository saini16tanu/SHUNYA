class_name VoiceSystem
extends Node
## Autoload "Voice": how characters talk (Settings > Voice style).
##   spoken    - the computer's text-to-speech voices (default). Indian-English (en-IN) voices are
##               preferred: a soft female en-IN voice for Ira; an en-IN voice pitched up and a bit
##               faster for Chhotu (cute and small). Names, pitch and speed: "voices" in
##               data/dialogue.json. Without TTS (headless, no voices) everyone falls back to babble.
##   gibberish - one tiny synthesized syllable per word (Sound.play_syllable), Animal Crossing style.
##   off       - silent text.
## Debug builds print the en-IN voices found at start. If a character has no en-IN voice,
## needs_india_voice_tip() is true and Settings shows how to install one.

var force_unavailable: bool = false  ## tests set this to check the fallback

var _available: bool = false
var _voice_ids: Dictionary = {}  ## speaker -> voice id
var _indian: Dictionary = {}  ## speaker -> true when their voice is en-IN
var india_voices: Array[String] = []  ## names of the en-IN voices on this computer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_available = _detect()
	if _available:
		_pick_voices()


func is_available() -> bool:
	return _available and not force_unavailable


## True when lines will be spoken by TTS (it works, voice style is "spoken", not muted).
func is_enabled() -> bool:
	return is_available() and Sound.voice_style == "spoken" and not Sound.muted and Sound.voice_volume > 0.001


## True when characters should babble: style "gibberish", or "spoken" without working TTS.
func babbles() -> bool:
	return Sound.voice_style == "gibberish" or (Sound.voice_style == "spoken" and not is_enabled())


## True when some character speaks without an Indian-English voice (Settings shows a tip).
func needs_india_voice_tip() -> bool:
	if not is_available():
		return false
	for speaker: String in DialogueData.speakers():
		if not _indian.get(speaker, false):
			return true
	return false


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
	if not babbles():
		return "off"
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


## For each speaker: an en-IN voice whose name is in its "india" list (or any en-IN voice when
## "any_india" is true), else the first English voice from its "prefer" list, else any English
## voice (a different one per speaker where possible).
func _pick_voices() -> void:
	var voices: Array[Dictionary] = DisplayServer.tts_get_voices()
	var english: Array[Dictionary] = []
	var indian: Array[Dictionary] = []
	for voice: Dictionary in voices:
		var language: String = str(voice.get("language", "")).replace("_", "-")
		if language.begins_with("en"):
			english.append(voice)
		if language.begins_with("en-IN"):
			indian.append(voice)
			india_voices.append(str(voice.get("name", "")))
	if OS.is_debug_build():
		print("Voice: English (India) voices on this computer: %s" % (", ".join(india_voices) if not india_voices.is_empty() else "none"))
	if english.is_empty():
		english = voices
	_voice_ids[""] = str(english[0].get("id", ""))
	var used: Array[String] = []
	for speaker: String in DialogueData.speakers():
		var settings: Dictionary = DialogueData.voice_settings(speaker)
		var chosen: String = _first_named(indian, settings.get("india", []))
		if chosen.is_empty() and bool(settings.get("any_india", false)) and not indian.is_empty():
			chosen = str(indian[0].get("id", ""))
		_indian[speaker] = not chosen.is_empty()
		if chosen.is_empty():
			chosen = _first_named(english, settings.get("prefer", []))
		if chosen.is_empty():
			for voice: Dictionary in english:
				if not str(voice.get("id", "")) in used:
					chosen = str(voice.get("id", ""))
					break
		if chosen.is_empty():
			chosen = _voice_ids[""]
		used.append(chosen)
		_voice_ids[speaker] = chosen
		if OS.is_debug_build():
			print("Voice: %s speaks with %s%s" % [speaker, chosen, " (Indian English)" if _indian[speaker] else ""])


static func _first_named(voices: Array[Dictionary], names: Array) -> String:
	for wanted: Variant in names:
		for voice: Dictionary in voices:
			if str(voice.get("name", "")).begins_with(str(wanted)):
				return str(voice.get("id", ""))
	return ""


## Small fixes so the English voice says the Hindi words a bit better.
static func _spoken_text(text: String) -> String:
	return text.replace("...", ",").replace("=", " is ")
