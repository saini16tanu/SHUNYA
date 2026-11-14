extends Node3D
## Level "Patang Nagar" (Universe 1, the Indian rooftop city; Chapter 1): the PATANG UTSAV quest.
## Vismriti is erasing the rooftop kite festival: kites turn grey, lamps go dark, neighbours forget
## each other. Ira restores it, one neighbour at a time. Each quest teaches one SHUNYA idea, then
## develops it, then twists it; each returns one of Ira's Yaadein and brings colour back to its area.
##
##   1. "The Chaiwala's lost kettle" (west): Tez-Keeda vs PAPER and STONE walls. One paper wall in
##      the alley (safe to try), then three lanes of walls where only the all-paper lane works.
##      Carry the kettle back to the chai stall (T).
##   2. "Light the festival lamps" (north): Aayam Chakra. A roof far away in depth lines up in 2D;
##      three roofs line up only after turning the camera 90 degrees; an INK LADDER (real only in
##      2D) and an INK CRATE (solid only in 2D, gone in 3D). Light 3 lamps (T).
##   3. "Free the tangled kites" (east): F squashes a Vismriti blob into a 1D plank for 5 s (cross the
##      gap on it); then Surang-Keeda joins: Q / E portals on purple walls. A crate through a portal
##      holds a switch that lowers kite 1; a blob through a portal falls into a water tank and
##      drops kite 2. Free both (T).
##   Finale: Maa Maha-Keeda appears in the sky; a thread bridge leads to the tallest roof. R shifts
##      between two parallel versions of it (bridge broken / gate closed) to reach the Gehra-Keeda.
## Chhotu introduces each new tool in at most 2 lines; there is always a safe spot to try it before
## the real puzzle. The HUD task line always says the current goal in plain words.
## Also: T rings the temple bell, rides the swing, talks to the 3 paper neighbours, picks up / puts
## down crates.

enum Phase { ARRIVAL, PLAY, CHAPTER_END }
enum Quest { KETTLE, LAMPS, KITES, FINALE }

const LEVEL_PATH: String = "res://scenes/levels/ghar.tscn"
const TUNNEL_SCENE: String = "res://scenes/levels/tunnel.tscn"
const NEXT_LEVEL: String = "res://scenes/levels/chamak_nagar.tscn"
const YAAD_SCENE: PackedScene = preload("res://scenes/yaad.tscn")
const END_CARD_SECONDS: float = 3.0  ## the Chapter 1 card, then the tunnel ride (a key goes sooner)
const END_INPUT_DELAY: float = 1.5
const QUEST_KEYS: Array[String] = ["quest_kettle", "quest_lamps", "quest_kites"]
const HUB_SPOT: Vector3 = Vector3(0, 0.05, 6)
const STALL_RADIUS: float = 2.4
const ALLEY_X: float = -6.5  ## walking west past this: the paper wall lesson
const KITE_ROOF_X: float = 20.5  ## reaching the kite roof: Surang-Keeda joins
const SEAM_ZONE: AABB = AABB(Vector3(23.0, -3.0, -41.0), Vector3(11.0, 12.0, 28.5))
const FINALE_CHECKPOINT: Vector3 = Vector3(28.5, 0.05, -15.0)
const SQUASH_RANGE: float = 9.0

var phase: Phase = Phase.ARRIVAL
var quest: Quest = Quest.KETTLE
var aayam_unlocked: bool = false
var squash_unlocked: bool = false
var portals_unlocked: bool = false
var seam_unlocked: bool = false
## Loads a scene by path. Tests swap it for one that only records the path.
var change_scene: Callable = _change_scene
var _carried: Node3D = null
var _lamps_lit: int = 0
var _kites_freed: int = 0
var _yaadein: int = 0
var _end_time: float = 0.0
var _left: bool = false
var _said: Dictionary = {}  ## one-time lessons and hints already shown
var _practice_blob: VismritiBlob
var _stall_spot: Interactable

