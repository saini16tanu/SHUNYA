class_name DialogueBox
extends CanvasLayer
## Paper dialogue box at the bottom of the screen: speaker name + text that types out letter by
## letter. ENTER (action "advance") or the NEXT button first finishes the line, then goes to the
## next one; BACKSPACE or BACK shows the line before again. "line 2/3" shows where you are.
## Each line is voiced by autoload Voice: a recorded file, a good (Premium/Enhanced) computer
## voice, or else one soft chirp per word as the text types (Chhotu high and squeaky, Ira warmer).
## The text is always shown (subtitles). Every line shown is written into the Diary (Story).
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
var _spoken: String = ""  ## "recorded" / "voice" while this line is spoken (then no chirps)
var _babble: String = ""
var _babble_pitch: float = 1.0
var syllables_played: int = 0  ## babble syllables for the current line (tests read it)
var _furthest: int = -1  ## the furthest line shown so far (only new lines go into the Diary)

@onready var _panel: Control = $Panel
@onready var _name: Label = $Panel/Margin/Rows/Name
@onready var _text: Label = $Panel/Margin/Rows/Text
@onready var _count: Label = $Panel/Buttons/Count
@onready var _back: Button = $Panel/Buttons/Back
@onready var _next: Button = $Panel/Buttons/Next


func _ready() -> void:
	_panel.visible = false
	_back.pressed.connect(back)
	_next.pressed.connect(advance)


func start(new_lines: Array[Dictionary]) -> void:
	lines = new_lines
	index = -1
	_furthest = -1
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


## BACKSPACE / BACK: show the previous line again (fully typed, spoken again).
func back() -> void:
	if not is_active() or index == 0:
		return
	index -= 1
	_show_line(false)


## Close at once (a skipped scene). Still emits `finished`, so anyone waiting carries on.
func stop() -> void:
	if not is_active():
		return
	index = lines.size()
	_close()


## "recorded" / "voice" when the current line is spoken, "chirps" when it chirps word by word, "off".
func voice_mode() -> String:
	if not _spoken.is_empty():
		return _spoken
	return "chirps" if Voice.babbles() and not Sound.muted else "off"


func _next_line() -> void:
	index += 1
	if index >= lines.size():
		_close()
		return
	_show_line(true)


## Shows lines[index]: typed letter by letter (`typed`) or all at once (going back).
func _show_line(typed: bool) -> void:
	var line: Dictionary = lines[index]
	_name.text = str(line.get("speaker", ""))
	_name.add_theme_color_override("font_color", DialogueData.speaker_color(_name.text))
	_text.text = str(line.get("text", ""))
	_text.visible_characters = 0 if typed else -1
	_shown = 0.0 if typed else float(str(line.get("text", "")).length())
	_waited = 0.0
	_babble = Voice.babble_of(_name.text)
	_babble_pitch = Voice.babble_pitch(_name.text)
	syllables_played = 0
	_spoken = Voice.speak(_name.text, _text.text, str(line.get("id", "")))
	if index > _furthest:
		_furthest = index
		Story.hear(_name.text, _text.text)
		line_started.emit(index)
	_count.text = "line %d/%d" % [index + 1, lines.size()]
	_back.disabled = index == 0
	_next.text = "NEXT >" if index < lines.size() - 1 else "DONE >"


func _close() -> void:
	_panel.visible = false
	if not _spoken.is_empty():
		Voice.stop()
	_spoken = ""
	finished.emit()


func _process(delta: float) -> void:
	if not is_active():
		return
	_time += delta
	if is_typing():
		var before: int = _text.visible_characters
		_shown += letters_per_second * delta
		_text.visible_characters = mini(floori(_shown), _text.text.length())
		_babble_words(before)
		if _text.visible_characters >= _text.text.length():
			_text.visible_characters = -1  # -1 = all letters
	elif auto_advance_seconds > 0.0 and not (not _spoken.is_empty() and Voice.is_speaking()):
		_waited += delta
		if _waited >= auto_advance_seconds:
			_next_line()
			return
	_next.modulate.a = 1.0 if is_typing() else 0.75 + 0.25 * sin(_time * 5.0)


## Babble: when the typing reaches the first letter of a word, that word "says" one syllable.
func _babble_words(before: int) -> void:
	if not _spoken.is_empty() or not Voice.babbles():
		return
	var text: String = _text.text
	for i: int in range(maxi(before, 0), mini(_text.visible_characters, text.length())):
		var starts_word: bool = text[i] != " " and (i == 0 or text[i - 1] == " ")
		if starts_word:
			var end: int = text.find(" ", i)
			Sound.play_syllable(_babble, text.substr(i, (end if end >= 0 else text.length()) - i), _babble_pitch)
			syllables_played += 1


func _unhandled_input(event: InputEvent) -> void:
	if not is_active() or event.is_echo():
		return
	if event.is_action_pressed("advance"):
		advance()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("dialogue_back"):
		back()
		get_viewport().set_input_as_handled()
