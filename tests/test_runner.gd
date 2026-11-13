extends Node3D
## SHUNYA's headless tests (no addons):
##     godot --headless --path . res://tests/test_runner.tscn
## Each test builds the little world it needs. The exit code is the number of failed checks.

const IRA_SCENE: PackedScene = preload("res://scenes/ira.tscn")
const CAMERA_SCENE: PackedScene = preload("res://scenes/camera_rig.tscn")
const CHHOTU_SCENE: PackedScene = preload("res://scenes/chhotu.tscn")
const HUD_SCENE: PackedScene = preload("res://scenes/hud.tscn")
const DIALOGUE_SCENE: PackedScene = preload("res://scenes/dialogue_box.tscn")
const ROOM_SCENE: PackedScene = preload("res://scenes/levels/ghar_room.tscn")
const OUTDOOR_SCENE: PackedScene = preload("res://scenes/levels/ghar.tscn")
const PAUSE_SCENE: PackedScene = preload("res://scenes/pause_menu.tscn")

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_teleport_stops_before_wall()
	await _test_teleport_cooldown()
	await _test_dimension_switch()
	await _test_camera_spring_arm()
	await _test_chhotu_spread()
	await _test_fps_toggle()
	await _test_dialogue_advances()
	await _test_dialogue_data()
	await _test_sounds_load()
	await _test_tts_fallback()
	await _test_pause_menu()
	await _test_teleport_lock()
	await _test_long_jump()
	await _test_flat_paper_2d()
	await _test_chhotu_turns_round()
	await _test_room_opening()
	await _test_room_tutorial()
	await _test_portal_loads_outdoor()
	await _test_outdoor_task()
	print("%d checks, %d failed" % [_checks, _failures])
	print("ALL TESTS PASSED" if _failures == 0 else "TESTS FAILED")
	Sound.quit_game(_failures)  # stops all sound first, so nothing is reported leaked at exit


# ---- tests ------------------------------------------------------------------------------------

func _test_teleport_stops_before_wall() -> void:
	print("- teleport never ends inside a wall")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))  # floor, top at y = 0
	_add_block(world, Vector3(6, 3, 1), Vector3(0, 1.5, -2))  # wall: z from -2.5 to -1.5
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	await _settle()
	ira.facing = Vector3.FORWARD  # toward the wall, 3 m teleport but the wall is 1.5 m away
	check(ira.try_teleport(), "she still moves, up to the wall")
	var z: float = ira.global_position.z
	check(z >= -1.5 + 0.25 - 0.001, "she stops before the wall face (z = %.3f)" % z)
	check(z <= -1.0, "she gets close to it (z = %.3f)" % z)
	check(not _overlaps_anything(ira), "her body touches nothing")
	ira.teleport_cooldown_left = 0.0
	ira.global_position = Vector3(0, 0, -1.22)  # nose to the wall
	await _settle()
	check(not ira.try_teleport(), "touching the wall: teleport does nothing")
	check(ira.is_teleport_ready(), "...and spends no cooldown")
	await _free(world)


func _test_teleport_cooldown() -> void:
	print("- cooldown blocks a second teleport")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var ira: Ira = _add_ira(world, Vector3(0, 0, 4))
	await _settle()
	check(ira.try_teleport(), "first teleport works")
	check(is_equal_approx(ira.global_position.z, 1.0), "...and goes 3 m forward (z = %.3f)" % ira.global_position.z)
	var after_first: Vector3 = ira.global_position
	check(not ira.try_teleport(), "a second teleport right away is blocked")
	check(ira.global_position.is_equal_approx(after_first), "...and she does not move")
	ira.tick_timers(0.5)
	check(not ira.try_teleport(), "still blocked after 0.5 s")
	ira.tick_timers(0.51)
	check(ira.try_teleport(), "works again after 1 s")
	await _free(world)


