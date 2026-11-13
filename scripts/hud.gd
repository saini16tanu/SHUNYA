class_name Hud
extends CanvasLayer
## Paper HUD: SITARE (stars), TELEPORT and DIMENSION. The level tells it the star count; it reads
## the teleport cooldown from Ira and the dimension from DimensionManager every frame.

var ira: Ira

@onready var _stars: Label = $Panel/Row/Stars
@onready var _teleport: Label = $Panel/Row/Teleport
@onready var _dimension: Label = $Panel/Row/Dimension


func set_stars(collected: int, total: int) -> void:
	_stars.text = "SITARE %d/%d" % [collected, total]


func _process(_delta: float) -> void:
	if ira != null:
		_teleport.text = teleport_text(ira.teleport_cooldown_left)
	_dimension.text = "DIMENSION: " + DimensionManager.current_name()


static func teleport_text(cooldown_left: float) -> String:
	if cooldown_left <= 0.0:
		return "TELEPORT: READY"
	return "TELEPORT: %.1fs" % cooldown_left
