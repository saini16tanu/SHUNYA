extends Node
## Autoload "DevTools": command-line helpers for any scene (put them after `--`):
##   --screenshot=/path.png   save a screenshot and quit (after --frames=N frames, default 90)
##   --flat                   switch to 2D at frame 20
##   --fps-report             play ~6 s, print average / 1% low FPS, quit
##   --skip-opening           Ira's room: start after the opening scene
##   --auto-dialogue          dialogue lines move on by themselves
## Example: godot --path . res://scenes/levels/ghar_room.tscn -- --auto-dialogue --screenshot=/tmp/a.png --frames=600

var _screenshot_path: String = ""
var _screenshot_frame: int = 90
var _fps_report: bool = false
var _frames: int = 0
var _fps_samples: Array[float] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_screenshot_path = value("screenshot")
	if not value("frames").is_empty():
		_screenshot_frame = value("frames").to_int()
	_fps_report = has_flag("fps-report")
	set_process(not _screenshot_path.is_empty() or _fps_report or has_flag("flat"))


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
	if _frames == 20 and has_flag("flat"):
		DimensionManager.toggle_flat()
	if _fps_report:
		_measure_fps(delta)
	if _frames == _screenshot_frame and not _screenshot_path.is_empty():
		get_viewport().get_texture().get_image().save_png(_screenshot_path)
		get_tree().quit()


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
		get_tree().quit()
