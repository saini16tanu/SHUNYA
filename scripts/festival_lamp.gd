class_name FestivalLamp
extends Node3D
## A festival lamp (akash kandil) on a bamboo pole (Quest 2). Dark and grey while Vismriti has the
## roof; T lights it: a warm glow (emission only, no light) and a soft chime.

signal lit_up(lamp: FestivalLamp)

var lit: bool = false
var interact: Interactable
var _kit: PaperProps = PaperProps.new()
var _lantern: Node3D
var _panes: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group("festival_lamps")
	_kit.cylinder(self, 0.05, 0.07, 2.2, Vector3(0, 1.1, 0), PaperProps.WOOD)
	_kit.box(self, Vector3(0.6, 0.05, 0.05), Vector3(0.25, 2.15, 0), PaperProps.WOOD)
	_lantern = _kit.node(self, Vector3(0.5, 1.75, 0))
	for k: int in 4:  # a star-shaped paper lantern
		var pane: MeshInstance3D = _kit.prism(_lantern, Vector3(0.38, 0.45, 0.38), Vector3.ZERO, Color(0.45, 0.42, 0.48))
		pane.rotation = Vector3(0, k * PI / 4.0, PI if k % 2 == 1 else 0.0)
		_panes.append(pane)
	for k: int in 3:
		_kit.box(_lantern, Vector3(0.04, 0.3, 0.01), Vector3(-0.08 + k * 0.08, -0.38, 0), PaperProps.MUSTARD, 0.0, false)
	interact = Interactable.new()
	interact.prompt = "Light the lamp"
	interact.radius = 2.0
	interact.position = Vector3(0.3, 1.0, 0)
	add_child(interact)
	interact.used.connect(light)


func light() -> void:
	if lit:
		return
	light_silently()
	Sound.play("lamp")
	lit_up.emit(self)


## Lit without a sound or a signal (a saved game coming back).
func light_silently() -> void:
	lit = true
	interact.enabled = false
	for pane: MeshInstance3D in _panes:
		pane.remove_meta("colour_material")
		pane.material_override = _kit.material(Color(1.0, 0.7, 0.35), 2.6, true)


func _process(delta: float) -> void:
	_lantern.rotation.y += delta * (0.8 if lit else 0.15)
