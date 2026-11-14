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
		_test_paper_vs_stone,
		_test_never_inside_wall,
		_test_flat_axis_follows_camera,
		_test_ink_objects,
		_test_squash_plank,
		_test_portals,
		_test_seam,
		_test_interactions,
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
		_test_playthrough,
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
	check(DialogueData.memory_count() == 3, "3 Patang Nagar memories, one per quest")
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


func _test_paper_vs_stone() -> void:
	print("- Tez-Keeda zips through thin PAPER walls but stops at thick STONE walls")
	for stone: bool in [false, true]:
		var world: Node3D = _new_world()
		_add_block(world, Vector3(10, 1, 20), Vector3(0, -0.5, 0))
		var wall: PaperWall = PaperWall.new()
		wall.size = Vector3(4, 4, 0.2 if not stone else 0.4)
		wall.stone = stone
		wall.position = Vector3(0, 2, -1)
		world.add_child(wall)
		var ira: Ira = _add_ira(world, Vector3(0, 0, 0))
		ira.facing = Vector3.FORWARD
		await _settle()
		var start: Vector3 = ira.global_position
		ira.move_with_input(Vector2(0, 1), false, 1.0 / 60.0)
		await _frames(10)
		check(ira.global_position.z > -0.85, "%s wall blocks walking" % ("stone" if stone else "paper"))
		ira.teleport_cooldown_left = 0.0
		ira.try_teleport()
		if stone:
			check(ira.global_position.z > -0.8, "stone: Tez-Keeda stops in front of it (z = %.2f)" % ira.global_position.z)
		else:
			check(ira.global_position.z < -1.3, "paper: Tez-Keeda zips through to the far side (z = %.2f)" % ira.global_position.z)
		check(not _overlaps_anything(ira), "...never inside the wall")
		await _free(world)
	# the real lanes: only the all-paper lane gets through
	var level: Node3D = await _patang(0)
	var ira2: Ira = level.get_node("Ira") as Ira
	var through: Array[bool] = []
	for lane: float in [-1.6, 4.0, 9.6]:
		ira2.global_position = Vector3(-21.6, 0.05, lane)
		ira2.facing = Vector3.LEFT
		for k: int in 3:  # walk up to the next wall, then Tez-Keeda
			_nudge_to_wall(ira2)
			ira2.teleport_cooldown_left = 0.0
			ira2.try_teleport()
			await get_tree().physics_frame
		through.append(ira2.global_position.x < -29.0)
		check(not _overlaps_anything(ira2), "lane at z %.1f: never inside a wall" % lane)
	check(through == [true, false, false], "only lane 1 (paper, paper) reaches the kettle %s" % [through])
	await _free_level(level)


## Moves Ira straight along her facing until something is right in front of her (a wall).
func _nudge_to_wall(ira: Ira) -> void:
	for k: int in 60:
		var next: Vector3 = ira.global_position + ira.facing * 0.05
		var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var shape_node: CollisionShape3D = ira.get_node("Shape") as CollisionShape3D
		query.shape = shape_node.shape
		query.collision_mask = ira.collision_mask
		query.exclude = [ira.get_rid()]
		query.transform = Transform3D(Basis.IDENTITY, next + shape_node.position + Vector3.UP * 0.06)
		if not ira.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(next + Vector3.UP * 0.3, next + Vector3.DOWN * 0.5, 1)
		if ira.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return  # the roof ends
		ira.global_position = next


## Patang Nagar with `done` quests finished, intro skipped, Ira's own physics off.
func _patang(done: int) -> Node3D:
	DimensionManager.reset()
	SaveGame.new_game()
	var level: Node3D = OUTDOOR_SCENE.instantiate() as Node3D
	level.set("change_scene", func(_path: String) -> void: pass)
	add_child(level)
	await _settle()
	if done > 0:
		level.call("start_at", done)
	else:
		level.call("skip_intro")
	(level.get_node("DialogueBox") as DialogueBox).stop()
	(level.get_node("Ira") as Ira).set_physics_process(false)
	await _settle()
	return level


func _free_level(level: Node3D) -> void:
	DimensionManager.reset()
	level.queue_free()
	await _settle()
	SaveGame.new_game()

func _test_never_inside_wall() -> void:
	print("- Ira never ends inside a wall: Tez-Keeda from many spots, every direction, paper and stone")
	var level: Node3D = await _patang(0)
	var ira: Ira = level.get_node("Ira") as Ira
	var stuck: int = 0
	var tried: int = 0
	var spots: Array[Vector3] = []
	for k: int in 12:
		spots.append(Vector3(-6.0 + (k % 6) * 2.4, 0.05, 1.0 + floori(k / 6.0) * 6.0))  # chai roof
	for k: int in 12:
		spots.append(Vector3(-21.5 - (k % 4) * 2.2, 0.05, -3.0 + floori(k / 4.0) * 5.6))  # the lanes
	for k: int in spots.size():
		ira.global_position = spots[k]
		if _overlaps_anything(ira):
			continue  # a test spot inside a prop: not a real start
		for turn: int in 4:
			tried += 1
			ira.global_position = spots[k]
			ira.facing = Vector3(cos(turn * PI / 2.0 + 0.3), 0, sin(turn * PI / 2.0 + 0.3))
			ira.teleport_cooldown_left = 0.0
			ira.try_teleport()
			if _overlaps_anything(ira):
				stuck += 1
	check(tried > 40 and stuck == 0, "Tez-Keeda never ends inside a wall (%d of %d did)" % [stuck, tried])
	await _free_level(level)