func _test_dimension_switch() -> void:
	print("- dimension switch 3D -> 2D -> 3D")
	DimensionManager.reset()
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	await _settle()
	check(DimensionManager.current == DimensionSystem.Dim.D3, "starts in 3D")
	check(DimensionManager.toggle_flat(), "C switches...")
	check(DimensionManager.current == DimensionSystem.Dim.D2, "...to 2D")
	check(DimensionManager.current_name() == "2D", "HUD name is 2D")
	check(ira.wish_direction(Vector2(0, 1)).is_zero_approx(), "in 2D forward/back does nothing")
	check(ira.wish_direction(Vector2(1, 0)).is_equal_approx(Vector3.RIGHT), "in 2D left/right still works")
	ira.velocity = Vector3(0, 0, -5)  # even a push along the locked axis is ignored
	for i: int in 20:
		ira.move_with_input(Vector2(0.7, 1.0), false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(absf(ira.global_position.z) < 0.001, "depth stays locked (z = %.4f)" % ira.global_position.z)
	check(ira.global_position.x > 0.05, "she moved sideways (x = %.3f)" % ira.global_position.x)
	check(not DimensionManager.set_dimension(DimensionSystem.Dim.D1), "1D is not playable yet")
	check(DimensionManager.toggle_flat(), "C again switches...")
	check(DimensionManager.current == DimensionSystem.Dim.D3, "...back to 3D")
	check(ira.wish_direction(Vector2(0, 1)).is_equal_approx(Vector3.FORWARD), "in 3D forward works again")
	await _free(world)


func _test_camera_spring_arm() -> void:
	print("- camera slides in front of a block behind Ira, then back out")
	DimensionManager.reset()
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var wall: PaperBlock = _add_block(world, Vector3(6, 4, 0.6), Vector3(0, 2, 3))  # front face z = 2.7
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	var rig: CameraRig = CAMERA_SCENE.instantiate() as CameraRig
	rig.target = ira
	world.add_child(rig)
	await _frames(10)
	var cam_z: float = rig.camera.global_position.z
	check(rig.arm_length < 2.7, "the arm gets short (%.2f m)" % rig.arm_length)
	check(cam_z < 2.7 - 0.1, "the camera stays in front of the block (z = %.2f)" % cam_z)
	wall.free()
	await _frames(5)
	check(rig.arm_length < rig.distance - 0.5, "it does not jump straight back (%.2f m)" % rig.arm_length)
	await _frames(150)
	check(rig.arm_length > rig.distance - 0.05, "...but glides back to full distance (%.2f m)" % rig.arm_length)
	await _free(world)


func _test_chhotu_spread() -> void:
	print("- Chhotu's spheres don't hide each other, from behind or from the side")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	ira.facing = Vector3.FORWARD
	var chhotu: Chhotu = CHHOTU_SCENE.instantiate() as Chhotu
	chhotu.ira = ira
	world.add_child(chhotu)
	var worst_back: float = INF
	var worst_side: float = INF
	for frame: int in 120:  # watch a couple of wiggles
		await get_tree().process_frame
		if frame < 40:
			continue  # let him settle into place first
		var spheres: Array[Vector4] = chhotu.segment_spheres()
		for i: int in range(1, spheres.size()):
			var a: Vector4 = spheres[i - 1]
			var b: Vector4 = spheres[i]
			var gap: Vector3 = Vector3(b.x - a.x, b.y - a.y, b.z - a.z)
			var bigger: float = maxf(a.w, b.w)
			# Distance on screen, in units of the bigger sphere's radius. Above 1 = both centres show.
			worst_back = minf(worst_back, Vector2(gap.x, gap.y).length() / bigger)  # looking along -Z
			worst_side = minf(worst_side, Vector2(gap.z, gap.y).length() / bigger)  # looking along X
	check(worst_back > 1.0, "from behind every sphere shows (worst %.2f)" % worst_back)
	check(worst_side > 1.0, "from the side every sphere shows (worst %.2f)" % worst_side)
	await _free(world)


func _test_fps_toggle() -> void:
	print("- F3 toggles the FPS counter")
	var hud: Hud = HUD_SCENE.instantiate() as Hud
	add_child(hud)
	check(not hud.is_fps_visible(), "hidden at start")
	var press: InputEventAction = InputEventAction.new()
	press.action = "toggle_fps"
	press.pressed = true
	hud._unhandled_input(press)
	check(hud.is_fps_visible(), "shown after F3")
	hud.toggle_fps()
	check(not hud.is_fps_visible(), "hidden again")
	hud.queue_free()
	await _settle()


func _test_dialogue_advances() -> void:
	print("- dialogue box: types letters, ENTER finishes the line, then goes line by line")
	var box: DialogueBox = DIALOGUE_SCENE.instantiate() as DialogueBox
	add_child(box)
	var started: Array[int] = []
	var done: Array[bool] = []
	box.line_started.connect(func(i: int) -> void: started.append(i))
	box.finished.connect(func() -> void: done.append(true))
	var lines: Array[Dictionary] = [
		{"speaker": "Ira", "text": "Pehli line, thodi lambi taaki typing dikhe."},
		{"speaker": "Chhotu", "text": "Doosri line."},
		{"speaker": "Ira", "text": "Teesri."},
	]
	box.start(lines)
	check(box.is_active() and box.index == 0, "starts at line 0")
	check(box.is_typing(), "...and is still typing it")
	await _frames(6)
	var typed: int = (box.get_node("Panel/Margin/Rows/Text") as Label).visible_characters
	check(typed > 0 and box.is_typing(), "letters appear one by one (%d so far)" % typed)
	box.advance()
	check(box.index == 0 and not box.is_typing(), "ENTER while typing shows the whole line, same line")
	box.advance()
	check(box.index == 1 and str(box.current_line()["speaker"]) == "Chhotu", "ENTER again: line 1, Chhotu speaks")
	box.advance()
	box.advance()
	check(box.index == 2, "then line 2")
	check(done.is_empty(), "not finished yet")
	box.advance()
	box.advance()
	check(done.size() == 1 and not box.is_active(), "after the last line: finished, box closed")
	check(started == [0, 1, 2], "line_started for every line once (%s)" % [started])
	box.queue_free()
	await _settle()


func _test_dialogue_data() -> void:
	print("- dialogue lines come from data/dialogue.json, short: < 12 words, max 3 per talk")
	var wish: Array[Dictionary] = DialogueData.conversation("opening_wish")
	var has_wish: bool = false
	for line: Dictionary in wish:
		has_wish = has_wish or str(line["text"]).contains("Kaash main koi aur hoti")
	check(has_wish, "Ira's wish is in the file")
	var longest: String = ""
	var all_short: bool = true
	var all_good: bool = true
	for id: String in DialogueData.conversation_ids():
		var lines: Array[Dictionary] = DialogueData.conversation(id)
		check(lines.size() >= 1 and lines.size() <= 3, "'%s' has %d lines (1 to 3)" % [id, lines.size()])
		for line: Dictionary in lines:
			var text: String = str(line["text"])
			all_good = all_good and not text.is_empty() and str(line["speaker"]) in DialogueData.speakers()
			if DialogueData.word_count(text) >= 12:
				all_short = false
				longest = text
	check(all_good, "every line has text and a known speaker")
	check(all_short, "every line is under 12 words %s" % longest)
	check(DialogueData.memory_count() == 8, "8 memories, one per Yaad")
	var memories_short: bool = true
	for i: int in DialogueData.memory_count():
		memories_short = memories_short and DialogueData.word_count(str(DialogueData.memory(i)["text"])) < 12
	check(memories_short, "every memory line is under 12 words")
	for id: String in ["move", "jump", "teleport", "portal", "skip", "aayam", "long_jump", "gehra"]:
		check(not DialogueData.hint(id).is_empty(), "hint '%s' exists" % id)


func _test_sounds_load() -> void:
	print("- every sound and music track loads")
	var missing: Array[String] = []
	for sound: String in SoundSystem.SFX_NAMES:
		var stream: AudioStream = Sound.stream(sound)
		if stream == null or stream.get_length() <= 0.0:
			missing.append(sound)
	for track: String in SoundSystem.MUSIC_NAMES:
		var stream: AudioStream = Sound.music_stream(track)
		if stream == null or stream.get_length() < 10.0:
			missing.append(track)
	check(missing.is_empty(), "%d effects + %d tracks load %s" % [SoundSystem.SFX_NAMES.size(), SoundSystem.MUSIC_NAMES.size(), missing])
	for looped: String in ["room_night", "outside"]:
		var wav: AudioStreamWAV = Sound.music_stream(looped) as AudioStreamWAV
		check(wav != null and wav.loop_mode != AudioStreamWAV.LOOP_DISABLED, "music '%s' loops" % looped)
	for looped: String in ["wormhole_hum", "gehra_hum", "vismriti_crackle"]:
		var wav: AudioStreamWAV = Sound.stream(looped) as AudioStreamWAV
		check(wav != null and wav.loop_mode != AudioStreamWAV.LOOP_DISABLED, "'%s' loops" % looped)
	Sound.play("click")
	Sound.play_music("outside", 0.1)
	check(Sound.current_music() == "outside", "music can start")


func _test_tts_fallback() -> void:
	print("- no text-to-speech: the dialogue falls back to typing blips")
	Voice.force_unavailable = true
	check(not Voice.is_enabled(), "voice reports it is off")
	check(not Voice.speak("Chhotu", "Hello didi!"), "speak() says it did not speak")
	var box: DialogueBox = DIALOGUE_SCENE.instantiate() as DialogueBox
	add_child(box)
	var lines: Array[Dictionary] = [{"speaker": "Chhotu", "text": "Bounce bounce bounce!"}]
	box.start(lines)
	check(box.voice_mode() == "blips", "the line uses blips")
	await _frames(10)
	check(box.is_typing() or box.index == 0, "and still types out")
	box.queue_free()
	Voice.force_unavailable = false
	await _settle()


func _test_pause_menu() -> void:
	print("- ESC pause menu pauses the game")
	var saved: Array[float] = [Sound.music_volume, Sound.sfx_volume]
	var menu: PauseMenu = PAUSE_SCENE.instantiate() as PauseMenu
	add_child(menu)
	await _settle()
	check(not menu.is_open() and not get_tree().paused, "closed at start")
	var press: InputEventAction = InputEventAction.new()
	press.action = "pause"
	press.pressed = true
	menu._unhandled_input(press)
	check(menu.is_open() and get_tree().paused, "ESC opens it and pauses the game")
	var rows: String = "\n".join(menu.controls_rows())
	check(rows.contains("C - Aayam") and rows.contains("Shift - Tap") and rows.contains("M - Mute"), "Controls page lists the keys")
	(menu.get_node("Root/Center/Card/Rows/SettingsPage/Music") as HSlider).value = 0.3
	check(is_equal_approx(Sound.music_volume, 0.3), "the music slider sets the music volume")
	menu.close()
	check(not get_tree().paused, "Resume unpauses")
	Sound.set_music_volume(saved[0])
	Sound.set_sfx_volume(saved[1])
	menu.queue_free()
	await _settle()


func _test_teleport_lock() -> void:
	print("- teleport is locked until Chhotu gives it")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var ira: Ira = IRA_SCENE.instantiate() as Ira
	ira.teleport_unlocked = false
	world.add_child(ira)
	ira.set_physics_process(false)
	await _settle()
	check(not ira.is_teleport_ready(), "locked: not ready")
	check(not ira.try_teleport(), "locked: teleport does nothing")
	check(ira.global_position.is_zero_approx() and ira.teleport_cooldown_left == 0.0, "...no move, no cooldown")
	check(Hud.teleport_text(0.0, false) == "TELEPORT: LOCKED", "HUD says LOCKED")
	ira.unlock_teleport()
	check(ira.try_teleport(), "after the gift it works")
	await _free(world)


func _test_long_jump() -> void:
	print("- long jump: running + SHIFT + SPACE goes further and flatter")
	var distances: Array[float] = []
	var heights: Array[float] = []
	for long: bool in [false, true]:
		var world: Node3D = _new_world()
		_add_block(world, Vector3(10, 1, 40), Vector3(0, -0.5, -10))
		var ira: Ira = _add_ira(world, Vector3(0, 0, 5))
		await _settle()
		for i: int in 30:  # run up to full speed
			ira.move_with_input(Vector2(0, 1), false, 1.0 / 60.0)
			await get_tree().physics_frame
		var start_z: float = ira.global_position.z
		var kind: String = ira.move_with_input(Vector2(0, 1), true, 1.0 / 60.0, long)
		check(kind == ("long" if long else "jump"), "%s jump starts (%s)" % ["long" if long else "normal", kind])
		var top: float = 0.0
		for i: int in 120:
			await get_tree().physics_frame
			ira.move_with_input(Vector2(0, 1), false, 1.0 / 60.0)
			top = maxf(top, ira.global_position.y)
			if ira.is_on_floor():
				break
		distances.append(start_z - ira.global_position.z)
		heights.append(top)
		await _free(world)
	check(distances[0] < 4.6, "a normal jump goes about 4 m (%.2f)" % distances[0])
	check(distances[1] > 5.8, "a long jump goes much further (%.2f)" % distances[1])
	check(heights[1] < heights[0], "...and flatter (%.2f m high vs %.2f)" % [heights[1], heights[0]])


func _test_flat_paper_2d() -> void:
	print("- 2D is flat paper: a block far behind her counts as ground")
	DimensionManager.reset()
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 30), Vector3(0, -0.5, 0))
	var shelf: PaperBlock = _add_block(world, Vector3(2, 2, 2), Vector3(0, 1, -6))  # top y = 2, z -7..-5
	var ira: Ira = _add_ira(world, Vector3(0, 2.6, 0))
	await _settle()
	check(ira.can_go_flat(), "room to fold flat here")
	DimensionManager.toggle_flat()
	for i: int in 60:
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(ira.global_position.y > 1.9, "in 2D she stands on the far shelf (y = %.2f)" % ira.global_position.y)
	check(absf(ira.global_position.z) < 0.01, "...without leaving her own depth")
	DimensionManager.toggle_flat()
	await _settle()
	var z: float = ira.global_position.z
	check(z < -5.0 and z > -7.0, "back in 3D she lands on the shelf itself (z = %.2f)" % z)
	for i: int in 20:
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(ira.global_position.y > 1.9, "...and stays up there")
	ira.global_position = Vector3(0, 0, -3.6)  # the shelf is 1.4 m behind her, right in line
	shelf.position = Vector3(0, 1, -4)
	await _settle()
	check(not ira.can_go_flat(), "with a block in line right next to her, she can't fold")
	DimensionManager.reset()
	await _free(world)


