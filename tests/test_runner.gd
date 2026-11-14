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
const CHAMAK_SCENE: PackedScene = preload("res://scenes/levels/chamak_nagar.tscn")
const TUNNEL_SCENE: PackedScene = preload("res://scenes/levels/tunnel.tscn")
const TITLE_SCENE: PackedScene = preload("res://scenes/title.tscn")

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	# Every test writes settings to a scratch file, never to the player's real user://settings.cfg.
	var real_settings: String = Sound.settings_path
	Sound.settings_path = "user://test_run_settings.cfg"
	var real_save: String = SaveGame.save_path  # ...and progress to a scratch save, never the real one
	SaveGame.save_path = "user://test_run_save.cfg"
	SaveGame.new_game()
	var tests: Array[Callable] = [
		_test_teleport_stops_before_wall,
		_test_teleport_cooldown,
		_test_dimension_switch,
		_test_camera_spring_arm,
		_test_mouse_look,
		_test_chhotu_spread,
		_test_fps_toggle,
		_test_dialogue_advances,
		_test_dialogue_data,
		_test_sounds_load,
		_test_voices,
		_test_settings_save_load,
		_test_mute_button,
		_test_visible_ui,
		_test_diary,
		_test_pause_menu,
		_test_teleport_on_x_only,
		_test_jump_forgiveness,
		_test_level_gap,
		_test_world_dressing,
		_test_fall_respawn,
		_test_ink_identity,
		_test_teleport_lock,
		_test_long_jump,
		_test_flat_paper_2d,
		_test_ledge_grab,
		_test_reachability,
		_test_chhotu_turns_round,
		_test_room_opening,
		_test_room_tutorial,
		_test_portal_loads_outdoor,
		_test_outdoor_task,
		_test_save_progress,
		_test_tunnel_ride,
		_test_poster_walk,
		_test_blob_drop,
		_test_chapter2_finish,
	]
	var only: String = ""  # godot --headless --path . res://tests/test_runner.tscn -- --only=ledge,reach
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	for test: Callable in tests:
		if not only.is_empty() and not Array(only.split(",")).any(func(part: String) -> bool: return test.get_method().contains(part)):
			continue
		await test.call()
	print("%d checks, %d failed" % [_checks, _failures])
	print("ALL TESTS PASSED" if _failures == 0 else "TESTS FAILED")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Sound.settings_path))
	Sound.settings_path = real_settings
	SaveGame.new_game()
	SaveGame.save_path = real_save
	SaveGame.load_game()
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


func _test_mouse_look() -> void:
	print("- real 3D camera: captured mouse orbits, arrows turn and tilt, menus release the mouse")
	DimensionManager.reset()
	check(not GameInput.wants_mouse_captured(), "no camera (title screen): mouse free")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	var rig: CameraRig = CAMERA_SCENE.instantiate() as CameraRig
	rig.target = ira
	world.add_child(rig)
	await _frames(3)
	check(GameInput.wants_mouse_captured(), "gameplay: the mouse is captured")
	get_tree().paused = true
	check(not GameInput.wants_mouse_captured(), "ESC / Diary / Settings pause the game: the mouse is released")
	get_tree().paused = false
	check(GameInput.wants_mouse_captured(), "closing the menu captures it again")
	var saved: Array = [Sound.mouse_sensitivity, Sound.invert_y]
	Sound.mouse_sensitivity = 1.0
	Sound.invert_y = false
	var yaw0: float = rig.yaw
	var pitch0: float = rig.pitch_degrees
	rig.mouse_look(Vector2(100, 0))
	check(rig.yaw < yaw0 - 0.2, "moving the mouse right orbits the camera (no button)")
	rig.mouse_look(Vector2(0, -50))
	check(rig.pitch_degrees > pitch0, "mouse up: look up")
	Sound.invert_y = true
	var pitch1: float = rig.pitch_degrees
	rig.mouse_look(Vector2(0, -50))
	check(rig.pitch_degrees < pitch1, "Invert Y: mouse up looks down")
	Sound.invert_y = false
	var yaw1: float = rig.yaw
	Sound.mouse_sensitivity = 2.0
	rig.mouse_look(Vector2(100, 0))
	check(absf((yaw1 - rig.yaw) - 0.4 * 2.0) < 0.01, "sensitivity scales the turn")
	var yaw2: float = rig.yaw
	Input.action_press("camera_left")
	await _frames(10)
	Input.action_release("camera_left")
	check(rig.yaw > yaw2 + 0.05, "Left arrow turns the camera")
	var pitch2: float = rig.pitch_degrees
	Input.action_press("camera_up")
	await _frames(10)
	Input.action_release("camera_up")
	check(rig.pitch_degrees > pitch2, "Up arrow tilts the camera up")
	var start: Vector3 = ira.global_position
	Input.action_press("camera_up")
	await _frames(10)
	Input.action_release("camera_up")
	check(ira.global_position.distance_to(start) < 0.05, "arrows never move Ira (WASD does)")
	Sound.mouse_sensitivity = float(saved[0])
	Sound.invert_y = bool(saved[1])
	await _free(world)
	check(not GameInput.wants_mouse_captured(), "camera gone: mouse free again")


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
	for sound: String in SoundSystem.all_sound_names():
		var stream: AudioStream = Sound.stream(sound)
		if stream == null or stream.get_length() <= 0.0:
			missing.append(sound)
	for track: String in SoundSystem.MUSIC_NAMES:
		var stream: AudioStream = Sound.music_stream(track)
		if stream == null or stream.get_length() < 10.0:
			missing.append(track)
	check(missing.is_empty(), "%d effects + %d tracks load %s" % [SoundSystem.all_sound_names().size(), SoundSystem.MUSIC_NAMES.size(), missing])
	for looped: String in ["room_night", "outside"]:
		var wav: AudioStreamWAV = Sound.music_stream(looped) as AudioStreamWAV
		check(wav != null and wav.loop_mode != AudioStreamWAV.LOOP_DISABLED, "music '%s' loops" % looped)
	for looped: String in ["wormhole_hum", "gehra_hum", "vismriti_crackle"]:
		var wav: AudioStreamWAV = Sound.stream(looped) as AudioStreamWAV
		check(wav != null and wav.loop_mode != AudioStreamWAV.LOOP_DISABLED, "'%s' loops" % looped)
	Sound.play("click")
	Sound.play_music("outside", 0.1)
	check(Sound.current_music() == "outside", "music can start")


