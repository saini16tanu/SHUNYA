extends Node3D
## Level "Ghar Room": Ira's room at night, where the story begins.
##
## 1. Opening scene: Ira wishes she were someone else, the mirror cracks, Chhotu falls out, they
##    talk, he joins her and gives her Tez-Keeda. Then Vismriti tears a strip out of the floor.
##    ENTER = next line, hold ENTER = skip.
## 2. Teach by doing: walk -> Tez-Keeda (X) across the torn gap -> jump on the bed.
## 3. Then the mirror becomes a wormhole; walking in loads the outdoor level.
## Every word comes from data/dialogue.json. Music: the calm night theme.

signal opening_finished

enum Step { OPENING, MOVE, TELEPORT, JUMP, PORTAL }

const OUTDOOR_LEVEL: String = "res://scenes/levels/ghar.tscn"
const SKIP_HOLD_SECONDS: float = 0.8
const MOVE_HINT_DISTANCE: float = 1.0
const BED_TOP_Y: float = 0.45  ## standing higher than this (on the bed) = the jump step is done
const GAP_FAR_Z: float = 0.0  ## the torn gap runs from z = 0 to z = 2.2

var step: Step = Step.OPENING
## Loads a level by path. Tests swap it for one that only records the path.
var change_scene: Callable = _change_scene
var _skip_hold: float = 0.0
var _tweens: Array[Tween] = []
var _start_position: Vector3 = Vector3.ZERO
var _has_teleported: bool = false
var _torn: bool = false
var _gap_edges: Array[VismritiEdge] = []
var _leaving: bool = false

@onready var _ira: Ira = $Ira
@onready var _chhotu: Chhotu = $Chhotu
@onready var _mirror: Mirror = $Mirror
@onready var _hud: Hud = $Hud
@onready var _dialogue: DialogueBox = $DialogueBox
@onready var _torn_page: PaperBlock = $Book/TornPage


func _ready() -> void:
	DimensionManager.reset()
	Sound.play_music("room_night")
	SaveGame.reach("res://scenes/levels/ghar_room.tscn", 1)
	_hud.ira = _ira
	_hud.show_yaadein(false)
	_mirror.ira_entered.connect(_on_portal_entered)
	_ira.teleported.connect(_on_ira_teleported)
	_ira.controls_locked = true
	_chhotu.visible = false
	if DevTools.has_flag("auto-dialogue"):
		_dialogue.auto_advance_seconds = 0.8
	if DevTools.has_flag("skip-opening") or DevTools.has_flag("skip-tutorial"):
		skip_opening()
		if DevTools.has_flag("skip-tutorial"):
			finish_tutorial()
	else:
		_play_opening()


func is_opening() -> bool:
	return step == Step.OPENING


func is_torn() -> bool:
	return _torn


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
	for id: String in ["opening_meet", "opening_vismriti"]:
		await _say(id)
		if not is_opening():
			return
	_chhotu.join(_ira)
	await _wait(0.9)
	if not is_opening():
		return
	_ira.unlock_teleport()  # the gift comes with Chhotu's first line about it
	Story.learn("keede")
	await _say("opening_gift")
	if not is_opening():
		return
	_tear_floor(true)
	await _wait(1.2)
	if not is_opening():
		return
	await _say("opening_tear")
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
	Story.learn("keede")
	_tear_floor(false)
	if is_instance_valid(_torn_page) and not _torn_page.is_queued_for_deletion():
		_torn_page.queue_free()  # a tear that was still falling when the scene was skipped
	for edge: VismritiEdge in _gap_edges:
		edge.scale = Vector3.ONE
	_finish_opening()


## Skips the tutorial too: the mirror opens at once (dev flag `--skip-tutorial`, tests).
func finish_tutorial() -> void:
	if is_opening():
		skip_opening()
	_set_step(Step.PORTAL)


