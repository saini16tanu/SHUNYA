class_name TitleScreen
extends Control
## Title screen: "SHUNYA" on a paper card, the line about remembering, and "press any key".
## Any key, mouse click or gamepad button opens Ira's room (a new game: the Diary starts empty).
## M, TAB, ESC and F3 keep their own jobs, and a click on the speaker button only mutes.

const FIRST_SCENE: String = "res://scenes/levels/ghar_room.tscn"
const IGNORE_INPUT_SECONDS: float = 0.4  ## so a key still held from launching doesn't skip the title

var _time: float = 0.0
var _starting: bool = false

@onready var _press: Label = $Center/Rows/Press
@onready var _card: Control = $Center/Rows/Card


func _ready() -> void:
	Sound.play_music("room_night")
	_card.scale = Vector2(0.9, 0.9)
	_card.modulate.a = 0.0
	var tween: Tween = create_tween().set_parallel()  # the card pops up like a pop-up book page
	tween.tween_property(_card, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_card, "modulate:a", 1.0, 0.4)


func _process(delta: float) -> void:
	_time += delta
	_card.pivot_offset = _card.size * 0.5  # grow from the middle (size is known after layout)
	_press.modulate.a = 0.45 + 0.55 * (0.5 + 0.5 * sin(_time * 3.0))


func _unhandled_input(event: InputEvent) -> void:
	if _starting or _time < IGNORE_INPUT_SECONDS or not is_start_event(event):
		return
	_starting = true
	get_viewport().set_input_as_handled()
	Story.reset()
	get_tree().change_scene_to_file.call_deferred(FIRST_SCENE)


static func is_start_event(event: InputEvent) -> bool:
	if event.is_echo():
		return false
	for own_job: String in ["mute", "diary", "pause", "toggle_fps"]:
		if event.is_action(own_job):
			return false
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		return event.is_pressed()
	return false