func _test_voices() -> void:
	print("- voices: recorded files first, then only Premium/Enhanced voices, else cute chirps")
	var fresh: SoundSystem = SoundSystem.new()
	check(fresh.voice_style == "spoken", "Spoken is the default style")
	fresh.free()
	var ira_settings: Dictionary = DialogueData.voice_settings("Ira")
	var compact: Array[Dictionary] = [
		{"id": "com.apple.voice.compact.en-US.Samantha", "name": "Samantha", "language": "en-US"},
		{"id": "com.apple.voice.compact.en-IN.Rishi", "name": "Rishi", "language": "en-IN"},
		{"id": "com.apple.voice.compact.en-AU.Karen", "name": "Karen", "language": "en-AU"},
		{"id": "com.apple.eloquence.en-US.Flo", "name": "Flo", "language": "en-US"},
		{"id": "com.apple.voice.enhanced.en-US.Samantha", "name": "Samantha (Enhanced)", "language": "en-US"},
	]
	check(VoiceSystem.choose_voice(compact, ira_settings).is_empty(), "only compact/banned voices (Samantha, Rishi, Karen...): Ira chirps")
	var with_zoe: Array[Dictionary] = compact.duplicate()
	with_zoe.append({"id": "com.apple.voice.premium.en-US.Zoe", "name": "Zoe (Premium)", "language": "en-US"})
	check(str(VoiceSystem.choose_voice(with_zoe, ira_settings).get("name", "")) == "Zoe (Premium)", "Zoe (Premium) installed: Ira uses it")
	var with_isha: Array[Dictionary] = with_zoe.duplicate()
	with_isha.append({"id": "com.apple.voice.enhanced.en-IN.Isha", "name": "Isha (Enhanced)", "language": "en-IN"})
	check(str(VoiceSystem.choose_voice(with_isha, ira_settings).get("name", "")) == "Isha (Enhanced)", "an en-IN Enhanced female voice comes first")
	check(VoiceSystem.choose_voice(with_isha, DialogueData.voice_settings("Chhotu")).is_empty(), "Chhotu never uses a computer voice")
	for voice: Dictionary in compact:
		check(not VoiceSystem.is_good_voice(voice), "%s is never used" % voice["name"])
	var saved: String = Sound.voice_style
	var was_muted: bool = Sound.muted
	Sound.muted = false
	Sound.voice_style = "spoken"
	Voice.force_unavailable = true
	check(Voice.mode_for("Ira", "opening_wish_1") == "chirps" and Voice.speak("Ira", "Hi") == "", "no good voice, no recording: chirps")
	check(Voice.needs_voice_tip(), "Settings shows how to get a better voice")
	var lines: Array[Dictionary] = [{"id": "test_line_1", "speaker": "Chhotu", "text": "Bounce bounce bounce, didi!"}]
	var box: DialogueBox = DIALOGUE_SCENE.instantiate() as DialogueBox
	add_child(box)
	box.start(lines)
	check(box.voice_mode() == "chirps", "the line chirps")
	await _frames(40)
	check(box.syllables_played == 4, "one chirp per word (%d of 4)" % box.syllables_played)
	check(Sound.play_syllable("chhotu", "didi") == "voice_chhotu_i", "Chhotu's 'didi' uses his 'i' chirp")
	# a recorded file overrides everything
	var real_root: String = Voice.recorded_root
	Voice.recorded_root = "user://test_voice/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_voice/chhotu"))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var silence: PackedByteArray = PackedByteArray()
	silence.resize(22050)
	wav.data = silence
	wav.save_to_wav("user://test_voice/chhotu/test_line_1.wav")
	check(Voice.recorded("Chhotu", "test_line_1") != null, "a recorded line is found by its line_id")
	box.start(lines)
	check(box.voice_mode() == "recorded", "the recorded file plays instead of chirps or a computer voice")
	await _frames(40)
	check(box.syllables_played == 0, "...and no chirps over it")
	Sound.voice_style = "chirps"
	check(Voice.mode_for("Chhotu", "test_line_1") == "chirps", "style Chirps: always chirps")
	Sound.voice_style = "off"
	box.start(lines)
	await _frames(40)
	check(box.voice_mode() == "off" and box.syllables_played == 0, "style Off: silent subtitles")
	Sound.voice_style = "spoken"
	check(Voice.test_voice() == "chirps", "Voice test button plays a sample line")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_voice/chhotu/test_line_1.wav"))
	Voice.recorded_root = real_root
	Voice.force_unavailable = false
	Voice.stop()
	box.queue_free()
	Sound.voice_style = saved
	Sound.muted = was_muted
	# every line has a line_id, and voice/README.md lists them all
	check(str(DialogueData.conversation("opening_wish")[0]["id"]) == "opening_wish_1", "line ids are <conversation>_<n>")
	var readme: String = FileAccess.get_file_as_string("res://voice/README.md")
	var missing: Array[String] = []
	for id: String in DialogueData.conversation_ids():
		for line: Dictionary in DialogueData.conversation(id):
			if not readme.contains("`%s`" % line["id"]):
				missing.append(str(line["id"]))
	check(missing.is_empty(), "voice/README.md lists every line_id (missing: %s)" % ", ".join(missing))
	await _settle()