func _finish_opening() -> void:
	_ira.controls_locked = false
	_start_position = _ira.global_position
	_set_step(Step.MOVE)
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
		fall.tween_callback(Sound.play.bind("land", 1.8, -8.0))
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


## Vismriti followed Chhotu: a strip of the floor page rips away, leaving a gap with grey,
## crumbling edges between Ira and the mirror. The place to try Tez-Keeda.
func _tear_floor(animated: bool) -> void:
	if _torn:
		return
	_torn = true
	var near: VismritiEdge = _gap_edge(Vector3(0, 0.012, 2.2), PI)
	var far: VismritiEdge = _gap_edge(Vector3(0, 0.012, GAP_FAR_Z), 0.0)
	if not animated:
		_torn_page.queue_free()
		return
	Sound.play("rip")
	near.scale = Vector3(1, 1, 0.01)
	far.scale = Vector3(1, 1, 0.01)
	var tween: Tween = _new_tween().set_parallel()
	tween.tween_property(_torn_page, "position:y", _torn_page.position.y - 4.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_torn_page, "rotation:x", 0.5, 0.9)
	tween.tween_property(near, "scale", Vector3.ONE, 0.6)
	tween.tween_property(far, "scale", Vector3.ONE, 0.6)
	tween.chain().tween_callback(_torn_page.queue_free)


func _gap_edge(at: Vector3, yaw: float) -> VismritiEdge:
	var edge: VismritiEdge = VismritiEdge.new()
	edge.length = 13.0
	edge.inside = 0.7
	edge.outside = 0.25
	edge.flakes = 8
	edge.position = at
	edge.rotation.y = yaw
	add_child(edge)
	_gap_edges.append(edge)
	return edge


func _set_chhotu_y(y: float) -> void:
	_chhotu.free_position.y = y


func _set_chhotu_z(z: float) -> void:
	_chhotu.free_position.z = z


func _new_tween() -> Tween:
	var tween: Tween = create_tween()
	_tweens.append(tween)
	return tween


# ---- teach by doing + portal --------------------------------------------------------------------

func _process(delta: float) -> void:
	if is_opening():
		_skip_hold = _skip_hold + delta if Input.is_action_pressed("advance") else 0.0
		if _skip_hold >= SKIP_HOLD_SECONDS:
			skip_opening()
		return
	match step:
		Step.MOVE:
			if _ira.global_position.distance_to(_start_position) > MOVE_HINT_DISTANCE:
				_set_step(Step.TELEPORT)
		Step.TELEPORT:
			if _has_teleported and _ira.global_position.z < GAP_FAR_Z - 0.05 and _ira.is_on_floor():
				_set_step(Step.JUMP)
		Step.JUMP:
			if _ira.is_on_floor() and _ira.global_position.y > BED_TOP_Y:
				_set_step(Step.PORTAL)


func _set_step(new_step: Step) -> void:
	if new_step == step:
		return
	step = new_step
	var ids: Dictionary = {Step.MOVE: "move", Step.TELEPORT: "teleport", Step.JUMP: "jump", Step.PORTAL: "portal"}
	var tasks: Dictionary = {
		Step.MOVE: "TASK: Help Chhotu. Follow the hints",
		Step.TELEPORT: "TASK: Tez-Keeda across the torn floor (X)",
		Step.JUMP: "TASK: Jump up on your bed",
		Step.PORTAL: "TASK: Walk into the mirror wormhole",
	}
	_hud.show_hint(DialogueData.hint(str(ids.get(step, ""))))
	_hud.set_task(str(tasks.get(step, "")))
	if step == Step.PORTAL:
		_mirror.open_portal()
		_dialogue.start(DialogueData.conversation("room_portal"))


func _on_ira_teleported(_from: Vector3, _to: Vector3) -> void:
	_has_teleported = true


func _on_portal_entered() -> void:
	if _leaving:
		return
	_leaving = true
	Sound.play("teleport", 0.7)
	change_scene.call(OUTDOOR_LEVEL)


func _change_scene(path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(path)
