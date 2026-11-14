class_name ChaiKettle
extends Node3D
## The chaiwala's lost kettle (Quest 1). T picks it up; Ira carries it (even through Tez-Keeda)
## back to the chai stall, where T puts it back.

var carried: bool = false
var interact: Interactable
var _kit: PaperProps = PaperProps.new()


func _ready() -> void:
	add_to_group("kettles")
	var look: Node3D = _kit.node(self, Vector3.ZERO)
	_kit.cylinder(look, 0.2, 0.26, 0.38, Vector3(0, 0.19, 0), Color(0.78, 0.78, 0.82))
	_kit.cylinder(look, 0.08, 0.2, 0.12, Vector3(0, 0.44, 0), Color(0.78, 0.78, 0.82))
	_kit.sphere(look, 0.05, Vector3(0, 0.53, 0), PaperProps.DARK_BROWN)
	_kit.cylinder(look, 0.035, 0.05, 0.3, Vector3(0.3, 0.3, 0), Color(0.78, 0.78, 0.82)).rotation.z = -0.9  # spout
	var handle: MeshInstance3D = _kit.cylinder(look, 0.2, 0.2, 0.03, Vector3(0, 0.55, 0), PaperProps.DARK_BROWN, 0.0, false, 16)
	handle.rotation.x = PI / 2.0
	_kit.sphere(look, 0.12, Vector3(0, 0.7, 0), Color(0.66, 0.4, 1.0), 2.0, false)  # a little glow so it is easy to spot
	interact = Interactable.new()
	interact.prompt = "Pick up the kettle"
	interact.radius = 1.6
	add_child(interact)


func pick_up() -> void:
	carried = true
	interact.enabled = false


func put_down(at: Vector3) -> void:
	carried = false
	global_position = at
	interact.enabled = true
