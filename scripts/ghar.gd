extends Node3D
## Level "Ghar" (outdoors, the first forgotten world): counts the Yaadein (memory pages), keeps
## the HUD up to date and turns the Aayam Chakra dial (C). Vismriti eats at the edges (visual only).

@onready var _hud: Hud = $Hud
@onready var _ira: Ira = $Ira

var _yaadein_total: int = 0
var _yaadein_collected: int = 0


func _ready() -> void:
	DimensionManager.reset()
	for node: Node in get_tree().get_nodes_in_group("yaadein"):
		var yaad: Yaad = node as Yaad
		if yaad == null:
			continue
		_yaadein_total += 1
		yaad.collected.connect(_on_yaad_collected)
	_hud.ira = _ira
	_hud.set_yaadein(0, _yaadein_total)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("dimension"):
		DimensionManager.toggle_flat()


func _on_yaad_collected() -> void:
	_yaadein_collected += 1
	_hud.set_yaadein(_yaadein_collected, _yaadein_total)