func _test_flat_axis_follows_camera() -> void:
	print("- the 2D axis follows the camera direction, snapped to 90 degrees")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	var rig: CameraRig = CAMERA_SCENE.instantiate() as CameraRig
	rig.target = ira
	world.add_child(rig)
	ira.camera_rig = rig
	await _settle()
	DimensionManager.reset()
	for case: Array in [[0.0, Vector3(0, 0, -1)], [PI / 2.0 + 0.2, Vector3(-1, 0, 0)], [-PI / 2.0 - 0.3, Vector3(1, 0, 0)], [PI - 0.1, Vector3(0, 0, 1)]]:
		rig.yaw = float(case[0])
		check(ira.flat_depth_axis().is_equal_approx(case[1]), "camera yaw %.1f: 2D looks along %s" % [case[0], case[1]])
	rig.yaw = PI / 2.0 + 0.2
	DimensionManager.toggle_flat()
	await _settle()
	var right: Vector3 = ira.wish_direction(Vector2(1, 0))
	check(absf(right.x) < 0.01 and absf(absf(right.z) - 1.0) < 0.01, "camera turned 90 degrees: in 2D, left/right walks along Z (%s)" % right)
	DimensionManager.toggle_flat()
	await _free(world)
	DimensionManager.reset()


func _test_ink_objects() -> void:
	print("- ink objects are solid only in 2D: ink crate and ink ladder")
	DimensionManager.reset()
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var crate: InkCrate = InkCrate.new()
	crate.size = Vector3(1.4, 1.6, 1.4)
	crate.position = Vector3(0, 0.8, -3)
	world.add_child(crate)
	var ira: Ira = _add_ira(world, Vector3(0, 2.0, -3))
	await _settle()
	check(not crate.is_solid(), "3D: the ink crate is not there")
	for i: int in 40:
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(ira.global_position.y < 0.2, "3D: she drops right through it (y = %.2f)" % ira.global_position.y)
	ira.global_position = Vector3(0, 0, 0)
	DimensionManager.toggle_flat()
	await _settle()
	check(crate.is_solid(), "2D: the ink crate is real")
	ira.global_position = Vector3(0, 2.0, 0)  # above it in the side view (depth collapses)
	for i: int in 60:
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(ira.is_on_floor() and ira.global_position.y > 1.5, "2D: she stands on top of it (y = %.2f)" % ira.global_position.y)
	DimensionManager.toggle_flat()
	await _settle()
	ira.global_position = Vector3(0, 0.05, 0)
	check(not ira.can_go_flat(), "standing in line with an ink crate: she can't fold flat into it")
	ira.global_position = Vector3(5, 0.05, 0)
	check(ira.can_go_flat(), "...away from it she can")
	var ladder: InkLadder = InkLadder.new()
	ladder.height = 3.0
	ladder.position = Vector3(5, 0, -2)
	world.add_child(ladder)
	await _settle()
	check(ira.ladder_here() == null, "3D: the ink ladder is only a drawing")
	DimensionManager.toggle_flat()
	await _settle()
	check(ira.ladder_here() == ladder, "2D: standing in front of it, it is a real ladder")
	for i: int in 60:
		ira.move_with_input(Vector2(0, 1), false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(ira.global_position.y > 2.0, "W climbs it (y = %.2f)" % ira.global_position.y)
	DimensionManager.toggle_flat()
	await _free(world)
	DimensionManager.reset()


func _test_squash_plank() -> void:
	print("- F squashes a Vismriti blob into a 1D plank: walkable for 5 s, then it pops back")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(4, 1, 4), Vector3(-6, -0.5, 0))
	_add_block(world, Vector3(4, 1, 4), Vector3(6, -0.5, 0))
	var blob: VismritiBlob = VismritiBlob.new()
	blob.patrol = PackedVector3Array([Vector3(-1, 0, 0), Vector3(1, 0, 0)])
	blob.position = Vector3(0, 0, 0)
	world.add_child(blob)
	var ira: Ira = _add_ira(world, Vector3(-5, 0, 0))
	await _settle()
	blob.set_process(false)  # the test drives its clock
	check(blob.is_dangerous() and blob.plank().collision_layer == 0, "a blob: dangerous, no plank")
	check(blob.squash(Vector3.RIGHT) and blob.is_squashed(), "F: squashed flat")
	check(blob.plank().collision_layer == 1 and not blob.is_dangerous(), "...into a solid plank, harmless")
	ira.global_position = Vector3(0, 0.3, 0)  # out over the gap, on the plank
	for i: int in 40:
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(ira.is_on_floor() and absf(ira.global_position.y) < 0.15, "she stands on it over the gap (y = %.2f)" % ira.global_position.y)
	blob._process(4.5)
	await _settle()
	ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
	check(blob.is_squashed() and ira.is_on_floor(), "after 4.5 s: still a plank")
	blob._process(0.6)
	check(not blob.is_squashed() and blob.plank().collision_layer == 0, "after 5 s: it pops back into a blob")
	for i: int in 40:
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(ira.global_position.y < -0.5, "...and the plank is gone (she falls)")
	await _free(world)


func _test_portals() -> void:
	print("- Surang-Keeda portals (only on purple panels) carry Ira, crates and blobs")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(30, 1, 20), Vector3(5, -0.5, 0))
	var panels: Array[PortalPanel] = []
	for x: float in [0.0, 10.0]:
		var panel: PortalPanel = PortalPanel.new()
		panel.size = Vector3(2.0, 2.4, 0.3)
		panel.position = Vector3(x, 1.2, -3)
		world.add_child(panel)
		panels.append(panel)
	var plain: PaperBlock = _add_block(world, Vector3(2, 2.4, 0.3), Vector3(5, 1.2, -3))
	var portals: SurangPortals = SurangPortals.new()
	world.add_child(portals)
	var ira: Ira = _add_ira(world, Vector3(0, 0, 3))
	await _settle()
	check(not portals.place(0, Vector3(5, 1.2, 2), Vector3.FORWARD), "a plain wall: no portal")
	check(plain != null and portals.place(0, Vector3(0, 1.2, 2), Vector3.FORWARD) and portals.is_open(0), "Q on a purple panel: portal A")
	check(portals.place(1, Vector3(10, 1.2, 2), Vector3.FORWARD) and portals.is_open(1), "E on the other: portal B")
	ira.global_position = Vector3(0, 0.05, -2.5)
	await _frames(4)
	check(ira.global_position.distance_to(Vector3(10, 0, -2.0)) < 1.2, "Ira walks into A and comes out of B (%s)" % ira.global_position)
	check(not _overlaps_anything(ira), "...not inside anything")
	var crate: PaperCrate = PaperCrate.new()
	world.add_child(crate)
	crate.global_position = Vector3(0, 1.0, -1.0)
	crate.linear_velocity = Vector3(0, 0, -3)
	var went: bool = false
	for i: int in 60:
		await get_tree().physics_frame
		if crate.global_position.x > 8.0:
			went = true
			break
	check(went, "a crate tossed into A comes out of B (%s)" % crate.global_position)
	var blob: VismritiBlob = VismritiBlob.new()
	world.add_child(blob)
	blob.global_position = Vector3(10, 0, 5)
	check(portals.carry(blob, 1) and blob.is_falling(), "a blob goes through and falls out of the other portal")
	await _free(world)


