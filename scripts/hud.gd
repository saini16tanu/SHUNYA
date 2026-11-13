class_name Hud
extends CanvasLayer
## Paper HUD: YAADEIN (memory pages), TELEPORT and DIMENSION, plus a tutorial hint tag at the top.
## The level tells it the page count and the hint; it reads the teleport state from Ira and the
## dimension from DimensionManager every frame. F3 shows/hides a small FPS counter.

var ira: Ira

@onready var _yaadein: Label = $Panel/Row/Yaadein
@onready var _teleport: Label = $Panel/Row/Teleport
@onready var _dimension: Label = $Panel/Row/Dimension
@onready var _hint: Control = $Hint
@onready var _hint_text: Label = $Hint/Text
@onready var _fps: Label = $Fps


func set_yaadein(collected: int, total: int) -> void:
	_yaadein.text = "YAADEIN %d/%d" % [collected, total]


## Ira's room has no memory pages to collect.
func show_yaadein(shown: bool) -> void:
	_yaadein.visible = shown


## An empty text hides the hint.
func show_hint(text: String) -> void:
	_hint_text.text = text
	_hint.visible = not text.is_empty()


func hint_text() -> String:
	return _hint_text.text if _hint.visible else ""


func toggle_fps() -> void:
	_fps.visible = not _fps.visible


func is_fps_visible() -> bool:
	return _fps.visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fps"):
		toggle_fps()


func _process(_delta: float) -> void:
	if ira != null:
		_teleport.text = teleport_text(ira.teleport_cooldown_left, ira.teleport_unlocked)
	_dimension.text = "DIMENSION: " + DimensionManager.current_name()
	if _fps.visible:
		_fps.text = "FPS %d" % Engine.get_frames_per_second()


static func teleport_text(cooldown_left: float, unlocked: bool = true) -> String:
	if not unlocked:
		return "TELEPORT: LOCKED"
	if cooldown_left <= 0.0:
		return "TELEPORT: READY"
	return "TELEPORT: %.1fs" % cooldown_left
