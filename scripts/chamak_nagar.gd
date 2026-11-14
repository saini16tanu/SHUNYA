extends Node3D
## Level "Chamak Nagar" (Chapter 2): a neon night city of giant posters where Ira is a world-famous
## pro gamer. Fans everywhere, but the city feels empty.
##
## POSTER WALK: in 2D, standing in front of a poster, W / Up steps INTO it; she walks its painted
## ledges as a paper cutout (across gaps, up walls); C pops her out in 3D. Three poster puzzles,
## each harder: a bridge over a gap too wide to jump, a wall climb, and blinking ledges up the
## tallest billboard. Vismriti blobs drift on the rooftops: a touch knocks Ira back and she drops a
## Yaad nearby (pick it up again); they cannot follow her into posters.
## TASK: find Champion Ira's 5 lost Yaadein. Then meet her on the tallest billboard: she gives
## Poster Walk forever ("Remember me."), a wormhole opens, and the chapter ends.

enum Phase { ARRIVAL, PLAY, MEET, CHAPTER_END }

const LEVEL_PATH: String = "res://scenes/levels/chamak_nagar.tscn"
const TITLE_SCENE: String = "res://scenes/title.tscn"
const YAAD_SCENE: PackedScene = preload("res://scenes/yaad.tscn")
const MEMORIES: String = "memories_chamak"
const END_INPUT_DELAY: float = 1.5

var phase: Phase = Phase.ARRIVAL
## Loads a scene by path. Tests swap it for one that only records the path.
var change_scene: Callable = _change_scene
var _total: int = 0
var _found: Array[String] = []  ## names of the Yaadein found (dropped ones are taken out again)
var _memory_of: Dictionary = {}  ## Yaad name -> memory number
var _posters: Array[Poster] = []
var _end_time: float = 0.0
var _warned_blob: bool = false
var _met: bool = false

@onready var _ira: Ira = $Ira
@onready var _hud: Hud = $Hud
@onready var _dialogue: DialogueBox = $DialogueBox
@onready var _title_card: TitleCard = $TitleCard
@onready var _next_wormhole: Wormhole = $NextWormhole


func _ready() -> void:
	DimensionManager.reset()
	Sound.play_music("neon_night")
	SaveGame.reach(LEVEL_PATH, 2)
	Story.learn("keede")
	Story.learn("aayam")
	for node: Node in get_tree().get_nodes_in_group("posters"):
		if node is Poster and is_ancestor_of(node):
			_posters.append(node as Poster)
	var already: Array[String] = SaveGame.found_in(LEVEL_PATH)
	var index: int = 0
	for child: Node in $Yaadein.get_children():
		var yaad: Yaad = child as Yaad
		if yaad == null:
			continue
		_memory_of[str(yaad.name)] = index
		index += 1
		_total += 1
		if str(yaad.name) in already:
			_found.append(str(yaad.name))
			yaad.queue_free()
		else:
			yaad.collected.connect(_on_yaad_collected.bind(yaad))
	for blob: Node in $Blobs.get_children():
		(blob as VismritiBlob).touched_ira.connect(_on_blob_touched)
	($Champion/Meet as Area3D).body_entered.connect(_on_champion_area)
	_next_wormhole.ira_entered.connect(_on_next_wormhole)
	_hud.ira = _ira
	_ira.poster_changed.connect(_on_poster_changed)
	_update_task()
	if DevTools.has_flag("auto-dialogue"):
		_dialogue.auto_advance_seconds = 0.8
	if DevTools.has_flag("skip-intro") or not _found.is_empty():
		skip_intro()
	else:
		_play_arrival()


func found_count() -> int:
	return _found.size()


func posters() -> Array[Poster]:
	return _posters


# ---- arrival ----------------------------------------------------------------------------------

func _play_arrival() -> void:
	_ira.controls_locked = true
	_title_card.show_card("Universe 2 - Chamak Nagar", "City of a Thousand Posters", 2.6)
	await _wait(3.4)
	if phase != Phase.ARRIVAL:
		return
	for id: String in ["chamak_arrival", "chamak_empty", "poster_lesson"]:
		await _say(id)
		if phase != Phase.ARRIVAL:
			return
	_finish_arrival()


func skip_intro() -> void:
	if phase != Phase.ARRIVAL:
		return
	_dialogue.stop()
	_title_card.hide_now()
	_finish_arrival()


func _finish_arrival() -> void:
	phase = Phase.PLAY
	_ira.controls_locked = false
	_hud.show_hint(DialogueData.hint("poster_enter"))


# ---- Poster Walk + Aayam Chakra -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if phase == Phase.CHAPTER_END:
		if _end_time > END_INPUT_DELAY and TitleScreen.is_start_event(event):
			change_scene.call(TITLE_SCENE)
		return
	if event.is_echo() or phase == Phase.ARRIVAL:
		return
	if event.is_action_pressed("dimension"):
		try_toggle_dimension()
	elif event.is_action_pressed("move_forward"):
		try_enter_poster()


## C: fold flat / unfold. Inside a poster, C pops Ira out of it first.
func try_toggle_dimension() -> bool:
	if _ira.controls_locked or _dialogue.is_active():
		return false
	if _ira.in_poster():
		_ira.exit_poster()
		return DimensionManager.toggle_flat()
	if not DimensionManager.is_flat() and not _ira.can_go_flat():
		Sound.play("nope")
		_hud.show_hint(DialogueData.hint("crowded"))
		return false
	return DimensionManager.toggle_flat()