@onready var _hud: Hud = $Hud
@onready var _ira: Ira = $Ira
@onready var _dialogue: DialogueBox = $DialogueBox
@onready var _title_card: TitleCard = $TitleCard
@onready var _hood: Neighbourhood = $Neighbourhood
@onready var _kettle: ChaiKettle = $Kettle/ChaiKettle
@onready var _portals: SurangPortals = $SurangPortals
@onready var _seam: ParallelRoof = $Finale/Seam
@onready var _maha: MahaKeeda = $Finale/MahaKeeda
@onready var _gehra: Wormhole = $Finale/GehraKeeda
@onready var _thread_bridge: PaperBlock = $Finale/ThreadBridge
@onready var _kite1: TangledKite = $Kites/Kite1
@onready var _kite2: TangledKite = $Kites/Blob2/Kite2
@onready var _blob2: VismritiBlob = $Kites/Blob2
@onready var _switch: PressureSwitch = $Kites/Switch
@onready var _swing: RooftopSwing = $Props/Swing
@onready var _ramu: PaperNeighbour = $Props/Ramu
@onready var _meera: PaperNeighbour = $Props/Meera
@onready var _bittu: PaperNeighbour = $Props/Bittu


func _ready() -> void:
	DimensionManager.reset()
	Sound.play_music("outside")
	SaveGame.reach(LEVEL_PATH, 1)
	_hud.ira = _ira
	_hud.set_yaadein(0, 3)
	Story.learn("keede")  # she arrives with Tez-Keeda
	_stall_spot = Interactable.new()
	_stall_spot.prompt = "Talk to Ramu Kaka"
	_stall_spot.enabled = false  # only used to put the kettle back
	_hood.chai_stall.add_child(_stall_spot)
	_thread_bridge.collision_layer = 0
	_thread_bridge.visible = false
	_kettle.interact.used.connect(_pick_up.bind(_kettle))
	for node: Node in find_children("*", "PaperCrate", true, false):
		var crate: PaperCrate = node as PaperCrate
		crate.interact.used.connect(_pick_up.bind(crate))
	for node: Node in find_children("*", "FestivalLamp", true, false):
		(node as FestivalLamp).lit_up.connect(_on_lamp_lit)
	for kite: TangledKite in [_kite1, _kite2]:
		kite.freed.connect(_on_kite_freed)
	for neighbour: PaperNeighbour in [_ramu, _meera, _bittu]:
		neighbour.talked.connect(_on_neighbour_talked)
	for node: Node in find_children("*", "VismritiBlob", true, false):
		(node as VismritiBlob).touched_ira.connect(_on_blob_touched)
	_swing.interact.used.connect(func() -> void: _swing.ride(_ira))
	_switch.toggled.connect(func(on: bool) -> void: _kite1.lower(on))
	_blob2.dissolved.connect(_on_blob2_dissolved)
	_gehra.ira_entered.connect(_on_gehra_entered)
	DimensionManager.dimension_changed.connect(_on_dimension_changed)
	for area: Node in _areas(0) + _areas(1) + _areas(2):
		PaperGrey.set_grey(area, true)  # Vismriti has the festival
	if DevTools.has_flag("auto-dialogue"):
		_dialogue.auto_advance_seconds = 0.8
	var done: Array[String] = SaveGame.found_in(LEVEL_PATH)
	var finished: int = 0
	while finished < QUEST_KEYS.size() and QUEST_KEYS[finished] in done:
		finished += 1
	var dev_quest: String = DevTools.value("quest")  # --quest=N starts with N quests done
	if not dev_quest.is_empty():
		finished = maxi(finished, int(dev_quest))
	if finished > 0:
		start_at(finished)
	elif DevTools.has_flag("skip-intro"):
		skip_intro()
	else:
		_play_arrival()


## The level's decoration areas for quest `index` (0 kettle, 1 lamps, 2 kites): greyed by Vismriti.
func _areas(index: int) -> Array[Node]:
	var list: Array[Node] = []
	match index:
		0:
			list = [$Kettle, _hood.area_kettle]
		1:
			list = [$Lamps, _hood.area_lamps]
		_:
			list = [$Kites, _hood.area_kites]
	return list


# ---- arrival ----------------------------------------------------------------------------------

func _play_arrival() -> void:
	_ira.controls_locked = true
	_title_card.show_card("Universe 1 - Patang Nagar", "The Kite Festival", 2.6)
	await _wait(3.4)
	if phase != Phase.ARRIVAL:
		return
	await _say("outside_arrival")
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
	_ira.controls_locked = false
	_start_quest(Quest.KETTLE, false)


