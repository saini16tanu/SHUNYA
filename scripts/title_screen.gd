class_name TitleScreen
extends Control
## Title screen: "SHUNYA" on a paper card, the line about remembering, and two paper buttons:
## Continue (only when there is a save: it opens the level you were in) and New Game (forgets the
## save and starts in Ira's room). Arrow keys + ENTER or the mouse choose.

const FIRST_SCENE: String = "res://scenes/levels/ghar_room.tscn"

var _time: float = 0.0
var _starting: bool = false

@onready var _card: Control = $Center/Rows/Card
@onready var _continue: Button = $Center/Rows/Buttons/Continue
@onready var _new_game: Button = $Center/Rows/Buttons/NewGame


func _ready() -> void:
	Sound.play_music("room_night")
	_card.scale = Vector2(0.9, 0.9)
	_card.modulate.a = 0.0
	var tween: Tween = create_tween().set_parallel()  # the card pops up like a pop-up book page
	tween.tween_property(_card, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_card, "modulate:a", 1.0, 0.4)
	_continue.visible = SaveGame.has_save()
	if _continue.visible:
		_continue.text = "Continue  (Chapter %d)" % maxi(SaveGame.chapter, 1)
	_continue.pressed.connect(continue_game)
	_new_game.pressed.connect(new_game)
	(_continue if _continue.visible else _new_game).grab_focus.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	_card.pivot_offset = _card.size * 0.5  # grow from the middle (size is known after layout)


func continue_game() -> void:
	if _starting or not SaveGame.has_save():
		return
	_start(SaveGame.scene)


func new_game() -> void:
	if _starting:
		return
	SaveGame.new_game()
	Story.reset()
	_start(FIRST_SCENE)


func _start(path: String) -> void:
	_starting = true
	Sound.play("click")
	get_tree().change_scene_to_file.call_deferred(path)


## Any key, click or gamepad button that should count as "go on" on a card (not M, TAB, ESC, F3).
static func is_start_event(event: InputEvent) -> bool:
	if event.is_echo():
		return false
	for own_job: String in ["mute", "diary", "pause", "toggle_fps"]:
		if event.is_action(own_job):
			return false
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		return event.is_pressed()
	return false