func _test_settings_save_load() -> void:
	print("- sound settings are saved to a file and loaded back")
	var real_path: String = Sound.settings_path
	Sound.settings_path = "user://test_settings.cfg"
	Sound.set_music_volume(0.25)
	Sound.set_sfx_volume(0.35)
	Sound.set_voice_volume(0.45)
	Sound.set_voice_style("chirps")
	Sound.set_mouse_sensitivity(1.7)
	Sound.set_invert_y(true)
	check(FileAccess.file_exists(Sound.settings_path), "a change writes the file at once")
	Sound.music_volume = 1.0
	Sound.sfx_volume = 1.0
	Sound.voice_volume = 1.0
	Sound.voice_style = "spoken"
	Sound.mouse_sensitivity = 1.0
	Sound.invert_y = false
	Sound.load_settings()
	check(is_equal_approx(Sound.mouse_sensitivity, 1.7) and Sound.invert_y, "mouse sensitivity and invert Y come back")
	check(is_equal_approx(Sound.music_volume, 0.25) and is_equal_approx(Sound.sfx_volume, 0.35), "music and effects come back")
	check(is_equal_approx(Sound.voice_volume, 0.45) and Sound.voice_style == "chirps", "voice volume and voice style come back")
	var bus: int = AudioServer.get_bus_index("Music")
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(bus)), 0.25), "...and are applied to the Music bus")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Sound.settings_path))
	Sound.settings_path = real_path
	Sound.load_settings()


func _test_visible_ui() -> void:
	print("- visible UI: top-right buttons, Settings sliders, dialogue BACK/NEXT, key-cap hints")
	var saved: Array[float] = [Sound.master_volume, Sound.music_volume, Sound.sfx_volume, Sound.voice_volume, Sound.pitch_of("Ira"), Sound.pitch_of("Chhotu")]
	var real_path: String = Sound.settings_path
	Sound.settings_path = "user://test_settings.cfg"
	for button: Button in [TopBar.settings_button(), TopBar.diary_button(), TopBar.mute_button()]:
		var screen: Vector2 = button.get_viewport_rect().size
		var spot: Rect2 = button.get_global_rect()
		check(button.is_visible_in_tree() and spot.end.x > screen.x - 200.0 and spot.position.y < 80.0, "%s button sits top-right" % button.tooltip_text)
	TopBar.settings_button().pressed.emit()
	check(SettingsPanel.is_open() and get_tree().paused, "the gear opens Settings (and pauses)")
	var expect: Dictionary = {"master": 0.5, "music": 0.4, "effects": 0.3, "voices": 0.6, "ira_pitch": 0.8, "chhotu_pitch": 1.4}
	for key: String in expect:
		SettingsPanel.slider(key).value = float(expect[key])
	check(is_equal_approx(Sound.master_volume, 0.5) and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.5), "Master slider works at once")
	check(is_equal_approx(Sound.music_volume, 0.4) and is_equal_approx(Sound.sfx_volume, 0.3) and is_equal_approx(Sound.voice_volume, 0.6), "Music, Effects, Voices sliders work")
	check(is_equal_approx(Sound.pitch_of("Ira"), 0.8) and is_equal_approx(Voice.babble_pitch("Chhotu"), 1.4), "voice pitch sliders change the voices")
	var config: ConfigFile = ConfigFile.new()
	config.load(Sound.settings_path)
	check(is_equal_approx(float(config.get_value("voices", "chhotu_pitch", 0.0)), 1.4), "...and are saved")
	SettingsPanel.close()
	check(not get_tree().paused, "closing Settings unpauses")
	TopBar.diary_button().pressed.emit()
	check(Diary.is_open(), "the book button opens the Diary")
	Diary.close()
	var box: DialogueBox = DIALOGUE_SCENE.instantiate() as DialogueBox
	add_child(box)
	var lines: Array[Dictionary] = [{"speaker": "Ira", "text": "One."}, {"speaker": "Chhotu", "text": "Two."}, {"speaker": "Ira", "text": "Three."}]
	box.start(lines)
	var count: Label = box.get_node("Panel/Buttons/Count") as Label
	check(count.text == "line 1/3" and (box.get_node("Panel/Buttons/Back") as Button).disabled, "line 1/3, BACK greyed out")
	(box.get_node("Panel/Buttons/Next") as Button).pressed.emit()
	(box.get_node("Panel/Buttons/Next") as Button).pressed.emit()
	check(box.index == 1 and count.text == "line 2/3", "NEXT goes on: line 2/3")
	var bksp: InputEventAction = InputEventAction.new()
	bksp.action = "dialogue_back"
	bksp.pressed = true
	box._unhandled_input(bksp)
	check(box.index == 0 and not box.is_typing() and count.text == "line 1/3", "BACKSPACE shows line 1 again, already typed")
	box.queue_free()
	check(Hud.hint_parts("Run + hold {SHIFT} + {SPACE} long jump") == [[false, "Run + hold"], [true, "SHIFT"], [false, "+"], [true, "SPACE"], [false, "long jump"]], "hints turn {KEY} into key caps")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Sound.settings_path))
	Sound.settings_path = real_path
	Sound.set_master_volume(saved[0])
	Sound.set_music_volume(saved[1])
	Sound.set_sfx_volume(saved[2])
	Sound.set_voice_volume(saved[3])
	Sound.set_voice_pitch("Ira", saved[4])
	Sound.set_voice_pitch("Chhotu", saved[5])
	await _settle()


func _test_mute_button() -> void:
	print("- the speaker button (and M) mute and unmute")
	var was: bool = Sound.muted
	var button: Button = Sound.speaker_button()
	check(button != null and button.is_visible_in_tree(), "speaker button is on screen")
	Sound.set_muted(false)
	button.pressed.emit()
	check(Sound.muted and AudioServer.is_bus_mute(0), "a click mutes everything")
	button.pressed.emit()
	check(not Sound.muted and not AudioServer.is_bus_mute(0), "another click unmutes")
	var m: InputEventAction = InputEventAction.new()
	m.action = "mute"
	m.pressed = true
	Sound._unhandled_input(m)
	check(Sound.muted, "M mutes too")
	Sound.set_muted(was)