## Starts with quests 0 .. count-1 already done (a saved game, tests, `--quest=N`): their rewards,
## colours and tools are given back silently, and the next quest begins.
func start_at(count: int) -> void:
	_dialogue.stop()
	_title_card.hide_now()
	phase = Phase.PLAY
	_ira.controls_locked = false
	for index: int in mini(count, 3):
		_finish_quest(index, false)
	if count > 0:
		_ira.global_position = HUB_SPOT
		_ira.velocity = Vector3.ZERO


# ---- the quests ---------------------------------------------------------------------------------

func _start_quest(next: Quest, talk: bool) -> void:
	quest = next
	match next:
		Quest.KETTLE:
			_set_task("TASK: Find the chaiwala's lost kettle")
			_hud.show_hint(DialogueData.hint("arrival"))
		Quest.LAMPS:
			aayam_unlocked = true
			Story.learn("aayam")
			_set_task("TASK: Light the festival lamps (%d/3)" % _lamps_lit)
			_hud.show_hint(DialogueData.hint("aayam"))
			if talk:
				_dialogue.start(DialogueData.conversation("aayam_lesson"))
		Quest.KITES:
			aayam_unlocked = true
			squash_unlocked = true
			Story.learn("squash")
			_set_task("TASK: Cross to the kite roof (squash a blob into a plank)")
			_hud.show_hint(DialogueData.hint("squash"))
			_spawn_practice_blob()
			if talk:
				_dialogue.start(DialogueData.conversation("squash_lesson"))
		Quest.FINALE:
			aayam_unlocked = true
			squash_unlocked = true
			_unlock_portals(false)
			seam_unlocked = true
			Story.learn("maha")
			_maha.appear()
			_thread_bridge.collision_layer = 1
			_thread_bridge.visible = true
			_gehra.open(talk)
			_set_task("TASK: Cross the seam on the tall roof to the Gehra-Keeda")
			_hud.show_hint(DialogueData.hint("seam"))
			if talk:
				_dialogue.start(DialogueData.conversation("maha_appears"))


## Quest `index` is done: its neighbour remembers, colour comes back, a Yaad returns, next quest.
func _finish_quest(index: int, talk: bool) -> void:
	var neighbour: PaperNeighbour = [_ramu, _meera, _bittu][index]
	neighbour.remember()
	for area: Node in _areas(index):
		PaperGrey.set_grey(area, false)
	match index:
		0:
			_kettle.put_down(_hood.chai_stall.global_position + Vector3(-0.5, 0.98, 0))
			_kettle.interact.enabled = false
		1:
			for node: Node in find_children("*", "FestivalLamp", true, false):
				var lamp: FestivalLamp = node as FestivalLamp
				lamp.light_silently()  # (when loading a saved game; lit ones stay as they are)
			_lamps_lit = 3
		2:
			for kite: TangledKite in [_kite1, _kite2]:
				kite.visible = kite.is_free
			_blob2.dissolve()
	_yaadein = maxi(_yaadein, index + 1)
	_hud.set_yaadein(_yaadein, 3)
	SaveGame.found_yaad(LEVEL_PATH, QUEST_KEYS[index])
	if talk:
		_give_yaad(index)
		_dialogue.start(DialogueData.conversation(["kettle_done", "lamps_done", "kites_done"][index]))
	_start_quest([Quest.LAMPS, Quest.KITES, Quest.FINALE][index], talk)


## A Yaad flies out of the restored festival into Ira's hands, with its memory.
func _give_yaad(index: int) -> void:
	var yaad: Yaad = YAAD_SCENE.instantiate() as Yaad
	yaad.name = "QuestYaad%d" % (index + 1)
	add_child(yaad)
	yaad.global_position = _ira.global_position + Vector3.UP * 1.2
	yaad.collect()
	_ira.celebrate()
	var memory: Dictionary = DialogueData.memory(index)
	_hud.show_memory(str(memory["text"]), str(memory["doodle"]), 3.2, str(memory["id"]))


func quests_done() -> int:
	return _yaadein


func yaadein_collected() -> int:
	return _yaadein


func lamps_lit() -> int:
	return _lamps_lit