func _test_room_opening() -> void:
	print("- Ira's room: the opening plays through, Chhotu joins, gives Tez-Keeda, the floor tears")
	DimensionManager.reset()
	var room: Node3D = ROOM_SCENE.instantiate() as Node3D
	add_child(room)
	await _settle()
	var ira: Ira = room.get_node("Ira") as Ira
	var chhotu: Chhotu = room.get_node("Chhotu") as Chhotu
	var mirror: Mirror = room.get_node("Mirror") as Mirror
	var box: DialogueBox = room.get_node("DialogueBox") as DialogueBox
	check(room.call("is_opening"), "starts in the opening scene")
	check(ira.controls_locked and not ira.teleport_unlocked, "Ira can't move or teleport yet")
	check(not ira.try_teleport(), "teleport does nothing before Chhotu")
	check(mirror.state == Mirror.State.WHOLE and not chhotu.visible, "mirror whole, no Chhotu yet")
	var locked_before_join: bool = true
	var saw_crack: bool = false
	var lines_seen: Array[int] = []  # an Array, because a lambda can't change a plain int outside it
	box.line_started.connect(func(i: int) -> void: lines_seen.append(i))
	Engine.time_scale = 6.0  # the waits between beats go by faster
	for frame: int in 2500:
		await get_tree().process_frame
		if chhotu.ira == null and ira.teleport_unlocked:
			locked_before_join = false
		saw_crack = saw_crack or mirror.state == Mirror.State.CRACKED
		if box.is_active():
			box.advance()  # like pressing ENTER: finish the line, then the next one
		if not room.call("is_opening"):
			break
	Engine.time_scale = 1.0
	check(not room.call("is_opening"), "the opening ends")
	check(saw_crack, "the mirror cracked on the way")
	var total_lines: int = 0
	for id: String in ["opening_wish", "opening_meet", "opening_vismriti", "opening_gift", "opening_tear"]:
		total_lines += DialogueData.conversation(id).size()
	check(lines_seen.size() == total_lines, "every line was shown (%d of %d)" % [lines_seen.size(), total_lines])
	check(locked_before_join, "teleport stayed locked until Chhotu joined")
	check(chhotu.ira == ira and chhotu.visible, "Chhotu follows Ira now")
	check(ira.teleport_unlocked and not ira.controls_locked, "teleport unlocked, Ira can move")
	check(room.call("is_torn"), "Vismriti tore the floor: a gap to Tez-Keeda across")
	check(not mirror.is_portal_open(), "the mirror waits until she has tried her powers")
	check((room.get_node("Hud") as Hud).hint_text() == DialogueData.hint("move"), "first hint: walk")
	room.queue_free()
	await _settle()


