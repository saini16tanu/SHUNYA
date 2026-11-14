extends Node3D
## Level "Patang Nagar" (Universe 1, the Indian rooftop city; outdoors, Chapter 1).
##
## Arrival: title card, then Chhotu explains (the mirror broke, Ira's memories flew out, Vismriti
## is eating them) and teaches the Aayam Chakra (C). Teach by doing: the first Yaad sits on a
## high shelf that only lines up with a step in 2D. Near the wide gap he teaches the long jump.
## TASK: find the 8 Yaadein. Each one flashes a memory. All 8: Vismriti pulls back, the deep-purple
## Gehra-Keeda opens, and walking in ends the chapter.

enum Phase { ARRIVAL, PLAY, COMPLETE, CHAPTER_END }

const LEVEL_PATH: String = "res://scenes/levels/ghar.tscn"
const TUNNEL_SCENE: String = "res://scenes/levels/tunnel.tscn"
const NEXT_LEVEL: String = "res://scenes/levels/chamak_nagar.tscn"
const END_CARD_SECONDS: float = 3.0  ## the Chapter 1 card, then the tunnel ride (a key goes sooner)
const GAP_EDGE_Z: float = -0.8  ## standing past this on the first floor = at the long-jump gap
const FAR_FLOOR_Z: float = -7.5  ## the far side of that gap
const END_INPUT_DELAY: float = 1.5  ## seconds before a key on the end card goes back to the title

var phase: Phase = Phase.ARRIVAL
var aayam_unlocked: bool = false
## Loads a scene by path. Tests swap it for one that only records the path.
var change_scene: Callable = _change_scene
var _yaadein_total: int = 0
var _yaadein_collected: int = 0
var _shelf_yaad_taken: bool = false
var _taught_long_jump: bool = false
var _end_time: float = 0.0

@onready var _hud: Hud = $Hud
@onready var _ira: Ira = $Ira
@onready var _dialogue: DialogueBox = $DialogueBox
@onready var _title_card: TitleCard = $TitleCard
@onready var _gehra: Wormhole = $GehraKeeda
@onready var _shelf_yaad: Yaad = $Yaadein/Yaad1


func _ready() -> void:
	DimensionManager.reset()
	Sound.play_music("outside")
	SaveGame.reach(LEVEL_PATH, 1)
	var already: Array[String] = SaveGame.found_in(LEVEL_PATH)
	var found_before: int = 0
	for node: Node in get_tree().get_nodes_in_group("yaadein"):
		var yaad: Yaad = node as Yaad
		if yaad == null or not is_ancestor_of(yaad):
			continue
		_yaadein_total += 1
		if yaad.name in already:  # found in an earlier session: gone already
			found_before += 1
			if yaad == _shelf_yaad:
				_shelf_yaad_taken = true
			yaad.queue_free()
			continue
		yaad.collected.connect(_on_yaad_collected.bind(yaad))
	_yaadein_collected = found_before
	_hud.ira = _ira
	Story.learn("keede")  # she arrives with Tez-Keeda
	_hud.set_yaadein(_yaadein_collected, _yaadein_total)
	_hud.set_task(Hud.yaadein_task(_yaadein_collected, _yaadein_total))
	_gehra.ira_entered.connect(_on_gehra_entered)
	DimensionManager.dimension_changed.connect(_on_dimension_changed)
	if DevTools.has_flag("auto-dialogue"):
		_dialogue.auto_advance_seconds = 0.8
	if DevTools.has_flag("skip-intro") or found_before > 0:
		skip_intro()  # coming back to a level already started: no arrival scene again
	else:
		_play_arrival()
	if _yaadein_total > 0 and _yaadein_collected >= _yaadein_total:
		_complete()


# ---- arrival ----------------------------------------------------------------------------------

func _play_arrival() -> void:
	_ira.controls_locked = true
	_title_card.show_card("Universe 1 - Patang Nagar", "The Kite Rooftops", 2.6)
	await _wait(3.6)
	if phase != Phase.ARRIVAL:
		return
	await _say("outside_arrival")
	if phase != Phase.ARRIVAL:
		return
	await _say("aayam_lesson")
	if phase != Phase.ARRIVAL:
		return
	_finish_arrival()


## Jump straight to free play (dev flag `--skip-intro`, tests).
func skip_intro() -> void:
	if phase != Phase.ARRIVAL:
		return
	_dialogue.stop()
	_title_card.hide_now()
	_finish_arrival()


func _finish_arrival() -> void:
	phase = Phase.PLAY
	aayam_unlocked = true
	Story.learn("aayam")
	_ira.controls_locked = false
	_hud.show_hint(DialogueData.hint("aayam"))