func _test_seam() -> void:
	print("- Maha-Keeda's seam: R swaps the parallel roofs (bridge broken / gate closed), never into a wall")
	var level: Node3D = await _patang(3)
	var seam: ParallelRoof = level.get_node("Finale/Seam") as ParallelRoof
	var bridge: PaperBlock = level.get_node("Finale/Seam/WorldB/Bridge") as PaperBlock
	var gate: PaperWall = level.get_node("Finale/Seam/WorldB/Gate") as PaperWall
	var ira: Ira = level.get_node("Ira") as Ira
	check(not seam.world_b and bridge.collision_layer == 0 and gate.collision_layer == 0, "world A: the bridge is broken, the gate is open")
	ira.global_position = Vector3(28.5, 0.05, -15.5)
	check(level.call("in_seam_zone") and level.call("try_seam") and seam.world_b, "R on the tall roof: shift")
	check(bridge.collision_layer == 1 and gate.collision_layer == 1, "world B: the bridge is whole, the gate is closed")
	check(level.call("try_seam") and not seam.world_b, "R again: back to world A")
	ira.global_position = Vector3(28.5, 0.05, -33.0)  # standing where the gate would be
	check(not level.call("try_seam") and not seam.world_b, "standing in the gateway: the shift is refused (never inside a wall)")
	ira.global_position = Vector3(0, 0.05, 6)
	check(not level.call("try_seam"), "away from the tall roof, R does nothing")
	await _free_level(level)


func _test_interactions() -> void:
	print("- T: ring the bell, ride the swing, talk to neighbours, pick up and put down crates")
	var level: Node3D = await _patang(2)
	var ira: Ira = level.get_node("Ira") as Ira
	var hud: Hud = level.get_node("Hud") as Hud
	var hood: Neighbourhood = level.get_node("Neighbourhood") as Neighbourhood
	ira.global_position = hood.bell.global_position + Vector3(0, -2.27, 0.8)
	await _frames(2)
	check(hud.prompt_text().contains("Ring the temple bell"), "near the bell, a paper prompt: %s" % hud.prompt_text())
	check(level.call("try_interact") and hood.is_bell_ringing(), "T rings the temple bell")
	var swing: RooftopSwing = level.get_node("Props/Swing") as RooftopSwing
	ira.global_position = swing.global_position + Vector3(0, 0.05, 0)
	await _frames(2)
	level.call("try_interact")
	check(swing.is_riding() and ira.controls_locked, "T rides the swing")
	for i: int in 30:
		swing._process(0.12)
	check(not swing.is_riding() and not ira.controls_locked, "...and gets off after a few swings")
	var box: DialogueBox = level.get_node("DialogueBox") as DialogueBox
	var ramu: PaperNeighbour = level.get_node("Props/Ramu") as PaperNeighbour
	ira.global_position = ramu.global_position + Vector3(0, 0.05, 0.8)
	await _frames(2)
	box.stop()
	level.call("try_interact")
	check(box.is_active() and str(box.current_line()["speaker"]) == "Ramu Kaka", "T talks to Ramu Kaka (he remembers now)")
	box.stop()
	var bittu: PaperNeighbour = level.get_node("Props/Bittu") as PaperNeighbour
	check(not bittu.remembers and bittu.conversation() == "bittu_forgot", "Bittu has still forgotten (kites quest not done)")
	var crate: PaperCrate = level.get_node("Kites/Crate1") as PaperCrate
	ira.global_position = crate.global_position + Vector3(0.8, -0.35, 0)
	await _frames(2)
	box.stop()  # (a practice blob may have bumped her on the way: Chhotu's warning)
	check(level.call("try_interact") and level.call("carried") == crate and crate.carried, "T picks up a crate")
	await _frames(2)
	check(hud.prompt_text().contains("Put down"), "prompt: %s" % hud.prompt_text())
	check(level.call("try_interact") and level.call("carried") == null and not crate.carried, "T puts it down")
	await _free_level(level)