func _test_room_tutorial() -> void:
	print("- Ira's room, teach by doing: walk, Tez-Keeda over the gap, jump on the bed, mirror opens")
	DimensionManager.reset()
	var room: Node3D = ROOM_SCENE.instantiate() as Node3D
	add_child(room)
	await _settle()
	room.call("skip_opening")
	await _frames(5)
	var ira: Ira = room.get_node("Ira") as Ira
	var hud: Hud = room.get_node("Hud") as Hud
	var mirror: Mirror = room.get_node("Mirror") as Mirror
	ira.global_position += Vector3(1.5, 0, 0)
	await _frames(3)
	check(hud.hint_text() == DialogueData.hint("teleport"), "after walking: 'tap SHIFT' hint")
	ira.global_position = Vector3(0.9, 0, 2.5)  # at the gap's near edge
	ira.facing = Vector3.FORWARD
	await _frames(3)
	check(ira.try_teleport(), "Tez-Keeda...")
	await _frames(8)
	check(ira.global_position.z < 0.0, "...carries her across the gap (z = %.2f)" % ira.global_position.z)
	check(hud.hint_text() == DialogueData.hint("jump"), "then the 'jump on the bed' hint")
	ira.global_position = Vector3(-3.8, 0.8, -1.8)  # on the bed
	await _frames(12)
	check(mirror.is_portal_open(), "on the bed: the mirror becomes a wormhole")
	room.queue_free()
	await _settle()