func _test_diary() -> void:
	print("- Yaadon ki Diary (TAB): task + next step, tools, max 8 hints, controls; no conversation log")
	Story.reset()
	var box: DialogueBox = DIALOGUE_SCENE.instantiate() as DialogueBox
	add_child(box)
	var lines: Array[Dictionary] = [
		{"speaker": "Chhotu", "text": "Hello didi, I'm Chhotu!"},
		{"speaker": "Ira", "text": "A worm... from my mirror?"},
	]
	box.start(lines)
	for i: int in 4:
		box.advance()
	Story.learn("keede")
	Story.set_task("TASK: Return the kettle to the chai stall")
	for k: int in 12:
		Story.note_hint("Hint number %d" % k)
	Story.note_hint("{X} or right mouse: Tez-Keeda")
	var tab: InputEventAction = InputEventAction.new()
	tab.action = "diary"
	tab.pressed = true
	Diary._unhandled_input(tab)
	check(Diary.is_open() and get_tree().paused, "TAB opens the Diary and pauses")
	var everything: String = Diary.all_text()
	check(not everything.contains("Hello didi") and not everything.contains("from my mirror"), "no conversation log in the Diary")
	check(not "heard" in Story, "Story keeps no log of lines")
	var task_page: String = Diary.page_text(DiaryBook.PAGE_TASK)
	check(task_page.contains("Return the kettle") and task_page.contains("[X] or right mouse"), "Task page: current task + next-step hint")
	var tools_page: String = Diary.page_text(DiaryBook.PAGE_TOOLS)
	check(tools_page.contains("Tez-Keeda") and tools_page.split("\n").size() == 1 and not tools_page.contains("Kaal"), "Tools page: one line per tool learned")
	var hints_page: String = Diary.page_text(DiaryBook.PAGE_HINTS)
	check(hints_page.split("\n").size() == 8 and hints_page.contains("Tez-Keeda") and not hints_page.contains("number 4"), "Hints page: at most 8, newest kept")
	check(Diary.page_text(DiaryBook.PAGE_CONTROLS).contains("Tez-Keeda teleport"), "Controls page lists the keys")
	Diary._unhandled_input(tab)
	check(not Diary.is_open() and not get_tree().paused, "TAB again closes it and unpauses")
	box.queue_free()
	Story.reset()
	await _settle()


func _test_teleport_on_x_only() -> void:
	print("- Tez-Keeda is X (and right mouse) only; SHIFT is only the long jump")
	var teleport_keys: Array[int] = []
	var has_right_mouse: bool = false
	for event: InputEvent in InputMap.action_get_events("teleport"):
		if event is InputEventKey:
			teleport_keys.append((event as InputEventKey).physical_keycode)
		elif event is InputEventMouseButton:
			has_right_mouse = has_right_mouse or (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT
	check(teleport_keys == [KEY_X] and has_right_mouse, "teleport = X + right mouse")
	var shift_actions: Array[String] = []
	for action: StringName in InputMap.get_actions():
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_SHIFT:
				shift_actions.append(str(action))
	check(shift_actions == ["long_jump"], "SHIFT does one thing: %s" % [shift_actions])
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	await _settle()
	await get_tree().process_frame  # a simulated press counts as "just pressed" in this frame
	Input.action_press("long_jump")
	ira._physics_process(1.0 / 60.0)
	Input.action_release("long_jump")
	check(ira.global_position.z > -0.5 and ira.is_teleport_ready(), "tapping SHIFT does not teleport")
	Input.action_press("teleport")
	ira._physics_process(1.0 / 60.0)
	Input.action_release("teleport")
	check(ira.global_position.z < -2.5, "X teleports (z = %.2f)" % ira.global_position.z)
	var threads: int = 0
	for child: Node in world.get_children():
		threads += 1 if child is InkThread else 0
	check(threads == 1, "...and sews an ink thread from where she was")
	await _free(world)


func _test_jump_forgiveness() -> void:
	print("- coyote time and jump buffer")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(4, 1, 4), Vector3(0, -0.5, 0))  # a small platform: edge at z = -2
	_add_block(world, Vector3(4, 1, 4), Vector3(0, -3.5, -8))  # far below, to land on later
	var ira: Ira = _add_ira(world, Vector3(0, 0, 0))
	await _settle()
	var left_edge_at: int = -1
	var kind: String = ""
	for i: int in 120:  # run off the edge, press jump 4 frames (0.067 s) after leaving it
		var press: bool = left_edge_at >= 0 and i == left_edge_at + 4
		var started: String = ira.move_with_input(Vector2(0, 1), press, 1.0 / 60.0)
		if not started.is_empty():
			kind = started
			break
		await get_tree().physics_frame
		if left_edge_at < 0 and not ira.is_on_floor():
			left_edge_at = i
	check(kind == "jump", "a jump just after running off the edge still works (coyote)")
	ira.global_position = Vector3(0, 0.6, 0)
	ira.velocity = Vector3.ZERO
	await _settle()
	var buffered: String = ""
	var pressed_at: int = -1
	for i: int in 120:  # falling onto the platform: press jump a few frames before touching down
		var press: bool = pressed_at < 0 and ira.global_position.y < 0.2 and ira.velocity.y < 0.0
		if press:
			pressed_at = i
		var started: String = ira.move_with_input(Vector2.ZERO, press, 1.0 / 60.0)
		if not started.is_empty():
			buffered = started
			break
		await get_tree().physics_frame
	check(buffered == "jump" and pressed_at >= 0, "SPACE just before landing jumps on landing (buffer)")
	await _free(world)