func _test_world_dressing() -> void:
	print("- Patang Nagar: rooftop festival built, Vismriti greys each quest area, landings have juice")
	var level: Node3D = await _patang(0)
	var hood: Neighbourhood = level.get_node("Neighbourhood") as Neighbourhood
	check(hood.get_child_count() > 40 and hood.swing_count() >= 8, "%d props, %d swaying (kites, clothes, bell)" % [hood.get_child_count(), hood.swing_count()])
	check(hood.chai_stall != null and hood.bell != null, "chai stall and temple bell are there")
	for area: String in ["Kettle", "Lamps", "Kites"]:
		check(PaperGrey.is_grey(level.get_node(area)), "%s area starts grey (Vismriti)" % area)
	check(not PaperGrey.is_grey(level.get_node("Hub")), "the chai roof keeps a little colour")
	var ira: Ira = level.get_node("Ira") as Ira
	var rig: CameraRig = level.get_node("CameraRig") as CameraRig
	ira.global_position = Vector3(0, 0.05, 9.6)  # a long jump from here lands on the same roof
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
	await _free_level(level)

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
	# Patang Nagar, quest by quest, with only the tools Ira has at that point
	var level: Node3D = await _patang(0)
	var start: Vector3 = Vector3(0, 0.05, 8)
	var kettle_at: Vector3 = (level.get_node("Kettle/ChaiKettle") as Node3D).global_position + Vector3.UP * 0.4
	reach = Reachability.new(level, {"teleport": true, "long": true})
	reach.explore(start)
	check(reach.can_reach_point(kettle_at, 0.6), "quest 1: the kettle can be reached with Tez-Keeda")
	var walking: Reachability = Reachability.new(level, {"long": true})
	walking.explore(start)
	check(not walking.can_reach_point(kettle_at, 0.6), "...but not without it (paper walls block walking)")
	var stall: Vector3 = (level.get_node("Neighbourhood") as Neighbourhood).chai_stall.global_position
	check(reach.can_reach_point(stall + Vector3(0, 0.5, 1.2), 0.8), "...and the chai stall to bring it back to")
	await _free_level(level)
	level = await _patang(1)
	reach = Reachability.new(level, {"teleport": true, "long": true, "flat": true})
	reach.explore(start)
	var lamps_missing: Array[String] = []
	for lamp_name: String in ["Lamp1", "Lamp2", "Lamp3"]:
		var lamp: FestivalLamp = level.get_node("Lamps/" + lamp_name) as FestivalLamp
		if not reach.can_reach_point(lamp.interact.global_position, 1.0):
			lamps_missing.append(lamp_name)
	check(lamps_missing.is_empty(), "quest 2: every lamp can be reached with 2D + ink ladder + ink crate (missing: %s)" % ", ".join(lamps_missing))
	var flat_only_3d: Reachability = Reachability.new(level, {"teleport": true, "long": true})
	flat_only_3d.explore(start)
	check(not flat_only_3d.can_reach_point((level.get_node("Lamps/Lamp1") as FestivalLamp).interact.global_position, 1.0), "...lamp 1 needs Aayam Chakra (too far in 3D)")
	check(not flat_only_3d.is_reached("LampRoof3") and not flat_only_3d.is_reached("LampRoof4"), "...the high roofs need 2D ink (not reachable in 3D)")
	await _free_level(level)
	level = await _patang(2)
	reach = Reachability.new(level, {"teleport": true, "long": true, "flat": true})
	reach.explore(start)
	check(not reach.is_reached("KiteRoof"), "quest 3: the kite roof is too far without a squashed blob")
	var blob: VismritiBlob = level.get_node("Kites/BridgeBlob") as VismritiBlob
	var plank_at: Vector3 = blob.global_position
	reach.add_box("Plank", AABB(plank_at - Vector3(VismritiBlob.PLANK_LENGTH * 0.5, 0.2, VismritiBlob.PLANK_WIDTH * 0.5), Vector3(VismritiBlob.PLANK_LENGTH, 0.2, VismritiBlob.PLANK_WIDTH)))
	reach.explore(start)
	check(reach.is_reached("KiteRoof"), "...on the plank (F) it can be reached")
	var kite1: TangledKite = level.get_node("Kites/Kite1") as TangledKite
	check(reach.can_reach_point(kite1.global_position + Vector3(0.3, TangledKite.LOW, 0), 1.2), "...kite 1, once lowered, can be reached")
	check(reach.can_reach_point(Vector3(30.4, 1.3, 8.0), 1.2), "...kite 2, dropped beside the tank, can be reached")
	var full_hands: Reachability = Reachability.new(level, {"teleport": true, "long": true, "flat": true, "grab": false})
	full_hands.add_box("Plank", AABB(plank_at - Vector3(VismritiBlob.PLANK_LENGTH * 0.5, 0.2, VismritiBlob.PLANK_WIDTH * 0.5), Vector3(VismritiBlob.PLANK_LENGTH, 0.2, VismritiBlob.PLANK_WIDTH)))
	full_hands.explore(start)
	check(full_hands.is_reached("KiteRoof") and not full_hands.is_reached("PenFloor"), "...carrying a crate (no ledge grab) she can't get it into the pen: it must go through a portal")
	await _free_level(level)
	level = await _patang(3)
	var seam: ParallelRoof = level.get_node("Finale/Seam") as ParallelRoof
	var gehra_at: Vector3 = (level.get_node("Finale/GehraKeeda") as Node3D).global_position
	reach = Reachability.new(level, {"teleport": true, "long": true, "flat": true})
	reach.explore(Vector3(25, 0.05, 4))
	check(reach.is_reached("StartPad") and not reach.can_reach_point(gehra_at, 0.8), "finale: the thread bridge leads to the tall roof; the Gehra-Keeda is not reachable in one world")
	var points: Array[Vector3] = reach.reached_points()
	var found: bool = false
	for shift: int in 4:  # R: alternate between the two versions of the roof
		seam.shift(null)
		await _settle()
		var other: Reachability = Reachability.new(level, {"teleport": true, "long": true, "flat": true})
		other.explore(points[0])
		other.grow(points)
		points = other.reached_points()
		if other.can_reach_point(gehra_at, 0.8):
			found = true
			break
	check(found, "...switching worlds with R reaches it")
	await _free_level(level)
	# Chamak Nagar: + Poster Walk
	SaveGame.new_game()
	var chamak: Node3D = CHAMAK_SCENE.instantiate() as Node3D
	add_child(chamak)
	await _settle()
	reach = Reachability.new(chamak, {"teleport": true, "long": true, "flat": true, "poster": true})
	reach.explore((chamak.get_node("Ira") as Ira).global_position)
	var missing: Array[String] = []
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
	print("- Patang Utsav: three neighbour quests in order, each returns a Yaad and colour; finale -> Chapter 1 complete")
	DimensionManager.reset()
	SaveGame.new_game()
	var level: Node3D = OUTDOOR_SCENE.instantiate() as Node3D
	var loaded: Array[String] = []
	level.set("change_scene", func(path: String) -> void: loaded.append(path))
	add_child(level)
	await _settle()
	var hud: Hud = level.get_node("Hud") as Hud
	var ira: Ira = level.get_node("Ira") as Ira
	ira.set_physics_process(false)
	check((level.get_node("TitleCard") as TitleCard).title_text() == "Universe 1 - Patang Nagar", "arrival title card")
	check(not level.call("try_toggle_dimension"), "C does nothing before Chhotu teaches it")
	level.call("skip_intro")
	await _frames(3)
	check(hud.task_text() == "TASK: Find the chaiwala's lost kettle", "quest 1 task in plain words: %s" % hud.task_text())
	# quest 1: pick up the kettle, carry it home, T at the stall
	var kettle: ChaiKettle = level.get_node("Kettle/ChaiKettle") as ChaiKettle
	ira.global_position = kettle.global_position + Vector3(0.6, 0.05, 0)
	await _frames(2)
	(level.get_node("DialogueBox") as DialogueBox).stop()  # Chhotu's paper-wall lesson on the way
	check(level.call("try_interact") and level.call("carried") == kettle, "T picks up the kettle")
	check(hud.task_text() == "TASK: Return the kettle to the chai stall", "task: %s" % hud.task_text())
	check(ira.hands_full, "hands full while carrying")
	var stall: Node3D = (level.get_node("Neighbourhood") as Neighbourhood).chai_stall
	ira.global_position = stall.global_position + Vector3(0, 0.05, 1.4)
	await _frames(3)
	check(kettle.global_position.distance_to(ira.global_position + Vector3.UP * 1.75) < 0.1, "the kettle rides over her head")
	(level.get_node("DialogueBox") as DialogueBox).stop()
	level.call("try_interact")
	check(level.call("quests_done") == 1 and hud.memory_text() == str(DialogueData.memory(0)["text"]), "kettle home: quest 1 done, a Yaad and its memory")
	check(not PaperGrey.is_grey(level.get_node("Kettle")) and (level.get_node("Props/Ramu") as PaperNeighbour).remembers, "colour comes back, Ramu Kaka remembers")
	check(hud.task_text().begins_with("TASK: Light the festival lamps"), "quest 2 starts: %s" % hud.task_text())
	(level.get_node("DialogueBox") as DialogueBox).stop()
	ira.global_position = Vector3(4, 0.05, 7)  # (at the stall her flat body would fold into the counter)
	await _frames(2)
	check(level.call("try_toggle_dimension") and DimensionManager.is_flat(), "Chhotu taught Aayam Chakra: C folds flat")
	level.call("try_toggle_dimension")
	for lamp_name: String in ["Lamp1", "Lamp2", "Lamp3"]:
		(level.get_node("Lamps/" + lamp_name) as FestivalLamp).interact.use()
		(level.get_node("DialogueBox") as DialogueBox).stop()
	check(level.call("quests_done") == 2 and not PaperGrey.is_grey(level.get_node("Lamps")), "3 lamps lit: quest 2 done, colour back")
	check(ira.global_position.distance_to(Vector3(0, 0.05, 6)) < 0.5, "...and Ira is back on the chai roof")
	check(hud.task_text().contains("kite roof"), "quest 3 starts: %s" % hud.task_text())
	(level.get_node("DialogueBox") as DialogueBox).stop()
	ira.global_position = Vector3(24, 0.05, 4)
	await _frames(3)
	check(level.get("portals_unlocked") and hud.task_text() == "TASK: Free the tangled kites (0/2)", "on the kite roof Surang-Keeda joins: %s" % hud.task_text())
	(level.get_node("DialogueBox") as DialogueBox).stop()
	var kite1: TangledKite = level.get_node("Kites/Kite1") as TangledKite
	kite1.lower(true)
	kite1.interact.use()
	(level.get_node("Kites/Blob2") as VismritiBlob).dissolve()
	var kite2: TangledKite = level.get_node("Kites/Kite2") as TangledKite
	check(kite2.is_low and kite2.interact.enabled, "the blob melted: kite 2 drops within reach")
	kite2.interact.use()
	check(level.call("quests_done") == 3 and level.call("kites_freed") == 2, "both kites free: quest 3 done")
	var gehra: Wormhole = level.get_node("Finale/GehraKeeda") as Wormhole
	check((level.get_node("Finale/MahaKeeda") as MahaKeeda).is_shown() and gehra.is_open, "Maa Maha-Keeda appears; the Gehra-Keeda opens far away")
	check(hud.task_text().contains("seam"), "finale task: %s" % hud.task_text())
	(level.get_node("DialogueBox") as DialogueBox).stop()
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
	await _free_level(level)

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
	SaveGame.found_yaad("res://scenes/levels/ghar.tscn", "quest_kettle")
	SaveGame.unlock("poster_walk")
	var fresh: SaveSystem = SaveSystem.new()
	fresh.save_path = SaveGame.save_path
	fresh.load_game()
	check(fresh.has_save() and fresh.chapter == 1 and fresh.scene.ends_with("ghar.tscn"), "chapter and level come back from the file")
	check(fresh.found_in("res://scenes/levels/ghar.tscn") == ["quest_kettle"] and fresh.is_unlocked("poster_walk"), "quests done and powers come back")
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
	check(level.call("quests_done") == 1 and (level.get_node("Props/Ramu") as PaperNeighbour).remembers, "a saved quest stays done when the level loads again")
	check((level.get_node("Hud") as Hud).task_text().begins_with("TASK: Light the festival lamps"), "...and the next quest goes on: %s" % (level.get_node("Hud") as Hud).task_text())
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