func _test_portal_loads_outdoor() -> void:
	print("- walking into the wormhole loads the outdoor level")
	DimensionManager.reset()
	var room: Node3D = ROOM_SCENE.instantiate() as Node3D
	var loaded: Array[String] = []
	room.set("change_scene", func(path: String) -> void: loaded.append(path))
	add_child(room)
	await _settle()
	var ira: Ira = room.get_node("Ira") as Ira
	var mirror: Mirror = room.get_node("Mirror") as Mirror
	var at_mirror: Vector3 = mirror.global_position + Vector3(0, 0, 0.5)
	ira.global_position = at_mirror
	await _frames(5)
	check(loaded.is_empty(), "a whole mirror is just a mirror")
	ira.global_position = Vector3(0.9, 0, -1.0)
	await _frames(3)  # physics notices she left before the portal opens
	room.call("finish_tutorial")
	await _frames(5)
	check(loaded.is_empty(), "the open portal waits for her")
	ira.global_position = at_mirror
	await _frames(5)
	check(loaded.size() == 1, "walking in asks for one level change")
	var path: String = loaded[0] if loaded.size() > 0 else ""
	check(path == "res://scenes/levels/ghar.tscn", "...to the outdoor level (%s)" % path)
	room.queue_free()
	await _settle()


func _test_outdoor_task() -> void:
	print("- outside: Aayam lesson, the task counter, all 8 Yaadein open the Gehra-Keeda")
	DimensionManager.reset()
	var level: Node3D = OUTDOOR_SCENE.instantiate() as Node3D
	var loaded: Array[String] = []
	level.set("change_scene", func(path: String) -> void: loaded.append(path))
	add_child(level)
	await _settle()
	var hud: Hud = level.get_node("Hud") as Hud
	var ira: Ira = level.get_node("Ira") as Ira
	var gehra: Wormhole = level.get_node("GehraKeeda") as Wormhole
	check((level.get_node("TitleCard") as TitleCard).title_text() == "Ghar ke Bahar", "arrival title card")
	check(not level.call("try_toggle_dimension"), "C does nothing before Chhotu teaches it")
	level.call("skip_intro")
	await _frames(3)
	check(hud.task_text() == "TASK: Find your 8 Yaadein (0/8)", "task: %s" % hud.task_text())
	check(level.call("try_toggle_dimension") and DimensionManager.is_flat(), "after the lesson, C folds the world flat")
	level.call("try_toggle_dimension")
	await _settle()
	var yaadein: Array[Yaad] = []
	for child: Node in level.get_node("Yaadein").get_children():
		yaadein.append(child as Yaad)
	check(yaadein.size() == 8, "8 Yaadein in the level")
	yaadein[2].collect()
	check(hud.task_text() == "TASK: Find your 8 Yaadein (1/8)", "one found: %s" % hud.task_text())
	check(hud.memory_text() == str(DialogueData.memory(0)["text"]), "...and its memory flashes up")
	yaadein[2].collect()
	check(level.call("yaadein_collected") == 1, "the same page can't count twice")
	check(not gehra.is_open, "the Gehra-Keeda is still closed")
	for yaad: Yaad in yaadein:
		yaad.collect()
	check(hud.task_text().contains("Gehra-Keeda"), "all 8: the task changes (%s)" % hud.task_text())
	check(gehra.is_open, "all 8 open the Gehra-Keeda")
	var pulled: bool = true
	for edge: Node in level.get_node("Vismriti").get_children():
		pulled = pulled and (edge as VismritiEdge).pulled_back
	check(pulled, "Vismriti pulls back at every edge")
	ira.global_position = gehra.global_position + Vector3(0, -1.45, 0.2)
	await _frames(8)
	check(level.call("is_chapter_complete"), "walking in: Chapter 1 complete")
	var card: TitleCard = level.get_node("TitleCard") as TitleCard
	check(card.is_showing() and card.title_text() == "Chapter 1 complete", "the end card shows")
	DimensionManager.reset()
	level.queue_free()
	await _settle()