func _test_level_gap() -> void:
	print("- the real long-jump gap: long jump makes it, a normal jump does not")
	for long: bool in [true, false]:
		DimensionManager.reset()
		SaveGame.new_game()  # every level test starts from a fresh save
		var level: Node3D = OUTDOOR_SCENE.instantiate() as Node3D
		add_child(level)
		await _settle()
		level.call("skip_intro")
		var ira: Ira = level.get_node("Ira") as Ira
		ira.set_physics_process(false)
		ira.global_position = Vector3(0, 0, 1.0)
		ira.velocity = Vector3.ZERO
		await _settle()
		var jumped: bool = false
		var saw_shadow: bool = false
		for i: int in 300:
			var at_edge: bool = not jumped and ira.global_position.z <= -1.6
			ira.move_with_input(Vector2(0, 1), at_edge, 1.0 / 60.0, long)
			jumped = jumped or at_edge
			if jumped:
				ira.call("_update_shadow")
				saw_shadow = saw_shadow or ira.landing_shadow().visible
			await get_tree().physics_frame
			if jumped and (ira.is_on_floor() or ira.global_position.y < -2.0) and i > 5:
				break
		var landed: bool = ira.is_on_floor() and ira.global_position.z < -7.5 and ira.global_position.y > -0.2
		if long:
			check(landed, "long jump lands on the far floor (z = %.2f, y = %.2f)" % [ira.global_position.z, ira.global_position.y])
			check(saw_shadow, "the landing shadow shows while in the air")
		else:
			check(not landed and ira.global_position.y < -1.0, "a normal jump falls short (y = %.2f)" % ira.global_position.y)
		level.queue_free()
		await _settle()
	DimensionManager.reset()


func _test_world_dressing() -> void:
	print("- Chapter 1 world: the neighbourhood is built, gameplay colliders stay, landings have juice")
	DimensionManager.reset()
	SaveGame.new_game()  # every level test starts from a fresh save
	var level: Node3D = OUTDOOR_SCENE.instantiate() as Node3D
	add_child(level)
	await _settle()
	level.call("skip_intro")
	var hood: Neighbourhood = level.get_node("Neighbourhood") as Neighbourhood
	check(hood.get_child_count() > 40 and hood.swing_count() >= 10, "%d props, %d swaying (kites, clothes, bell)" % [hood.get_child_count(), hood.swing_count()])
	var tank: PaperBlock = level.get_node("StepHigh") as PaperBlock
	check(not tank.show_box and tank.get_child_count() > 3, "StepHigh is now a round water tank...")
	var shape_count: int = 0
	for child: Node in tank.get_children():
		shape_count += 1 if child is CollisionShape3D else 0
	check(shape_count == 1, "...and still has its collider")
	var ira: Ira = level.get_node("Ira") as Ira
	var rig: CameraRig = level.get_node("CameraRig") as CameraRig
	ira.set_physics_process(false)
	ira.global_position = Vector3(0, 0, 9.6)  # a long jump from here lands on the same roof
	await _settle()
	for i: int in 25:
		ira.move_with_input(Vector2(0, 1), false, 1.0 / 60.0)
		await get_tree().physics_frame
	ira.move_with_input(Vector2(0, 1), true, 1.0 / 60.0, true)
	var puffs: int = 0
	for i: int in 90:
		await get_tree().physics_frame
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		if ira.is_on_floor():
			break
	for child: Node in level.get_children():
		puffs += 1 if child is DustPuff else 0
	check(puffs >= 1, "landing makes a dust puff")
	check(rig.is_shaking(), "a long-jump landing shakes the camera a little")
	DimensionManager.reset()
	level.queue_free()
	await _settle()


func _test_fall_respawn() -> void:
	print("- falling off the world puts Ira back on the last safe spot")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(6, 1, 6), Vector3(0, -0.5, 0))
	var ira: Ira = _add_ira(world, Vector3(1, 0, 1))
	await _settle()
	for i: int in 10:
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame
		ira.update_safe_spot(0.3)
	var safe: Vector3 = ira.safe_spot()
	check(safe.distance_to(Vector3(1, 0, 1)) < 0.1, "safe spot remembered (%s)" % safe)
	ira.global_position = Vector3(2.9, 0, 1)  # right at the edge: not safe, not remembered
	for i: int in 5:
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame
		ira.update_safe_spot(0.3)
	check(ira.safe_spot().distance_to(safe) < 0.1, "an edge is not a safe spot")
	ira.global_position = Vector3(10, -7, 1)  # fell off
	ira.velocity = Vector3(0, -12, 0)
	check(ira.has_fallen(), "fell off the world")
	ira.respawn()
	check(ira.global_position.distance_to(safe) < 0.01 and ira.velocity.is_zero_approx(), "back on the safe spot, standing still")
	check(ScreenFX.paper_amount() > 0.5, "behind a paper-fade")
	await _free(world)


func _test_ink_identity() -> void:
	print("- SHUNYA's ink threads: the 3D/2D switch stitches the screen; Ira looks happy for a Yaad")
	DimensionManager.reset()
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	await _settle()
	DimensionManager.toggle_flat()
	check(ScreenFX.is_stitching(), "folding flat starts the ink-thread stitch")
	for i: int in 45:
		await get_tree().process_frame
	check(not ScreenFX.is_stitching(), "...and it is done in well under a second")
	DimensionManager.toggle_flat()
	check(ScreenFX.is_stitching(), "unfolding unstitches")
	var look: IraLook = ira.get_node("Flattener/Visual") as IraLook
	ira.celebrate()
	check(look.is_happy(), "picking up a Yaad: happy pose")
	var parts: PackedStringArray = look.part_names()
	check("BunL" in parts and "BunR" in parts and "MoonPack" in parts and "Hoodie" in parts and "Skirt" in parts, "new Ira: two space buns, moon backpack, hoodie, skirt")
	var old_outfit: bool = false
	for part: String in parts:
		if part.containsn("braid") or part.containsn("bangle") or part.containsn("jacket") or part.containsn("bindi"):
			old_outfit = true
	check(not old_outfit, "the old outfit is gone")
	look.on_land(1.0)
	for i: int in 3:
		await get_tree().process_frame
	check(look.bun_bounce() > 0.01, "landing makes the buns bounce")
	DimensionManager.reset()
	await _free(world)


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
	check(rows.contains("C - Aayam") and rows.contains("X / Right mouse - Tez-Keeda") and rows.contains("Shift - Hold") and rows.contains("M - Mute"), "Controls page lists the keys")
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


