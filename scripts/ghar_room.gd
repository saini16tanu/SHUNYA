extends Node3D
## Level "Ghar Room": Ira's room at night, where the story begins.
##
## 1. Opening scene: Ira wishes she were someone else, the mirror cracks, Chhotu falls out, they
##    talk, he joins her and gives her Tez-Keeda (teleport). ENTER = next line, hold ENTER = skip.
## 2. Tutorial hints: move -> jump on the bed -> teleport -> walk into the mirror.
## 3. The mirror is a wormhole from the end of the opening; walking in loads the outdoor level.
## The words all come from data/dialogue.json.

signal opening_finished

enum Step { OPENING, MOVE, JUMP, TELEPORT, PORTAL }

const OUTDOOR_LEVEL: String = "res://scenes/levels/ghar.tscn"
const SKIP_HOLD_SECONDS: float = 0.8
const MOVE_HINT_DISTANCE: float = 1.5
const BED_TOP_Y: float = 0.45  ## standing higher than this on the bed = the jump hint is done

var step: Step = Step.OPENING
## Loads a level by path. Tests swap it for one that only records the path.
var change_scene: Callable = _change_scene
var _skip_hold: float = 0.0
var _tweens: Array[Tween] = []
var _start_position: Vector3 = Vector3.ZERO
var _has_teleported: bool = false
var _leaving: bool = false

@onready var _ira: Ira = $Ira
@onready var _chhotu: Chhotu = $Chhotu
@onready var _mirror: Mirror = $Mirror
@onready var _hud: Hud = $Hud
@onready var _dialogue: DialogueBox = $DialogueBox


func _ready() -> void:
	DimensionManager.reset()
	_hud.ira = _ira
	_hud.show_yaadein(false)
	_mirror.ira_entered.connect(_on_portal_entered)
	_ira.teleported.connect(_on_ira_teleported)
	_ira.controls_locked = true
	_chhotu.visible = false
	if DevTools.has_flag("auto-dialogue"):
		_dialogue.auto_advance_seconds = 0.8
	if DevTools.has_flag("skip-opening"):
		skip_opening()
	else:
		_play_opening()


func is_opening() -> bool:
	return step == Step.OPENING


# ---- opening scene ----------------------------------------------------------------------------

## Each beat waits, then checks `step`: once the scene is skipped, the rest of it does nothing.
func _play_opening() -> void:
	_hud.show_hint(DialogueData.hint("skip"))
	await _wait(0.8)
	if not is_opening():
		return
	await _say("opening_wish")
	if not is_opening():
		return
	_mirror.crack()
	await _wait(1.1)
	if not is_opening():
		return
	_drop_chhotu()
	await _wait(3.2)
	if not is_opening():
		return
	await _say("opening_chhotu")
	if not is_opening():
		return
	_chhotu.join(_ira)
	await _wait(0.9)
	if not is_opening():
		return
	_dialogue.start(DialogueData.conversation("opening_gift"))
	_ira.unlock_teleport()  # "Hold still, didi!" - the gift comes with the first line
	await _dialogue.finished
	if not is_opening():
		return
	_finish_opening()


## ENTER held for a moment (or a test, or `--skip-opening`): jump to the end of the opening.
func skip_opening() -> void:
	if not is_opening():
		return
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_dialogue.stop()
	_mirror.crack(false)
	_chhotu.visible = true
	_chhotu.join(_ira)
	_ira.unlock_teleport()
	_finish_opening()


func _finish_opening() -> void:
	step = Step.MOVE
	_ira.controls_locked = false
	_start_position = _ira.global_position
	_mirror.open_portal()
	_show_step_hint()
	opening_finished.emit()


func _say(conversation_id: String) -> void:
	_dialogue.start(DialogueData.conversation(conversation_id))
	await _dialogue.finished


## A timer owned by the room, so a freed room never wakes a half-finished scene.
func _wait(seconds: float) -> void:
	var timer: Timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = seconds
	add_child(timer)
	timer.start()
	await timer.timeout
	timer.queue_free()


## Chhotu tumbles out of the crack, bounces twice on the floor and looks around.
func _drop_chhotu() -> void:
	var from: Vector3 = _chhotu.global_position
	var floor_y: float = 0.15
	_chhotu.free_position = from
	_chhotu.look_yaw = 0.0
	_chhotu.visible = true
	var fall: Tween = _new_tween()
	fall.tween_method(_set_chhotu_y, from.y, floor_y, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for bounce: float in [0.55, 0.2]:
		var time: float = 0.22 if bounce > 0.3 else 0.14
		fall.tween_method(_set_chhotu_y, floor_y, floor_y + bounce, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fall.tween_method(_set_chhotu_y, floor_y + bounce, floor_y, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var forward: Tween = _new_tween()  # out of the mirror, toward Ira
	forward.tween_method(_set_chhotu_z, from.z, from.z + 1.3, 1.27).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var look: Tween = _new_tween()  # "where am I?"
	look.tween_interval(1.4)
	look.tween_property(_chhotu, "look_yaw", -1.3, 0.35).set_trans(Tween.TRANS_SINE)
	look.tween_interval(0.35)
	look.tween_property(_chhotu, "look_yaw", 1.3, 0.5).set_trans(Tween.TRANS_SINE)
	look.tween_interval(0.35)
	look.tween_property(_chhotu, "look_yaw", -0.2, 0.3).set_trans(Tween.TRANS_SINE)  # ...at Ira


func _set_chhotu_y(y: float) -> void:
	_chhotu.free_position.y = y


func _set_chhotu_z(z: float) -> void:
	_chhotu.free_position.z = z


func _new_tween() -> Tween:
	var tween: Tween = create_tween()
	_tweens.append(tween)
	return tween


# ---- tutorial + portal ------------------------------------------------------------------------

func _process(delta: float) -> void:
	if is_opening():
		_skip_hold = _skip_hold + delta if Input.is_action_pressed("advance") else 0.0
		if _skip_hold >= SKIP_HOLD_SECONDS:
			skip_opening()
		return
	match step:
		Step.MOVE:
			if _ira.global_position.distance_to(_start_position) > MOVE_HINT_DISTANCE:
				_set_step(Step.JUMP)
		Step.JUMP:
			if _ira.is_on_floor() and _ira.global_position.y > BED_TOP_Y:
				_set_step(Step.TELEPORT)
		Step.TELEPORT:
			if _has_teleported:
				_set_step(Step.PORTAL)


func _set_step(new_step: Step) -> void:
	step = new_step
	_show_step_hint()


func _show_step_hint() -> void:
	var ids: Dictionary = {Step.MOVE: "move", Step.JUMP: "jump", Step.TELEPORT: "teleport", Step.PORTAL: "portal"}
	_hud.show_hint(DialogueData.hint(str(ids.get(step, ""))))


func _unhandled_input(event: InputEvent) -> void:
	if not is_opening() and event.is_action_pressed("dimension"):
		DimensionManager.toggle_flat()


func _on_ira_teleported(_from: Vector3, _to: Vector3) -> void:
	_has_teleported = true


func _on_portal_entered() -> void:
	if _leaving:
		return
	_leaving = true
	change_scene.call(OUTDOOR_LEVEL)


func _change_scene(path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(path)