func _test_playthrough() -> void:
	print("- PLAYTHROUGH: room -> 3 Patang Nagar quests -> finale -> tunnel -> Chamak Nagar, with the real mechanics")
	SaveGame.new_game()
	Story.reset()
	DimensionManager.reset()
	# ---- Ira's room ----
	var room: Node3D = ROOM_SCENE.instantiate() as Node3D
	var room_loaded: Array[String] = []
	room.set("change_scene", func(path: String) -> void: room_loaded.append(path))
	add_child(room)
	await _settle()
	room.call("skip_opening")
	var ira: Ira = room.get_node("Ira") as Ira
	ira.set_physics_process(false)
	await _settle()
	await _go(ira, Vector3(0.9, 0, 2.6))
	check(ira.try_teleport() and ira.global_position.z < 0.0, "room: Tez-Keeda across the torn floor")
	await _go(ira, Vector3(-2.0, 0, -1.9))
	await _run_jump(ira, Vector3(-3.8, 0, -1.9), func(i: Ira) -> bool: return i.global_position.x < -2.5)
	await _frames(3)
	check(ira.global_position.y > 0.45 and (room.get_node("Mirror") as Mirror).is_portal_open(), "room: jumped on the bed, the mirror opens")
	await _go(ira, Vector3(1.4, 0, -3.7), 400)
	await _frames(5)
	check(room_loaded == ["res://scenes/levels/ghar.tscn"], "room: walking into the mirror goes to Patang Nagar %s" % [room_loaded])
	room.queue_free()
	await _settle()
	# ---- Patang Nagar ----
	var level: Node3D = OUTDOOR_SCENE.instantiate() as Node3D
	var loaded: Array[String] = []
	level.set("change_scene", func(path: String) -> void: loaded.append(path))
	add_child(level)
	await _settle()
	level.call("skip_intro")
	ira = level.get_node("Ira") as Ira
	ira.set_physics_process(false)
	var rig: CameraRig = level.get_node("CameraRig") as CameraRig
	rig.yaw = 0.0
	await _settle()
	if not await _play_kettle(level, ira):
		await _free_level(level)
		return
	if not await _play_lamps(level, ira, rig):
		await _free_level(level)
		return
	if not await _play_kites(level, ira, rig):
		await _free_level(level)
		return
	if not await _play_finale(level, ira, rig, loaded):
		await _free_level(level)
		return
	await _free_level(level)
	# ---- the tunnel, then Chamak Nagar ----
	var ride: Node3D = TUNNEL_SCENE.instantiate() as Node3D
	var ride_loaded: Array[String] = []
	ride.set("change_scene", func(path: String) -> void: ride_loaded.append(path))
	add_child(ride)
	await _frames(5)
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	ride._unhandled_input(key)
	for i: int in 300:
		await get_tree().process_frame
		if not ride_loaded.is_empty():
			break
	check(ride_loaded == ["res://scenes/levels/chamak_nagar.tscn"], "tunnel ride -> Chamak Nagar")
	ride.queue_free()
	await _settle()
	var chamak: Node3D = await _chamak()
	check(chamak.get("phase") == 1 and chamak.has_node("Ira"), "Chamak Nagar starts: playthrough complete")
	chamak.queue_free()
	await _settle()
	SaveGame.new_game()
	Story.reset()


