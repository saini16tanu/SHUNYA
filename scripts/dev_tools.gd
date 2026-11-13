extends Node
## Autoload "DevTools": command-line helpers for any scene (put them after `--`):
##   --screenshot=/path.png   save a screenshot and quit (after --frames=N frames, default 90)
##   --flat                   switch to 2D at frame 20
##   --fps-report             play ~6 s, print average / 1% low FPS, quit
##   --skip-opening           Ira's room: start after the opening scene
##   --auto-dialogue          dialogue lines move on by themselves
##   --quit-frames=N          quit cleanly after N frames (like Godot's --quit-after, see below)
##   --skip-intro / --skip-tutorial   outdoor level / room: start in free play
##
## Godot's own `--quit-after N` quits while music is still playing, and then reports "ObjectDB
## instances leaked at exit". Godot hides that flag from scripts, so (debug builds on macOS/Linux)
## DevTools reads the real command line with `ps` and silences all sound a few frames early.
## Example: godot --path . res://scenes/levels/ghar_room.tscn -- --auto-dialogue --screenshot=/tmp/a.png --frames=600

var _screenshot_path: String = ""
var _screenshot_frame: int = 90
var _fps_report: bool = false
var _frames: int = 0
var _fps_samples: Array[float] = []
var _quit_after: int = -1  ## Godot's own `--quit-after N`: silence the sound just before it
var _quit_frames: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_screenshot_path = value("screenshot")
	if not value("frames").is_empty():
		_screenshot_frame = value("frames").to_int()
	_fps_report = has_flag("fps-report")
	if not value("quit-frames").is_empty():
		_quit_frames = value("quit-frames").to_int()
	_quit_after = _engine_quit_after()
	set_process(not _screenshot_path.is_empty() or _fps_report or has_flag("flat") or _quit_after > 0 or _quit_frames > 0)


## True when `--name` was given after `--`.
func has_flag(flag: String) -> bool:
	return ("--" + flag) in OS.get_cmdline_user_args()


## The text after `--name=`, or "".
func value(flag: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + flag + "="):
			return arg.trim_prefix("--" + flag + "=")
	return ""


func _process(delta: float) -> void:
	_frames += 1
	if _quit_after > 0 and Engine.get_process_frames() >= _quit_after - 30:
		_quit_after = -1
		Sound.stop_all()
	if _quit_frames > 0 and _frames >= _quit_frames:
		_quit_frames = -1
		Sound.quit_game()
	if _frames == 20 and has_flag("flat"):
		DimensionManager.toggle_flat()
	if _fps_report:
		_measure_fps(delta)
	if _frames == _screenshot_frame and not _screenshot_path.is_empty():
		get_viewport().get_texture().get_image().save_png(_screenshot_path)
		Sound.quit_game()


## Skips the first 2 s (loading, shader compiles), then samples 1/delta for ~4 s.
func _measure_fps(delta: float) -> void:
	if _frames > 120 and delta > 0.0:
		_fps_samples.append(1.0 / delta)
	if _fps_samples.size() == 240:
		var total: float = 0.0
		for fps: float in _fps_samples:
			total += fps
		_fps_samples.sort()
		var low: float = _fps_samples[floori(_fps_samples.size() * 0.01)]  # 1% low, ignores one odd frame
		print("FPS average %.1f, 1%% low %.1f, max %.1f" % [total / _fps_samples.size(), low, _fps_samples[-1]])
		Sound.quit_game()


## The N of `--quit-after N` from the real process command line, or -1.
func _engine_quit_after() -> int:
	if not OS.is_debug_build() or not OS.get_name() in ["macOS", "Linux"]:
		return -1
	var output: Array = []
	if OS.execute("ps", ["-o", "args=", "-p", str(OS.get_process_id())], output) != 0 or output.is_empty():
		return -1
	var words: PackedStringArray = str(output[0]).split(" ", false)
	var at: int = words.find("--quit-after")
	return words[at + 1].to_int() if at >= 0 and at + 1 < words.size() else -1