func _test_ledge_grab() -> void:
	print("- ledge grab: jump at a block too high to jump onto, grab the edge, SPACE / W climbs up")
	for climb_key: String in ["space", "w"]:
		var world: Node3D = _new_world()
		_add_block(world, Vector3(10, 1, 20), Vector3(0, -0.5, 0))
		_add_block(world, Vector3(4, 2.3, 2), Vector3(0, 1.15, -3))  # top at 2.3: too high for a jump (1.6)
		var ira: Ira = _add_ira(world, Vector3(0, 0, -1.6))
		await _settle()
		ira.move_with_input(Vector2(0, 1), true, 1.0 / 60.0)
		var grabbed: bool = false
		for i: int in 90:
			await get_tree().physics_frame
			ira.move_with_input(Vector2(0, 1) if i < 12 else Vector2.ZERO, false, 1.0 / 60.0)
			if ira.is_hanging():
				grabbed = true
				break
		check(grabbed, "jumping at a 2.3 m block: she grabs the edge (%s)" % climb_key)
		var hang_y: float = ira.global_position.y
		for i: int in 20:
			await get_tree().physics_frame
			ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		check(ira.is_hanging() and absf(ira.global_position.y - hang_y) < 0.01, "...and hangs there, not falling")
		check(not ira.try_teleport(), "no teleport while hanging")
		ira.move_with_input(Vector2(0, 1) if climb_key == "w" else Vector2.ZERO, climb_key == "space", 1.0 / 60.0)
		for i: int in 40:
			await get_tree().physics_frame
			ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		check(not ira.is_hanging() and not ira.is_climbing(), "%s climbs up" % climb_key.to_upper())
		check(ira.global_position.y > 2.25 and ira.global_position.z < -2.1, "...and she stands on top (y = %.2f)" % ira.global_position.y)
		check(not _overlaps_anything(ira), "...not inside the block")
		await _free(world)
	var world2: Node3D = _new_world()
	_add_block(world2, Vector3(10, 1, 20), Vector3(0, -0.5, 0))
	_add_block(world2, Vector3(4, 4, 2), Vector3(0, 2, -3))  # 4 m: out of reach
	var ira2: Ira = _add_ira(world2, Vector3(0, 0, -1.6))
	await _settle()
	ira2.move_with_input(Vector2(0, 1), true, 1.0 / 60.0)
	var grabbed_high: bool = false
	for i: int in 90:
		await get_tree().physics_frame
		ira2.move_with_input(Vector2(0, 1), false, 1.0 / 60.0)
		grabbed_high = grabbed_high or ira2.is_hanging()
	check(not grabbed_high and ira2.is_on_floor(), "a 4 m wall is out of reach: no grab")
	var ira3_world: Node3D = world2
	ira2.global_position = Vector3(0, 0, 5)
	await _settle()
	var normal: String = ira2.move_with_input(Vector2.ZERO, true, 1.0 / 60.0)
	check(normal == "jump", "normal jump still works")
	await _free(ira3_world)


func _test_reachability() -> void:
	print("- every task can be completed with the tools Ira has (reachability vs the level geometry)")
	# Ira's room, after the opening: walk, jump, ledge grab, Tez-Keeda
	var room: Node3D = ROOM_SCENE.instantiate() as Node3D
	add_child(room)
	await _settle()
	room.call("skip_opening")
	await _frames(3)
	var reach: Reachability = Reachability.new(room, {"teleport": true})
	reach.explore((room.get_node("Ira") as Ira).global_position)
	check(reach.is_reached("Blanket"), "room: the bed can be reached")
	check(reach.can_reach_point((room.get_node("Mirror") as Node3D).global_position + Vector3.UP * 1.0, 0.6), "room: the mirror wormhole can be reached")
	room.queue_free()
	await _settle()
	# Patang Nagar: + long jump, Aayam Chakra (2D)
	SaveGame.new_game()
	var outdoor: Node3D = OUTDOOR_SCENE.instantiate() as Node3D
	add_child(outdoor)
	await _settle()
	reach = Reachability.new(outdoor, {"teleport": true, "long": true, "flat": true})
	reach.explore((outdoor.get_node("Ira") as Ira).global_position)
	var missing: Array[String] = []
	for yaad: Node in outdoor.get_node("Yaadein").get_children():
		if not reach.can_reach_point((yaad as Node3D).global_position, 0.45):
			missing.append(str(yaad.name))
	check(missing.is_empty(), "Patang Nagar: every Yaad can be reached (missing: %s)" % ", ".join(missing))
	check(reach.can_reach_point((outdoor.get_node("Yaadein/Yaad8") as Node3D).global_position, 0.45), "the Yaad on the tank by the chai stall can be reached")
	check(reach.can_reach_point((outdoor.get_node("GehraKeeda") as Node3D).global_position, 0.8), "Patang Nagar: the Gehra-Keeda can be reached")
	var no_tools: Reachability = Reachability.new(outdoor, {"grab": false})
	no_tools.explore((outdoor.get_node("Ira") as Ira).global_position)
	check(not no_tools.can_reach_point((outdoor.get_node("GehraKeeda") as Node3D).global_position, 0.8), "...but not by walking and jumping only (tools matter)")
	# never inside a wall: Tez-Keeda from many spots in every direction
	var ira: Ira = outdoor.get_node("Ira") as Ira
	outdoor.call("skip_intro")
	ira.set_physics_process(false)
	var stuck: int = 0
	var tried: int = 0
	for k: int in 24:
		ira.global_position = Vector3(-5.0 + (k % 6) * 2.0, 0.05, 6.0 - floori(k / 6.0) * 2.5)
		if _overlaps_anything(ira):
			continue  # this test spot is inside a crate: not a real start
		tried += 1
		ira.facing = Vector3(cos(k * 0.9), 0, sin(k * 0.9))
		ira.teleport_cooldown_left = 0.0
		ira.try_teleport()
		if _overlaps_anything(ira):
			stuck += 1
	check(tried > 12 and stuck == 0, "Tez-Keeda never ends inside a wall (%d of %d did)" % [stuck, tried])
	outdoor.queue_free()
	await _settle()
	# Chamak Nagar: + Poster Walk
	SaveGame.new_game()
	var chamak: Node3D = CHAMAK_SCENE.instantiate() as Node3D
	add_child(chamak)
	await _settle()
	reach = Reachability.new(chamak, {"teleport": true, "long": true, "flat": true, "poster": true})
	reach.explore((chamak.get_node("Ira") as Ira).global_position)
	missing.clear()
	for yaad: Node in chamak.get_node("Yaadein").get_children():
		if not reach.can_reach_point((yaad as Node3D).global_position, 0.45):
			missing.append(str(yaad.name))
	check(missing.is_empty(), "Chamak Nagar: every Yaad can be reached (missing: %s)" % ", ".join(missing))
	check(reach.can_reach_point((chamak.get_node("Champion") as Node3D).global_position, 2.6), "Chamak Nagar: Champion Ira can be reached")
	check(reach.can_reach_point((chamak.get_node("NextWormhole") as Node3D).global_position, 0.8), "Chamak Nagar: the next wormhole can be reached")
	if not missing.is_empty():
		print("      reached: ", reach.summary())
	chamak.queue_free()
	await _settle()
	SaveGame.new_game()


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
	var decor: RoomDecor = room.get_node("RoomDecor") as RoomDecor
	check(decor != null and decor.get_node("Solid").get_child_count() >= 3, "cozy western room: bean bag, plant, bookshelf are solid")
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
	SaveGame.new_game()  # every level test starts from a fresh save
	var level: Node3D = OUTDOOR_SCENE.instantiate() as Node3D
	var loaded: Array[String] = []
	level.set("change_scene", func(path: String) -> void: loaded.append(path))
	add_child(level)
	await _settle()
	var hud: Hud = level.get_node("Hud") as Hud
	var ira: Ira = level.get_node("Ira") as Ira
	var gehra: Wormhole = level.get_node("GehraKeeda") as Wormhole
	check((level.get_node("TitleCard") as TitleCard).title_text() == "Universe 1 - Patang Nagar", "arrival title card")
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
	for i: int in 200:
		await get_tree().process_frame
		if not loaded.is_empty():
			break
	check(loaded.size() == 1 and loaded[0] == "res://scenes/levels/tunnel.tscn", "...then the ink-thread tunnel ride (%s)" % [loaded])
	check(SaveGame.chapter == 2 and SaveGame.scene.ends_with("chamak_nagar.tscn"), "progress saved: Continue goes to Chapter 2")
	DimensionManager.reset()
	level.queue_free()
	await _settle()