func kites_freed() -> int:
	return _kites_freed


func _set_task(text: String) -> void:
	_hud.set_task(text)


# ---- input ------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if phase == Phase.CHAPTER_END:
		if _end_time > END_INPUT_DELAY and TitleScreen.is_start_event(event):
			_go_to_tunnel()
		return
	if event.is_echo() or phase != Phase.PLAY:
		return
	if event.is_action_pressed("dimension"):
		try_toggle_dimension()
	elif event.is_action_pressed("interact"):
		try_interact()
	elif event.is_action_pressed("squash"):
		try_squash()
	elif event.is_action_pressed("portal_a"):
		try_portal(0)
	elif event.is_action_pressed("portal_b"):
		try_portal(1)
	elif event.is_action_pressed("seam"):
		try_seam()


func _busy() -> bool:
	return _ira.controls_locked or _dialogue.is_active()


## C: fold flat or back. Locked until Chhotu teaches it; refused (with a "nope") where her flat
## body would start inside a block.
func try_toggle_dimension() -> bool:
	if not aayam_unlocked or _busy():
		return false
	if not DimensionManager.is_flat() and not _ira.can_go_flat():
		Sound.play("nope")
		_hud.show_hint(DialogueData.hint("crowded"))
		return false
	return DimensionManager.toggle_flat()


## T: put down what she carries (or give the kettle back at the stall), else use the nearest thing.
func try_interact() -> bool:
	if _busy():
		return false
	if _carried != null:
		_put_down()
		return true
	var target: Interactable = Interactable.nearest(get_tree(), _ira.global_position + Vector3.UP * 0.8)
	if target == null:
		return false
	target.use()
	return true


## F: squash the blob she is aiming at (camera direction, or her facing in 2D) into a 1D plank.
func try_squash() -> bool:
	if not squash_unlocked or _busy():
		return false
	var blob: VismritiBlob = aimed_blob()
	if blob == null or not blob.squash(_aim_direction()):
		Sound.play("nope")
		return false
	if quest == Quest.KITES and not _said.has("plank"):
		_said["plank"] = true
		_hud.show_hint(DialogueData.hint("plank"))
	return true


## Q / E: a Surang-Keeda portal where the camera looks.
func try_portal(slot: int) -> bool:
	if not portals_unlocked or _busy():
		return false
	var camera: Camera3D = _ira.camera_rig.camera if _ira.camera_rig != null else null
	if camera == null:
		return false
	return _portals.place(slot, camera.global_position, -camera.global_basis.z)


## R on the tall roof: shift to the parallel version of it.
func try_seam() -> bool:
	if not seam_unlocked or _busy() or not in_seam_zone():
		if seam_unlocked:
			Sound.play("nope")
		return false
	return _seam.shift(_ira)


func in_seam_zone() -> bool:
	return SEAM_ZONE.has_point(_ira.global_position + Vector3.UP * 0.5)


func _aim_direction() -> Vector3:
	if DimensionManager.is_flat() or _ira.camera_rig == null:
		return _ira.facing
	var yaw: float = _ira.camera_rig.yaw
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## The blob F would squash right now: dangerous, within SQUASH_RANGE, roughly where she aims.
func aimed_blob() -> VismritiBlob:
	var aim: Vector3 = _aim_direction()
	var best: VismritiBlob = null
	var best_d: float = INF
	for node: Node in get_tree().get_nodes_in_group("vismriti_blobs"):
		var blob: VismritiBlob = node as VismritiBlob
		if blob == null or not blob.is_dangerous() or blob.is_falling() or not is_ancestor_of(blob):
			continue
		var to: Vector3 = blob.global_position - _ira.global_position
		to.y = 0.0
		var d: float = to.length()
		if d > SQUASH_RANGE or (d > 0.5 and aim.dot(to / d) < 0.7):
			continue
		if d < best_d:
			best = blob
			best_d = d
	return best


# ---- carrying -----------------------------------------------------------------------------------