func _quiet(level: Node3D) -> void:
	(level.get_node("DialogueBox") as DialogueBox).stop()


func _play_kettle(level: Node3D, ira: Ira) -> bool:
	await _go(ira, Vector3(-6.0, 0, 4.0))
	_quiet(level)
	await _walk_into_wall(ira, Vector3(-14, 0, 4))
	_quiet(level)
	ira.tick_timers(1.1)
	check(ira.try_teleport() and ira.global_position.x < -9.2, "quest 1: zip through the alley's paper wall")
	await _go(ira, Vector3(-19.6, 0, 4.0))
	await _go(ira, Vector3(-21.3, 0, -1.6))
	_quiet(level)
	for k: int in 2:
		await _walk_into_wall(ira, Vector3(-40, 0, -1.6))
		ira.tick_timers(1.1)
		ira.try_teleport()
	check(ira.global_position.x < -29.0, "quest 1: through lane 1's two paper walls (x = %.1f)" % ira.global_position.x)
	await _go(ira, Vector3(-29.6, 0, -1.8))
	_quiet(level)
	check(level.call("try_interact") and level.call("carried") is ChaiKettle, "quest 1: T picks up the kettle")
	for k: int in 2:
		await _walk_into_wall(ira, Vector3(-10, 0, -1.6))
		ira.tick_timers(1.1)
		ira.try_teleport()
	check(ira.global_position.x > -23.4, "quest 1: back through the paper walls, kettle and all")
	await _go(ira, Vector3(-19.6, 0, 4.0))
	await _walk_into_wall(ira, Vector3(0, 0, 4))
	ira.tick_timers(1.1)
	ira.try_teleport()
	await _go(ira, Vector3(-4.5, 0, 1.3))
	_quiet(level)
	level.call("try_interact")
	var ok: bool = level.call("quests_done") == 1
	check(ok, "quest 1 done: the kettle is back at the chai stall")
	_quiet(level)
	return ok