func _test_chhotu_turns_round() -> void:
	print("- Chhotu turns all the way round without the 'must be normalized' error")
	var back: Vector3 = Chhotu.turn_toward(Vector3.FORWARD, Vector3.BACK * 1.0006, 0.5)
	check(is_equal_approx(back.length(), 1.0) and absf(back.y) < 0.0001, "half way round: unit length, flat")
	var same: Vector3 = Chhotu.turn_toward(Vector3.FORWARD, Vector3.FORWARD, 0.5)
	check(same.is_equal_approx(Vector3.FORWARD), "no turn needed: unchanged")


func _test_save_progress() -> void:
	print("- progress is saved (chapter, Yaadein) and the title offers Continue / New Game")
	SaveGame.new_game()
	var title: Control = TITLE_SCENE.instantiate() as Control
	add_child(title)
	await _settle()
	check(not (title.get_node("Center/Rows/Buttons/Continue") as Button).visible, "no save yet: only New Game")
	title.queue_free()
	SaveGame.reach("res://scenes/levels/ghar.tscn", 1)
	SaveGame.found_yaad("res://scenes/levels/ghar.tscn", "Yaad3")
	SaveGame.unlock("poster_walk")
	var fresh: SaveSystem = SaveSystem.new()
	fresh.save_path = SaveGame.save_path
	fresh.load_game()
	check(fresh.has_save() and fresh.chapter == 1 and fresh.scene.ends_with("ghar.tscn"), "chapter and level come back from the file")
	check(fresh.found_in("res://scenes/levels/ghar.tscn") == ["Yaad3"] and fresh.is_unlocked("poster_walk"), "found Yaadein and powers come back")
	fresh.free()
	title = TITLE_SCENE.instantiate() as Control
	add_child(title)
	await _settle()
	var continue_button: Button = title.get_node("Center/Rows/Buttons/Continue") as Button
	check(continue_button.visible and continue_button.text.contains("Chapter 1"), "with a save: Continue (%s)" % continue_button.text)
	title.queue_free()
	DimensionManager.reset()
	var level: Node3D = OUTDOOR_SCENE.instantiate() as Node3D
	add_child(level)
	await _settle()
	check(not level.has_node("Yaadein/Yaad3") or (level.get_node("Yaadein/Yaad3") as Node).is_queued_for_deletion(), "a saved Yaad is gone when the level loads again")
	check((level.get_node("Hud") as Hud).task_text().contains("(1/8)"), "...and counts: %s" % (level.get_node("Hud") as Hud).task_text())
	level.queue_free()
	SaveGame.new_game()
	await _settle()


func _test_tunnel_ride() -> void:
	print("- the Gehra-Keeda tunnel ride: short, skippable, then the Chapter 2 card and Chamak Nagar")
	var ride: Node3D = TUNNEL_SCENE.instantiate() as Node3D
	var loaded: Array[String] = []
	ride.set("change_scene", func(path: String) -> void: loaded.append(path))
	add_child(ride)
	await _frames(10)
	check(ride.call("is_riding"), "riding through ink threads")
	check(float(ride.get("RIDE_SECONDS")) < 5.0, "under 5 seconds")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	ride._unhandled_input(key)
	check(not ride.call("is_riding") and (ride.get_node("TitleCard") as TitleCard).title_text() == "Chapter 2", "a key skips to the card 'Chapter 2'")
	for i: int in 200:
		await get_tree().process_frame
		if not loaded.is_empty():
			break
	check(loaded == ["res://scenes/levels/chamak_nagar.tscn"], "then Chamak Nagar loads (%s)" % [loaded])
	ride.queue_free()
	await _settle()