## W / Up in 2D in front of a poster: step into it.
func try_enter_poster() -> bool:
	if not DimensionManager.is_flat() or _ira.in_poster() or _ira.controls_locked:
		return false
	for poster: Poster in _posters:
		if poster.has_body(_ira) and _ira.enter_poster(poster):
			return true
	return false


func _on_poster_changed(inside: bool) -> void:
	if phase != Phase.PLAY:
		return
	if inside:
		_hud.show_hint(DialogueData.hint("poster_inside"))
	elif _found.size() < _total:
		_hud.show_hint(DialogueData.hint("poster_enter"))


# ---- Yaadein and blobs --------------------------------------------------------------------------

func _on_yaad_collected(yaad: Yaad) -> void:
	var yaad_name: String = str(yaad.name)
	if yaad_name in _found:
		return
	_found.append(yaad_name)
	SaveGame.found_yaad(LEVEL_PATH, yaad_name)
	_ira.celebrate()
	if not yaad.has_meta("dropped"):  # a picked-up-again Yaad does not repeat its memory
		var memory: Dictionary = DialogueData.memory(int(_memory_of.get(yaad_name, 0)), MEMORIES)
		_hud.show_memory(str(memory["text"]), str(memory["doodle"]), 3.2, str(memory["id"]))
	_update_task()
	if _found.size() >= _total:
		_hud.show_hint(DialogueData.hint("champion_top"))


## A Vismriti blob touched Ira: knocked back, and the last Yaad she found falls out nearby.
func _on_blob_touched(blob: VismritiBlob) -> void:
	_ira.knockback(blob.global_position)
	if not _warned_blob:
		_warned_blob = true
		_dialogue.start(DialogueData.conversation("blob_warning"))
	drop_yaad(blob.global_position)


func drop_yaad(from: Vector3) -> Yaad:
	if _found.is_empty():
		return null
	var yaad_name: String = _found.pop_back()
	SaveGame.lost_yaad(LEVEL_PATH, yaad_name)
	var old: Node = $Yaadein.get_node_or_null(NodePath(yaad_name))
	if old != null:  # the picked-up page may still be fluttering away: free its name
		old.name = yaad_name + "_taken"
	var yaad: Yaad = YAAD_SCENE.instantiate() as Yaad
	yaad.name = yaad_name
	yaad.set_meta("dropped", true)
	$Yaadein.add_child(yaad)
	yaad.global_position = _drop_spot(from)
	yaad.collected.connect(_on_yaad_collected.bind(yaad))
	_update_task()
	return yaad


## Somewhere on solid ground about 2.5 m from Ira, away from the blob; else her last safe spot.
func _drop_spot(from: Vector3) -> Vector3:
	var away: Vector3 = _ira.global_position - from
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.01 else Vector3.RIGHT
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, PI]:
		var spot: Vector3 = _ira.global_position + away.rotated(Vector3.UP, turn) * 2.5
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.0, spot + Vector3.DOWN * 3.0, 1)
		var hit: Dictionary = space.intersect_ray(ray)
		if not hit.is_empty():
			return (hit["position"] as Vector3) + Vector3.UP * 0.8
	return _ira.safe_spot() + Vector3.UP * 0.8


func _update_task() -> void:
	_hud.set_yaadein(_found.size(), _total)
	if _met:
		_hud.set_task("TASK: Walk into the new wormhole")
	elif _found.size() >= _total:
		_hud.set_task("TASK: Meet Champion Ira on the tallest billboard")
	else:
		_hud.set_task("TASK: Find Champion Ira's %d lost Yaadein (%d/%d)" % [_total, _found.size(), _total])


# ---- Champion Ira ---------------------------------------------------------------------------------

func _on_champion_area(body: Node3D) -> void:
	if not body is Ira or phase != Phase.PLAY or _met:
		return
	if _found.size() < _total:
		_hud.show_hint(DialogueData.hint("champion_need"))
		_dialogue.start(DialogueData.conversation("champion_wait"))
		return
	meet_champion()


## All five found: she tells her story, gives Poster Walk forever, and a wormhole opens.
func meet_champion() -> void:
	if _met:
		return
	_met = true
	phase = Phase.MEET
	_ira.controls_locked = true
	await _say("champion_meet")
	await _say("champion_gift")
	Story.learn("poster")
	SaveGame.unlock("poster_walk")
	_next_wormhole.open()
	phase = Phase.PLAY
	_ira.controls_locked = false
	_update_task()
	_hud.show_hint(DialogueData.hint("wormhole_next"))


## Quick version for tests and dev: everything meet_champion() does, without the talking.
func meet_champion_now() -> void:
	_met = true
	_dialogue.stop()
	Story.learn("poster")
	SaveGame.unlock("poster_walk")
	_next_wormhole.open(false)
	phase = Phase.PLAY
	_update_task()


func has_met_champion() -> bool:
	return _met


func _on_next_wormhole() -> void:
	if phase != Phase.PLAY or not _met:
		return
	phase = Phase.CHAPTER_END
	_ira.controls_locked = true
	_hud.show_hint("")
	_hud.set_task("")
	Sound.play("teleport", 0.6)
	Sound.play("chapter_end")
	Sound.play_music("room_night", 3.0)
	_title_card.show_card("Chapter 2 complete", "Next: Dhaaga Basti", 0.0, true, "Press any key")


func is_chapter_complete() -> bool:
	return phase == Phase.CHAPTER_END


func _process(delta: float) -> void:
	if phase == Phase.CHAPTER_END:
		_end_time += delta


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
