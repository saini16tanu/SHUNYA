class_name Hud
extends CanvasLayer
## Paper HUD: YAADEIN (memory pages), TELEPORT and DIMENSION, a TASK line, a tutorial hint tag at
## the top, and the memory flash (a little paper drawing + Ira's spoken line) for each Yaad.
## The level tells it the page count and the hint; it reads the teleport state from Ira and the
## dimension from DimensionManager every frame. F3 shows/hides a small FPS counter.

var ira: Ira

@onready var _yaadein: Label = $Panel/Row/Yaadein
@onready var _teleport: Label = $Panel/Row/Teleport
@onready var _dimension: Label = $Panel/Row/Dimension
@onready var _hint: Control = $Hint
@onready var _hint_text: Label = $Hint/Text
@onready var _fps: Label = $Fps
@onready var _task: Label = $Task
@onready var _memory: Control = $Memory
@onready var _memory_doodle: MemoryDoodle = $Memory/Rows/Doodle
@onready var _memory_text: Label = $Memory/Rows/Text

var _memory_tween: Tween


func set_yaadein(collected: int, total: int) -> void:
	_yaadein.text = "YAADEIN %d/%d" % [collected, total]


## Ira's room has no memory pages to collect.
func show_yaadein(shown: bool) -> void:
	_yaadein.visible = shown


## The current goal, e.g. "TASK: Find your 8 Yaadein (6/8)". Empty hides it.
func set_task(text: String) -> void:
	_task.text = text
	_task.visible = not text.is_empty()
	if not text.is_empty():
		Story.set_task(text)  # the Diary shows it too


func task_text() -> String:
	return _task.text if _task.visible else ""


static func yaadein_task(collected: int, total: int) -> String:
	return "TASK: Find your %d Yaadein (%d/%d)" % [total, collected, total]


## A quick paper drawing of the memory pops up for a few seconds; Ira says the line.
func show_memory(text: String, doodle: String, seconds: float = 3.2) -> void:
	_memory_text.text = text
	_memory_doodle.doodle = doodle
	_memory.visible = true
	_memory.pivot_offset = _memory.size * 0.5
	_memory.scale = Vector2(0.6, 0.6)
	_memory.modulate.a = 0.0
	if _memory_tween != null and _memory_tween.is_valid():
		_memory_tween.kill()
	_memory_tween = create_tween()
	_memory_tween.set_parallel()
	_memory_tween.tween_property(_memory, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_memory_tween.tween_property(_memory, "modulate:a", 1.0, 0.2)
	_memory_tween.chain().tween_interval(seconds)
	_memory_tween.chain().tween_property(_memory, "modulate:a", 0.0, 0.5)
	_memory_tween.chain().tween_callback(_memory.hide)
	Voice.say("Ira", text)


func memory_text() -> String:
	return _memory_text.text if _memory.visible else ""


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
