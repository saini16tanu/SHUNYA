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
@onready var _hint_row: HBoxContainer = $Hint/Row

var _hint_raw: String = ""
@onready var _fps: Label = $Fps
@onready var _task: Label = $Task
@onready var _memory: Control = $Memory
@onready var _memory_doodle: MemoryDoodle = $Memory/Rows/Doodle
@onready var _memory_text: Label = $Memory/Rows/Text

var _memory_tween: Tween
var _prompt: PanelContainer
var _prompt_row: HBoxContainer
var _prompt_raw: String = ""


## The small paper prompt near the bottom for what T would do here ("{T} Ring the bell").
## Empty hides it.
func show_prompt(text: String) -> void:
	if text == _prompt_raw:
		return
	_prompt_raw = text
	if _prompt == null:
		_prompt = PanelContainer.new()
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(1, 0.98, 0.93, 0.95)
		style.border_color = Color(0.294, 0.247, 0.333)
		style.set_border_width_all(3)
		style.set_corner_radius_all(6)
		style.set_content_margin_all(8)
		_prompt.add_theme_stylebox_override("panel", style)
		_prompt.anchor_left = 0.5
		_prompt.anchor_right = 0.5
		_prompt.anchor_top = 0.72
		_prompt.anchor_bottom = 0.72
		_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_prompt_row = HBoxContainer.new()
		_prompt_row.add_theme_constant_override("separation", 6)
		_prompt.add_child(_prompt_row)
		add_child(_prompt)
	for child: Node in _prompt_row.get_children():
		_prompt_row.remove_child(child)
		child.queue_free()
	for part: Array in hint_parts(text):
		_prompt_row.add_child(_key_cap(str(part[1])) if bool(part[0]) else _hint_label(str(part[1])))
	_prompt.visible = not text.is_empty()
	_prompt.reset_size()


func prompt_text() -> String:
	return _prompt_raw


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
func show_memory(text: String, doodle: String, seconds: float = 3.2, line_id: String = "") -> void:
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
	Voice.say("Ira", text, line_id)


func memory_text() -> String:
	return _memory_text.text if _memory.visible else ""


## An empty text hides the hint. Keys written as {X}, {SPACE}, {SHIFT} ... show as little paper
## keyboard keys.
func show_hint(text: String) -> void:
	_hint_raw = text
	Story.note_hint(text)
	_hint.visible = not text.is_empty()
	for child: Node in _hint_row.get_children():
		_hint_row.remove_child(child)  # out at once, so the tag measures only the new text
		child.queue_free()
	for part: Array in hint_parts(text):
		_hint_row.add_child(_key_cap(str(part[1])) if bool(part[0]) else _hint_label(str(part[1])))
	_hint.reset_size()
	_center_hint.call_deferred()


## Keeps the hint tag in the middle of the screen however wide its keys make it.
func _center_hint() -> void:
	_hint.reset_size()
	_hint.position.x = (get_viewport().get_visible_rect().size.x - _hint.size.x) * 0.5


func hint_text() -> String:
	return _hint_raw if _hint.visible else ""


## Splits "Press {X} to zip" into [[false, "Press"], [true, "X"], [false, "to zip"]].
static func hint_parts(text: String) -> Array[Array]:
	var parts: Array[Array] = []
	var rest: String = text
	while not rest.is_empty():
		var open: int = rest.find("{")
		var close: int = rest.find("}", open) if open >= 0 else -1
		if open < 0 or close < 0:
			parts.append([false, rest.strip_edges()])
			break
		if open > 0 and not rest.substr(0, open).strip_edges().is_empty():
			parts.append([false, rest.substr(0, open).strip_edges()])
		parts.append([true, rest.substr(open + 1, close - open - 1)])
		rest = rest.substr(close + 1)
	return parts


func _hint_label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(0.54, 0.31, 0.85))
	label.add_theme_font_size_override("font_size", 20)
	return label


## A small paper keyboard key with an ink border and a thicker bottom edge.
func _key_cap(key: String) -> PanelContainer:
	var cap: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1)
	style.border_color = Color(0.294, 0.247, 0.333)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 4
	style.set_corner_radius_all(5)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 0
	style.content_margin_bottom = 1
	cap.add_theme_stylebox_override("panel", style)
	var label: Label = Label.new()
	label.text = key
	label.add_theme_color_override("font_color", Color(0.294, 0.247, 0.333))
	label.add_theme_font_size_override("font_size", 16)
	cap.add_child(label)
	return cap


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
