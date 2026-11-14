class_name PaperNeighbour
extends Node3D
## A paper cutout neighbour on the rooftops. While Vismriti has their part of Patang Nagar they are
## grey and have forgotten everyone; when their quest is done they get their colours back and
## remember. T talks: the level plays `talk_forgot` or `talk_remember` from data/dialogue.json.

signal talked(neighbour: PaperNeighbour)

@export var display_name: String = "Neighbour"
@export var shirt: Color = PaperProps.RED
@export var talk_forgot: String = ""
@export var talk_remember: String = ""

var remembers: bool = false
var interact: Interactable
var _kit: PaperProps = PaperProps.new()
var _figure: Node3D


func _ready() -> void:
	add_to_group("neighbours")
	_figure = _kit.node(self, Vector3.ZERO)
	_kit.box(_figure, Vector3(0.12, 0.7, 0.04), Vector3(-0.12, 0.35, 0), PaperProps.SLATE.darkened(0.2))  # legs
	_kit.box(_figure, Vector3(0.12, 0.7, 0.04), Vector3(0.12, 0.35, 0), PaperProps.SLATE.darkened(0.2))
	_kit.box(_figure, Vector3(0.6, 0.65, 0.05), Vector3(0, 1.0, 0), shirt)  # kurta
	for side: float in [-1.0, 1.0]:
		var arm: MeshInstance3D = _kit.box(_figure, Vector3(0.12, 0.55, 0.04), Vector3(side * 0.38, 0.98, 0), shirt)
		arm.rotation.z = side * 0.25
	var head: MeshInstance3D = _kit.cylinder(_figure, 0.24, 0.24, 0.05, Vector3(0, 1.55, 0), Color(0.82, 0.62, 0.48), 0.0, true, 18)
	head.rotation.x = PI / 2.0
	_kit.cylinder(_figure, 0.26, 0.26, 0.04, Vector3(0, 1.66, -0.01), Color(0.15, 0.12, 0.12), 0.0, false, 18).rotation.x = PI / 2.0
	for side: float in [-1.0, 1.0]:
		_kit.sphere(_figure, 0.03, Vector3(side * 0.08, 1.58, 0.04), Color(0.15, 0.12, 0.12), 0.0, false)
	_kit.box(_figure, Vector3(0.12, 0.025, 0.02), Vector3(0, 1.47, 0.04), Color(0.5, 0.25, 0.25), 0.0, false)
	var tag: Label3D = _kit.label(self, display_name, Vector3(0, 2.0, 0), 34, PaperProps.CREAM)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	interact = Interactable.new()
	interact.prompt = "Talk to %s" % display_name
	interact.radius = 2.0
	interact.position = Vector3(0, 1.0, 0)
	add_child(interact)
	interact.used.connect(func() -> void: talked.emit(self))
	PaperGrey.set_grey(_figure, true)


func conversation() -> String:
	return talk_remember if remembers else talk_forgot


## Their quest is done: colour comes back and they remember.
func remember() -> void:
	if remembers:
		return
	remembers = true
	PaperGrey.set_grey(_figure, false)


func _process(_delta: float) -> void:
	_figure.rotation.z = sin(Time.get_ticks_msec() * 0.0015 + position.x) * (0.04 if remembers else 0.01)