func _play_lamps(level: Node3D, ira: Ira, rig: CameraRig) -> bool:
	await _go(ira, Vector3(6.3, 0, -1.5))
	_quiet(level)
	rig.yaw = 0.0
	check(level.call("try_toggle_dimension"), "quest 2: C at the north edge folds flat")
	await _run_jump(ira, Vector3(10.5, 0, -1.5), func(i: Ira) -> bool: return i.global_position.x > 6.4)
	check(ira.is_on_floor() and ira.global_position.x > 8.6, "quest 2: in 2D the far roof is right there (x = %.1f)" % ira.global_position.x)
	level.call("try_toggle_dimension")
	await _frames(3)
	check(ira.global_position.z < -11.0 and ira.global_position.y > -0.2, "quest 2: unfolding puts her on the far roof (z = %.1f)" % ira.global_position.z)
	await _go(ira, Vector3(11.0, 0, -12.0))
	_quiet(level)
	level.call("try_interact")
	check(level.call("lamps_lit") == 1, "quest 2: lamp 1 lit")
	_quiet(level)
	await _go(ira, Vector3(9.0, 0, -14.4))
	rig.yaw = PI / 2.0  # turn the camera a quarter turn
	await _frames(2)
	check(level.call("try_toggle_dimension"), "quest 2: camera turned, C again")
	await _run_jump(ira, Vector3(9.0, 0, -16.5), func(i: Ira) -> bool: return i.global_position.z < -14.6)
	check(ira.is_on_floor() and absf(ira.global_position.y - 1.2) < 0.1, "quest 2: the roofs line up the other way: on roof 2 (y = %.2f)" % ira.global_position.y)
	await _go(ira, Vector3(9.0, 0, -19.0))
	_quiet(level)
	check(ira.ladder_here() != null, "quest 2: in front of the ink ladder")
	for i: int in 200:
		ira.move_with_input(Vector2(0, 1), false, 1.0 / 60.0)
		await get_tree().physics_frame
		if ira.global_position.y > 4.5:
			break
	await _go(ira, Vector3(9.0, 0, -20.8))
	check(ira.is_on_floor() and absf(ira.global_position.y - 4.4) < 0.1, "quest 2: W climbed the ink ladder onto roof 3 (y = %.2f)" % ira.global_position.y)
	level.call("try_toggle_dimension")
	await _frames(3)
	await _go(ira, Vector3(7.2, 0, -20.3))
	_quiet(level)
	level.call("try_interact")
	check(level.call("lamps_lit") == 2, "quest 2: lamp 2 lit")
	_quiet(level)
	check(level.call("try_toggle_dimension"), "quest 2: C again on roof 3")
	await _run_jump(ira, Vector3(7.2, 0, -23.0), func(i: Ira) -> bool: return i.global_position.z < -21.3)
	await _climb_if_hanging(ira)
	check(absf(ira.global_position.y - 6.2) < 0.15, "quest 2: up onto the ink crate (real in 2D) (y = %.2f)" % ira.global_position.y)
	await _run_jump(ira, Vector3(7.2, 0, -25.0), func(i: Ira) -> bool: return i.global_position.z < -22.9)
	await _climb_if_hanging(ira)
	check(absf(ira.global_position.y - 8.0) < 0.15, "quest 2: from the crate onto roof 4 (y = %.2f)" % ira.global_position.y)
	level.call("try_toggle_dimension")
	await _frames(3)
	await _go(ira, Vector3(3.2, 0, -25.0))
	_quiet(level)
	level.call("try_interact")
	var ok: bool = level.call("quests_done") == 2
	check(ok, "quest 2 done: all three lamps lit")
	_quiet(level)
	rig.yaw = 0.0
	return ok


func _play_kites(level: Node3D, ira: Ira, rig: CameraRig) -> bool:
	rig.yaw = -PI / 2.0  # look east, over the gap
	await _go(ira, Vector3(6.6, 0, 4.0))
	_quiet(level)
	var blob: VismritiBlob = level.get_node("Kites/BridgeBlob") as VismritiBlob
	Engine.time_scale = 4.0
	for i: int in 3000:
		await get_tree().process_frame
		if absf(blob.global_position.x - 14.0) < 0.4:
			break
	Engine.time_scale = 1.0
	check(level.call("try_squash") and blob.is_squashed(), "quest 3: F squashes the blob over the gap into a plank")
	var hops: Array[float] = [6.75, blob.global_position.x + 4.0]
	await _run_hops(ira, Vector3(23.5, 0, 4.0), hops)
	await _frames(3)
	check(ira.is_on_floor() and ira.global_position.x > 21.0 and ira.global_position.y > -0.2, "quest 3: ran across the plank to the kite roof (x = %.1f)" % ira.global_position.x)
	_quiet(level)
	check(level.get("portals_unlocked"), "quest 3: Surang-Keeda joins")
	await _go(ira, Vector3(24.2, 0, 2.0))
	_quiet(level)
	check(level.call("try_interact") and level.call("carried") is PaperCrate, "quest 3: T picks up a crate")
	var portals: SurangPortals = level.get_node("SurangPortals") as SurangPortals
	var panel_crate: Node3D = level.get_node("Kites/PanelCrate") as Node3D
	var panel_pen: Node3D = level.get_node("Kites/PanelPen") as Node3D
	check(portals.place(0, panel_crate.global_position + Vector3(0, 0, 5), Vector3.FORWARD), "quest 3: Q puts portal A on the purple panel by the crates")
	check(portals.place(1, panel_pen.global_position + Vector3(-5, 0, 0), Vector3.RIGHT), "quest 3: E puts portal B on the panel high inside the pen")
	await _go(ira, Vector3(25.5, 0, 1.4))
	await _go(ira, Vector3(25.5, 0, 0.6))
	level.call("try_interact")
	var switch: PressureSwitch = level.get_node("Kites/Switch") as PressureSwitch
	for i: int in 240:
		await get_tree().physics_frame
		if switch.is_pressed():
			break
	var kite1: TangledKite = level.get_node("Kites/Kite1") as TangledKite
	check(switch.is_pressed() and kite1.is_low, "quest 3: the crate went through the portals onto the switch: kite 1 comes down")
	await _go(ira, Vector3(26.0, 0, 5.0))
	await _go(ira, Vector3(30.6, 0, 5.0))
	_quiet(level)
	level.call("try_interact")
	check(level.call("kites_freed") == 1, "quest 3: T frees kite 1")
	var panel_blob: Node3D = level.get_node("Kites/PanelBlob") as Node3D
	var panel_tank: Node3D = level.get_node("Kites/PanelTank") as Node3D
	portals.place(0, panel_blob.global_position + Vector3(5, 0, 0), Vector3.LEFT)
	portals.place(1, panel_tank.global_position + Vector3(-5, 0, 0), Vector3.RIGHT)
	await _go(ira, Vector3(25.0, 0, 8.6))
	var blob2: VismritiBlob = level.get_node("Kites/Blob2") as VismritiBlob
	Engine.time_scale = 6.0
	for i: int in 3000:
		await get_tree().process_frame
		if blob2.is_gone():
			break
	Engine.time_scale = 1.0
	check(blob2.is_gone(), "quest 3: the blob walked into portal A, fell out of B into the water tank")
	_quiet(level)
	await _go(ira, Vector3(29.6, 0, 8.0))
	_quiet(level)
	level.call("try_interact")
	var ok: bool = level.call("quests_done") == 3
	check(ok, "quest 3 done: both kites free")
	_quiet(level)
	return ok