func _test_chhotu_turns_round() -> void:
	print("- Chhotu turns all the way round without the 'must be normalized' error")
	var back: Vector3 = Chhotu.turn_toward(Vector3.FORWARD, Vector3.BACK * 1.0006, 0.5)
	check(is_equal_approx(back.length(), 1.0) and absf(back.y) < 0.0001, "half way round: unit length, flat")
	var same: Vector3 = Chhotu.turn_toward(Vector3.FORWARD, Vector3.FORWARD, 0.5)
	check(same.is_equal_approx(Vector3.FORWARD), "no turn needed: unchanged")


# ---- helpers ----------------------------------------------------------------------------------

func check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("    ok    ", what)
	else:
		_failures += 1
		print("    FAIL  ", what)


func _new_world() -> Node3D:
	var world: Node3D = Node3D.new()
	add_child(world)
	return world


func _add_block(world: Node3D, size: Vector3, at: Vector3) -> PaperBlock:
	var block: PaperBlock = PaperBlock.new()
	block.size = size
	block.position = at
	world.add_child(block)
	return block


## Ira with her own physics turned off: the tests move her by calling her functions.
func _add_ira(world: Node3D, at: Vector3) -> Ira:
	var ira: Ira = IRA_SCENE.instantiate() as Ira
	ira.position = at
	world.add_child(ira)
	ira.set_physics_process(false)
	return ira


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
		await get_tree().process_frame


## New bodies join the physics world on the next physics step.
func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _free(world: Node3D) -> void:
	world.queue_free()
	await _settle()


func _overlaps_anything(ira: Ira) -> bool:
	var shape_node: CollisionShape3D = ira.get_node("Shape") as CollisionShape3D
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape_node.shape
	query.transform = shape_node.global_transform
	query.exclude = [ira.get_rid()]
	return not ira.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