func _pick_up(thing: Node3D) -> void:
	if _carried != null:
		return
	_carried = thing
	_ira.hands_full = true
	if thing is ChaiKettle:
		(thing as ChaiKettle).pick_up()
		if quest == Quest.KETTLE:
			_set_task("TASK: Return the kettle to the chai stall")
			_hud.show_hint(DialogueData.hint("kettle_back"))
	elif thing is PaperCrate:
		(thing as PaperCrate).pick_up()
		if not _said.has("carry"):
			_said["carry"] = true
			_hud.show_hint(DialogueData.hint("carry"))
	Sound.play("click", 1.2)


func carried() -> Node3D:
	return _carried


func _put_down() -> void:
	var thing: Node3D = _carried
	_carried = null
	_ira.hands_full = false
	var ahead: Vector3 = Vector3(_ira.facing.x, 0.0, _ira.facing.z).normalized()
	if thing is ChaiKettle:
		var kettle: ChaiKettle = thing as ChaiKettle
		if quest == Quest.KETTLE and _ira.global_position.distance_to(_hood.chai_stall.global_position) <= STALL_RADIUS:
			kettle.put_down(_hood.chai_stall.global_position + Vector3(-0.5, 0.98, 0))
			kettle.interact.enabled = false
			_finish_quest(0, true)
			return
		kettle.put_down(_ground_in_front(ahead))
	elif thing is PaperCrate:
		(thing as PaperCrate).toss(_ira.global_position + ahead * 0.7 + Vector3.UP * 1.3, ahead * 3.0 + Vector3.UP * 1.5)
	Sound.play("land", 1.3, -6.0)


func _ground_in_front(ahead: Vector3) -> Vector3:
	var spot: Vector3 = _ira.global_position + ahead * 0.8
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.0, spot + Vector3.DOWN * 3.0, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3) if not hit.is_empty() else _ira.global_position


# ---- events ---------------------------------------------------------------------------------------

func _on_lamp_lit(_lamp: FestivalLamp) -> void:
	if quest != Quest.LAMPS:
		return
	_lamps_lit += 1
	_set_task("TASK: Light the festival lamps (%d/3)" % _lamps_lit)
	match _lamps_lit:
		1:
			_hud.show_hint(DialogueData.hint("lamp_turn"))
			_dialogue.start(DialogueData.conversation("lamp_turn"))
		2:
			_hud.show_hint(DialogueData.hint("ink_crate"))
		3:
			_finish_quest(1, true)
			_back_to_hub()


func _on_kite_freed(_kite: TangledKite) -> void:
	_kites_freed += 1
	if quest != Quest.KITES:
		return
	_set_task("TASK: Free the tangled kites (%d/2)" % _kites_freed)
	if _kites_freed >= 2:
		_finish_quest(2, true)
	else:
		_hud.show_hint(DialogueData.hint("kite_tank" if _kite1.is_free else "kite_switch"))


func _on_blob2_dissolved(blob: VismritiBlob) -> void:
	if _kite2.is_free:
		return
	var at: Vector3 = blob.global_position
	at.x = minf(at.x, 30.4)  # flutters down beside the tank, onto the roof
	at.y = 0.0
	_kite2.drop_at(at, $Kites)
	if quest == Quest.KITES:
		_hud.show_hint(DialogueData.hint("kite_free"))


func _on_neighbour_talked(neighbour: PaperNeighbour) -> void:
	var id: String = neighbour.conversation()
	if not id.is_empty():
		_dialogue.start(DialogueData.conversation(id))


func _on_blob_touched(blob: VismritiBlob) -> void:
	_ira.knockback(blob.global_position)
	if not _said.has("blob_bump"):
		_said["blob_bump"] = true
		_dialogue.start(DialogueData.conversation("blob_bump"))


func _on_dimension_changed(_old_dim: DimensionSystem.Dim, _new_dim: DimensionSystem.Dim) -> void:
	if phase != Phase.PLAY or quest != Quest.LAMPS:
		return
	if DimensionManager.is_flat() and _lamps_lit == 0:
		_hud.show_hint(DialogueData.hint("aayam_walk"))
	elif not DimensionManager.is_flat() and _lamps_lit == 0 and _ira.global_position.x > 8.0:
		_hud.show_hint(DialogueData.hint("aayam_back"))


func _unlock_portals(talk: bool) -> void:
	if portals_unlocked:
		return
	portals_unlocked = true
	Story.learn("surang")
	if quest == Quest.KITES:
		_set_task("TASK: Free the tangled kites (%d/2)" % _kites_freed)
		_hud.show_hint(DialogueData.hint("surang"))
	if talk:
		_dialogue.start(DialogueData.conversation("surang_lesson"))