# ---- Aayam Chakra (C) -------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if phase == Phase.CHAPTER_END:
		if _end_time > END_INPUT_DELAY and TitleScreen.is_start_event(event):
			_go_to_tunnel()
		return
	if event.is_action_pressed("dimension") and not event.is_echo():
		try_toggle_dimension()


## C: fold flat or back. Locked until Chhotu teaches it; refused (with a "nope") where her flat
## body would start inside a block.
func try_toggle_dimension() -> bool:
	if not aayam_unlocked or _ira.controls_locked or _dialogue.is_active():
		return false
	if not DimensionManager.is_flat() and not _ira.can_go_flat():
		Sound.play("nope")
		_hud.show_hint(DialogueData.hint("crowded"))
		return false
	return DimensionManager.toggle_flat()


func _on_dimension_changed(_old_dim: DimensionSystem.Dim, _new_dim: DimensionSystem.Dim) -> void:
	if phase != Phase.PLAY:
		return
	if DimensionManager.is_flat():
		_hud.show_hint(DialogueData.hint("aayam_back" if _shelf_yaad_taken else "aayam_2d"))
	elif _shelf_yaad_taken and _hud.hint_text() == DialogueData.hint("aayam_back"):
		_hud.show_hint("")
	elif not _shelf_yaad_taken:
		_hud.show_hint(DialogueData.hint("aayam"))


# ---- task -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if phase == Phase.CHAPTER_END:
		_end_time += delta
		if _end_time >= END_CARD_SECONDS:
			_go_to_tunnel()
		return
	if phase == Phase.PLAY and not _taught_long_jump and _ira.global_position.z < GAP_EDGE_Z and _ira.is_on_floor():
		_taught_long_jump = true
		_hud.show_hint(DialogueData.hint("long_jump"))
		_dialogue.start(DialogueData.conversation("long_jump_lesson"))
	if _taught_long_jump and _ira.global_position.z < FAR_FLOOR_Z and _hud.hint_text() == DialogueData.hint("long_jump"):
		_hud.show_hint("")


func yaadein_collected() -> int:
	return _yaadein_collected


func _on_yaad_collected(yaad: Yaad) -> void:
	SaveGame.found_yaad(LEVEL_PATH, yaad.name)
	_yaadein_collected += 1
	_hud.set_yaadein(_yaadein_collected, _yaadein_total)
	_hud.set_task(Hud.yaadein_task(_yaadein_collected, _yaadein_total))
	_ira.celebrate()
	var memory: Dictionary = DialogueData.memory(_yaadein_collected - 1)
	_hud.show_memory(str(memory["text"]), str(memory["doodle"]), 3.2, str(memory["id"]))
	if yaad == _shelf_yaad:
		_shelf_yaad_taken = true
		_hud.show_hint(DialogueData.hint("aayam_back") if DimensionManager.is_flat() else "")
		_dialogue.start(DialogueData.conversation("aayam_done"))
	if _yaadein_collected >= _yaadein_total:
		_complete()


## All 8 found: Vismriti pulls back, the Gehra-Keeda opens, Chhotu feels his mother's light.
func _complete() -> void:
	phase = Phase.COMPLETE
	for edge: Node in $Vismriti.get_children():
		(edge as VismritiEdge).pull_back()
	_gehra.open()
	_hud.set_task("TASK: Walk into the Gehra-Keeda")
	_hud.show_hint(DialogueData.hint("gehra"))
	_dialogue.start(DialogueData.conversation("outside_complete"))


func _on_gehra_entered() -> void:
	if phase != Phase.COMPLETE:
		return
	phase = Phase.CHAPTER_END
	_ira.controls_locked = true
	_dialogue.stop()
	_hud.show_hint("")
	_hud.set_task("")
	Sound.play("teleport", 0.6)
	Sound.play("chapter_end")
	Sound.play_music("room_night", 3.0)
	_title_card.show_card("Chapter 1 complete", "Next: Universe 2 - Chamak Nagar", 0.0, true, "Press any key")
	SaveGame.reach(NEXT_LEVEL, 2)  # Continue now goes to Chapter 2


var _left: bool = false


func _go_to_tunnel() -> void:
	if _left:
		return
	_left = true
	change_scene.call(TUNNEL_SCENE)


func is_chapter_complete() -> bool:
	return phase == Phase.CHAPTER_END


# ---- helpers ----------------------------------------------------------------------------------

func _say(conversation_id: String) -> void:
	_dialogue.start(DialogueData.conversation(conversation_id))
	await _dialogue.finished


func _wait(seconds: float) -> void:
	var timer: Timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = seconds
	add_child(timer)
	timer.start()
	await timer.timeout
	timer.queue_free()


func _change_scene(path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(path)
