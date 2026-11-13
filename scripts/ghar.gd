extends Node3D
## Level "Ghar": counts the stars, keeps the HUD up to date and turns the Aayam Chakra dial (C).
##
## Dev helper: `godot --path . -- --screenshot=/tmp/shot.png [--flat]` saves a screenshot after
## ~1.5 s and quits (--flat switches to 2D first). `godot --path . -- --fps-report` plays for ~6 s,
## then prints the lowest and average FPS and quits.

@onready var _hud: Hud = $Hud
@onready var _ira: Ira = $Ira

var _stars_total: int = 0
var _stars_collected: int = 0
var _screenshot_path: String = ""
var _frames: int = 0
var _fps_report: bool = false
var _fps_samples: Array[float] = []


func _ready() -> void:
	DimensionManager.reset()
	for node: Node in get_tree().get_nodes_in_group("stars"):
		var star: Star = node as Star
		if star == null:
			continue
		_stars_total += 1
		star.collected.connect(_on_star_collected)
	_hud.ira = _ira
	_hud.set_stars(0, _stars_total)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			_screenshot_path = arg.trim_prefix("--screenshot=")
		elif arg == "--fps-report":
			_fps_report = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("dimension"):
		DimensionManager.toggle_flat()


func _process(delta: float) -> void:
	if _fps_report:
		_measure_fps(delta)
	if _screenshot_path.is_empty():
		return
	_frames += 1
	if _frames == 20 and "--flat" in OS.get_cmdline_user_args():
		DimensionManager.toggle_flat()
	if _frames == 90:
		get_viewport().get_texture().get_image().save_png(_screenshot_path)
		get_tree().quit()


## Skips the first 2 s (loading, shader compiles), then samples 1/delta for ~4 s.
func _measure_fps(delta: float) -> void:
	_frames += 1
	if _frames > 120 and delta > 0.0:
		_fps_samples.append(1.0 / delta)
	if _fps_samples.size() >= 240:
		var total: float = 0.0
		for fps: float in _fps_samples:
			total += fps
		_fps_samples.sort()
		var low: float = _fps_samples[_fps_samples.size() / 100]  # 1% low, ignores one odd frame
		print("FPS average %.1f, 1%% low %.1f, max %.1f" % [total / _fps_samples.size(), low, _fps_samples[-1]])
		get_tree().quit()


func _on_star_collected() -> void:
	_stars_collected += 1
	_hud.set_stars(_stars_collected, _stars_total)
