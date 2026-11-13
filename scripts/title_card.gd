class_name TitleCard
extends CanvasLayer
## A big paper card in the middle of the screen: a place name on arrival ("Universe 1 - Patang Nagar"), or the
## chapter end card. With `seconds` > 0 it fades away by itself; with 0 it stays (and `dim` darkens
## the game behind it).

@onready var _dim: ColorRect = $Dim
@onready var _card: Control = $Center/Card
@onready var _title: Label = $Center/Card/Rows/Title
@onready var _subtitle: Label = $Center/Card/Rows/Subtitle
@onready var _footer: Label = $Center/Card/Rows/Footer

var _tween: Tween


func _ready() -> void:
	visible = false


func show_card(title: String, subtitle: String, seconds: float = 3.0, dim: bool = false, footer: String = "") -> void:
	_title.text = title
	_subtitle.text = subtitle
	_footer.text = footer
	_footer.visible = not footer.is_empty()
	_dim.visible = dim
	visible = true
	_card.modulate.a = 0.0
	_dim.modulate.a = 0.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_card, "modulate:a", 1.0, 0.6)
	_tween.parallel().tween_property(_dim, "modulate:a", 1.0, 0.8)
	if seconds > 0.0:
		_tween.tween_interval(seconds)
		_tween.tween_property(_card, "modulate:a", 0.0, 0.8)
		_tween.tween_callback(hide)


func hide_now() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	visible = false


func is_showing() -> bool:
	return visible


func title_text() -> String:
	return _title.text


func _process(_delta: float) -> void:
	if visible:
		_footer.modulate.a = 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.005)