func _play_finale(level: Node3D, ira: Ira, rig: CameraRig, loaded: Array[String]) -> bool:
	rig.yaw = 0.0
	await _go(ira, Vector3(26.7, 0, 4.0))
	await _go(ira, Vector3(26.7, 0, -1.6))
	await _go(ira, Vector3(26.7, 0, -12.6), 800)
	await _go(ira, Vector3(28.5, 0, -16.0))
	await _frames(3)
	_quiet(level)
	check(level.call("in_seam_zone"), "finale: over the thread bridge to the tall roof")
	check(level.call("try_seam"), "finale: R - the other world, where the bridge is whole")
	await _settle()
	await _go(ira, Vector3(28.5, 0, -30.6), 800)
	check(ira.global_position.z < -29.0 and ira.global_position.y > -0.2, "finale: across the bridge (z = %.1f)" % ira.global_position.z)
	check(level.call("try_seam"), "finale: R - back, where the gate is open")
	await _settle()
	await _go(ira, Vector3(28.5, 0, -37.7), 600)
	await _frames(6)
	var done: bool = level.call("is_chapter_complete")
	check(done, "finale: through the gate into the Gehra-Keeda: Chapter 1 complete")
	Engine.time_scale = 4.0
	for i: int in 600:
		await get_tree().process_frame
		if not loaded.is_empty():
			break
	Engine.time_scale = 1.0
	check(loaded == ["res://scenes/levels/tunnel.tscn"], "finale: on to the tunnel ride %s" % [loaded])
	return done


## Ira walks (real movement) to `to` (in 2D: along the side view only). True when she got there.
func _go(ira: Ira, to: Vector3, max_frames: int = 600) -> bool:
	for i: int in max_frames:
		var gap: Vector3 = to - ira.global_position
		gap.y = 0.0
		var dist: float = gap.length()
		if DimensionManager.is_flat():
			dist = absf(gap.dot(_right_of(ira)))
		if dist < 0.15:
			await _stop(ira)
			return true
		var input: Vector2 = _input_toward(ira, to) * (1.0 if dist > 0.8 else 0.45)
		ira.move_with_input(input, false, 1.0 / 60.0)
		await get_tree().physics_frame
	return false


## Runs toward `to` and jumps once `jump_now` says so; returns after landing.
func _run_jump(ira: Ira, to: Vector3, jump_now: Callable, long: bool = false) -> void:
	var jumped: bool = false
	for i: int in 240:
		var jump: bool = not jumped and ira.is_on_floor() and bool(jump_now.call(ira))
		ira.move_with_input(_input_toward(ira, to), jump, 1.0 / 60.0, long)
		jumped = jumped or jump
		await get_tree().physics_frame
		if ira.is_hanging():
			return
		if jumped and i > 8 and ira.is_on_floor():
			break
	await _go(ira, to, 120)


## Runs toward `to`, jumping every time she passes the next x in `hops`.
func _run_hops(ira: Ira, to: Vector3, hops: Array[float]) -> void:
	var next: int = 0
	for i: int in 400:
		var jump: bool = next < hops.size() and ira.is_on_floor() and ira.global_position.x > hops[next]
		if jump:
			next += 1
		ira.move_with_input(_input_toward(ira, to), jump, 1.0 / 60.0)
		await get_tree().physics_frame
		if next >= hops.size() and ira.is_on_floor() and ira.global_position.x > to.x - 1.0:
			break


func _climb_if_hanging(ira: Ira) -> void:
	for i: int in 30:
		if ira.is_hanging():
			break
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame
	if ira.is_hanging():
		ira.move_with_input(Vector2.ZERO, true, 1.0 / 60.0)  # SPACE: climb
	for i: int in 40:
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame


## Walks toward `toward` until she bumps into something (a wall) and stops.
func _walk_into_wall(ira: Ira, toward: Vector3) -> void:
	var still: int = 0
	for i: int in 300:
		var before: Vector3 = ira.global_position
		ira.move_with_input(_input_toward(ira, toward), false, 1.0 / 60.0)
		await get_tree().physics_frame
		still = still + 1 if ira.global_position.distance_to(before) < 0.004 else 0
		if still >= 4:
			break
	await _stop(ira)


func _stop(ira: Ira) -> void:
	for i: int in 12:
		ira.move_with_input(Vector2.ZERO, false, 1.0 / 60.0)
		await get_tree().physics_frame


func _right_of(ira: Ira) -> Vector3:
	var yaw: float = ira.view_yaw()
	return Vector3(cos(yaw), 0.0, -sin(yaw))


## The WASD input that walks Ira toward `to`, seen from the camera.
func _input_toward(ira: Ira, to: Vector3) -> Vector2:
	var d: Vector3 = to - ira.global_position
	d.y = 0.0
	if d.length() < 0.001:
		return Vector2.ZERO
	d = d.normalized()
	var yaw: float = ira.view_yaw()
	var input: Vector2 = Vector2(d.dot(Vector3(cos(yaw), 0.0, -sin(yaw))), d.dot(Vector3(-sin(yaw), 0.0, -cos(yaw))))
	if DimensionManager.is_flat():
		input = Vector2(signf(input.x) if absf(input.x) > 0.05 else 0.0, 0.0)
	return input.normalized() if input.length() > 1.0 else input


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
	query.collision_mask = ira.collision_mask  # what is solid for her (not camera-only shapes)
	query.exclude = [ira.get_rid()]
	return not ira.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