func _chamak() -> Node3D:
	DimensionManager.reset()
	SaveGame.new_game()
	var level: Node3D = CHAMAK_SCENE.instantiate() as Node3D
	add_child(level)
	await _settle()
	level.call("skip_intro")
	return level


func _test_poster_walk() -> void:
	print("- POSTER WALK: in 2D step into a poster, walk its ledges across a gap, C pops out")
	var level: Node3D = await _chamak()
	var ira: Ira = level.get_node("Ira") as Ira
	ira.set_physics_process(false)
	ira.global_position = Vector3(8, 0, 0.5)
	await _settle()
	check(not level.call("try_enter_poster"), "in 3D, W does not enter a poster")
	check(level.call("try_toggle_dimension") and DimensionManager.is_flat(), "C folds flat")
	await _settle()
	check(level.call("try_enter_poster") and ira.in_poster(), "W in front of the poster: stepped in")
	check(absf(ira.global_position.z - (-2.94)) < 0.01, "she is on the poster's surface")
	var jumped: bool = false
	for i: int in 420:
		var jump: bool = not jumped and ira.global_position.x > 14.3
		jumped = jumped or jump
		ira.move_with_input(Vector2(1, 0), jump, 1.0 / 60.0)
		await get_tree().physics_frame
		if ira.global_position.x > 26.0:
			break
	check(ira.global_position.x > 25.0 and ira.global_position.y > -0.2, "walked across the 14 m gap on the poster (x = %.1f)" % ira.global_position.x)
	check(level.call("found_count") == 1, "...and grabbed the Yaad floating over the poster's gap")
	check(level.call("try_toggle_dimension") and not ira.in_poster() and not DimensionManager.is_flat(), "C pops her out, back in 3D")
	for i: int in 20:
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(ira.is_on_floor() and ira.global_position.z > -2.0 and ira.global_position.y > -0.2, "standing on the far rooftop (z = %.2f)" % ira.global_position.z)
	var tower: Poster = level.get_node("PosterTower") as Poster
	check(tower.ledge_on(0, 0.6) and not tower.ledge_on(1, 0.6) and tower.ledge_on(1, 1.5) and not tower.ledge_on(0, 1.7), "the tower poster's ledges blink in turns")
	DimensionManager.reset()
	level.queue_free()
	await _settle()


func _test_blob_drop() -> void:
	print("- Vismriti blobs: a touch knocks Ira back and she drops a Yaad nearby; not inside posters")
	var level: Node3D = await _chamak()
	var ira: Ira = level.get_node("Ira") as Ira
	ira.set_physics_process(false)
	ira.global_position = Vector3(31, 0, 3)
	await _settle()
	(level.get_node("Yaadein/SnackYaad") as Yaad).collect()
	await _settle()
	check(level.call("found_count") == 1, "found one Yaad")
	var blob: VismritiBlob = level.get_node("Blobs/Blob1") as VismritiBlob
	var touches: Array[int] = []
	blob.touched_ira.connect(func(_b: VismritiBlob) -> void: touches.append(1))
	blob._on_body_entered(ira)
	check(touches.size() == 1, "the blob touches her")
	check(level.call("found_count") == 0, "...she drops the Yaad")
	check(ira.velocity.length() > 5.0 and ira.is_invulnerable(), "...knocked back, safe for a moment")
	var dropped: Yaad = level.get_node_or_null("Yaadein/SnackYaad") as Yaad
	check(dropped != null and dropped.has_meta("dropped") and dropped.global_position.distance_to(ira.global_position) < 4.0, "the Yaad lies nearby, to pick up again")
	if dropped != null:
		dropped.collect()
	check(level.call("found_count") == 1, "picked up again")
	blob._on_body_entered(ira)
	check(touches.size() == 1, "no second hit while she blinks")
	DimensionManager.reset()
	level.queue_free()
	await _settle()


func _test_chapter2_finish() -> void:
	print("- Chapter 2: all 5 Yaadein -> Champion Ira gives Poster Walk -> new wormhole -> chapter end")
	var level: Node3D = await _chamak()
	var hud: Hud = level.get_node("Hud") as Hud
	check(hud.task_text() == "TASK: Find Champion Ira's 5 lost Yaadein (0/5)", "task: %s" % hud.task_text())
	for child: Node in level.get_node("Yaadein").get_children():
		(child as Yaad).collect()
	await _settle()
	check(hud.task_text().contains("Meet Champion Ira"), "all 5: %s" % hud.task_text())
	check(DialogueData.memory_count("memories_chamak") == 5, "5 Chamak memories in the data file")
	var champion: IraLook = level.get_node("Champion/Look") as IraLook
	check(champion.variant == "champion", "Champion Ira wears gold and black")
	level.call("meet_champion_now")
	check(Story.knows("poster") and SaveGame.is_unlocked("poster_walk"), "Poster Walk is hers forever")
	var gate: Wormhole = level.get_node("NextWormhole") as Wormhole
	check(gate.is_open, "a new wormhole opens")
	var ira: Ira = level.get_node("Ira") as Ira
	ira.global_position = gate.global_position + Vector3(0, -1.45, 0.2)
	await _frames(8)
	check(level.call("is_chapter_complete"), "walking in ends Chapter 2")
	check((level.get_node("TitleCard") as TitleCard).title_text() == "Chapter 2 complete", "card: Chapter 2 complete - Next: Dhaaga Basti")
	DimensionManager.reset()
	level.queue_free()
	SaveGame.new_game()
	await _settle()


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
