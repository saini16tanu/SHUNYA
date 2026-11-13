class_name DialogueBox
extends CanvasLayer
## Paper dialogue box at the bottom of the screen: speaker name + text that types out letter by
## letter. ENTER (action "advance") first finishes the line, then goes to the next one.
## Each line is also spoken (autoload Voice, text-to-speech). Without a voice - no TTS, or voices
## switched off - the typing makes little blips instead, pitched per speaker.
##
##     dialogue_box.start(DialogueData.conversation("opening_wish"))
##     await dialogue_box.finished

signal line_started(index: int)
signal finished

@export var letters_per_second: float = 45.0
## 0 = wait for ENTER. Above 0, a fully typed line moves on by itself after this many seconds
## (used by the dev helper `--auto-dialogue`).
@export var auto_advance_seconds: float = 0.0

var lines: Array[Dictionary] = []
var index: int = -1
var _shown: float = 0.0  ## letters typed so far (fractional, grows with time)
var _waited: float = 0.0
var _time: float = 0.0
var _spoken: bool = false  ## this line is being spoken by TTS (so no blips)
var _blip_wait: float = 0.0
var _blip_pitch: float = 1.0

@onready var _panel: Control = $Panel
@onready var _name: Label = $Panel/Margin/Rows/Name
@onready var _text: Label = $Panel/Margin/Rows/Text
@onready var _more: Label = $Panel/More


func _ready() -> void:
	_panel.visible = false


func start(new_lines: Array[Dictionary]) -> void:
	lines = new_lines
	index = -1
	_panel.visible = true
	_next_line()


func is_active() -> bool:
	return index >= 0 and index < lines.size()


func is_typing() -> bool:
	return is_active() and _text.visible_characters >= 0 and _text.visible_characters < _text.text.length()


func current_line() -> Dictionary:
	return lines[index] if is_active() else {}


## ENTER: finish typing the line, or go to the next line, or close after the last one.
func advance() -> void:
	if not is_active():
		return
	if is_typing():
		_shown = _text.text.length()
		_text.visible_characters = -1
		return
	_next_line()


## Close at once (a skipped scene). Still emits `finished`, so anyone waiting carries on.
func stop() -> void:
	if not is_active():
		return
	index = lines.size()
	_close()


## "voice" when the current line is spoken by TTS, "blips" when it falls back to typing blips.
func voice_mode() -> String:
	return "voice" if _spoken else "blips"


func _next_line() -> void:
	index += 1
	if index >= lines.size():
		_close()
		return
	var line: Dictionary = lines[index]
	_name.text = str(line.get("speaker", ""))
	_name.add_theme_color_override("font_color", DialogueData.speaker_color(_name.text))
	_text.text = str(line.get("text", ""))
	_text.visible_characters = 0
	_shown = 0.0
	_waited = 0.0
	_blip_pitch = float(DialogueData.voice_settings(_name.text).get("blip", 1.0))
	_spoken = Voice.speak(_name.text, _text.text)
	line_started.emit(index)


func _close() -> void:
	_panel.visible = false
	if _spoken:
		Voice.stop()
	_spoken = false
	finished.emit()


func _process(delta: float) -> void:
	if not is_active():
		return
	_time += delta
	if is_typing():
		var before: int = _text.visible_characters
		_shown += letters_per_second * delta
		_text.visible_characters = mini(floori(_shown), _text.text.length())
		_blip(before, delta)
		if _text.visible_characters >= _text.text.length():
			_text.visible_characters = -1  # -1 = all letters
	elif auto_advance_seconds > 0.0 and not (_spoken and Voice.is_speaking()):
		_waited += delta
		if _waited >= auto_advance_seconds:
			_next_line()
			return
	_more.visible = not is_typing()
	_more.modulate.a = 0.55 + 0.45 * sin(_time * 5.0)


## Fallback voice: a short blip every few letters (not on spaces), pitched per speaker.
func _blip(before: int, delta: float) -> void:
	_blip_wait -= delta
	if _spoken or _blip_wait > 0.0 or _text.visible_characters <= before:
		return
	var letter: String = _text.text.substr(_text.visible_characters - 1, 1)
	if letter == " " or letter == "." or letter == ",":
		return
	Sound.play("blip", _blip_pitch * randf_range(0.94, 1.06), -10.0)
	_blip_wait = 0.065


func _unhandled_input(event: InputEvent) -> void:
	if is_active() and event.is_action_pressed("advance") and not event.is_echo():
		advance()
		get_viewport().set_input_as_handled()