## After the lamps: a quick paper fade, and Ira is back on the chai roof.
func _back_to_hub() -> void:
	if DimensionManager.is_flat():
		DimensionManager.toggle_flat()
	ScreenFX.paper_fade(0.5)
	_ira.global_position = HUB_SPOT
	_ira.velocity = Vector3.ZERO


func _spawn_practice_blob() -> void:
	if _practice_blob != null:
		return
	_practice_blob = VismritiBlob.new()
	_practice_blob.name = "PracticeBlob"
	_practice_blob.patrol = PackedVector3Array([Vector3(-1.5, 0, 0), Vector3(1.5, 0, 0)])
	_practice_blob.speed = 0.8
	$Hub.add_child(_practice_blob)
	_practice_blob.global_position = Vector3(1.5, 0, 3.0)
	_practice_blob.touched_ira.connect(_on_blob_touched)


# ---- every frame --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if phase == Phase.CHAPTER_END:
		_end_time += delta
		if _end_time >= END_CARD_SECONDS:
			_go_to_tunnel()
		return
	if phase != Phase.PLAY:
		return
	_update_prompt()
	var aimed: VismritiBlob = aimed_blob() if squash_unlocked else null
	for node: Node in get_tree().get_nodes_in_group("vismriti_blobs"):
		(node as VismritiBlob).set_targeted(node == aimed)
	var here: Vector3 = _ira.global_position
	if quest == Quest.KETTLE and here.x < ALLEY_X and not _said.has("paper_lesson"):
		_said["paper_lesson"] = true
		_hud.show_hint(DialogueData.hint("kettle_find"))
		_dialogue.start(DialogueData.conversation("paper_lesson"))
	if quest == Quest.KETTLE and here.x < -21.0 and not _said.has("lanes"):
		_said["lanes"] = true
		_hud.show_hint(DialogueData.hint("kettle_lanes"))
	if quest == Quest.LAMPS and _ira.ladder_here() != null and not _said.has("ink_lesson"):
		_said["ink_lesson"] = true
		_hud.show_hint(DialogueData.hint("ladder"))
		_dialogue.start(DialogueData.conversation("ink_lesson"))
	if quest == Quest.KITES and not portals_unlocked and here.x > KITE_ROOF_X and _ira.is_on_floor():
		_unlock_portals(true)
	if quest == Quest.FINALE and in_seam_zone() and not _said.has("seam_lesson"):
		_said["seam_lesson"] = true
		_ira.set_checkpoint(FINALE_CHECKPOINT)
		_dialogue.start(DialogueData.conversation("seam_lesson"))


func _physics_process(_delta: float) -> void:
	if _carried != null:
		_carried.global_position = _ira.global_position + Vector3.UP * 1.75


## The paper prompt: what T does here.
func _update_prompt() -> void:
	var text: String = ""
	if _carried != null:
		var at_stall: bool = _carried is ChaiKettle and _ira.global_position.distance_to(_hood.chai_stall.global_position) <= STALL_RADIUS
		text = "{T} Give the kettle back" if at_stall else "{T} Put down"
	elif not _dialogue.is_active():
		var target: Interactable = Interactable.nearest(get_tree(), _ira.global_position + Vector3.UP * 0.8)
		if target != null:
			text = "{T} " + target.prompt
	_hud.show_prompt(text)


# ---- the end --------------------------------------------------------------------------------------

func _on_gehra_entered() -> void:
	if quest != Quest.FINALE or phase != Phase.PLAY:
		return
	phase = Phase.CHAPTER_END
	_ira.controls_locked = true
	_dialogue.stop()
	_hud.show_hint("")
	_hud.show_prompt("")
	_hud.set_task("")
	Sound.play("teleport", 0.6)
	Sound.play("chapter_end")
	Sound.play_music("room_night", 3.0)
	_title_card.show_card("Chapter 1 complete", "Next: Universe 2 - Chamak Nagar", 0.0, true, "Press any key")
	SaveGame.reach(NEXT_LEVEL, 2)  # Continue now goes to Chapter 2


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
