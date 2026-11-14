class_name PressureSwitch
extends Area3D
## A round paper pressure plate on a roof (Quest 3). Pressed while a crate (or Ira) rests on it.

signal toggled(on: bool)

@export var radius: float = 0.8

var _inside: Array[Node3D] = []
var _kit: PaperProps = PaperProps.new()
var _plate: MeshInstance3D


func _ready() -> void:
	collision_mask = 1
	monitorable = false
	var holder: CollisionShape3D = CollisionShape3D.new()
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = radius
	shape.height = 0.6
	holder.shape = shape
	holder.position = Vector3(0, 0.3, 0)
	add_child(holder)
	_kit.cylinder(self, radius + 0.1, radius + 0.1, 0.06, Vector3(0, 0.03, 0), PaperProps.DARK_BROWN, 0.0, true, 24)
	_plate = _kit.cylinder(self, radius, radius, 0.1, Vector3(0, 0.09, 0), PaperProps.RED, 0.6, true, 24)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func is_pressed() -> bool:
	return not _inside.is_empty()


func _on_enter(body: Node3D) -> void:
	if not (body is PaperCrate or body is Ira) or body in _inside:
		return
	_inside.append(body)
	if _inside.size() == 1:
		_plate.position.y = 0.05
		_plate.material_override = _kit.material(PaperProps.OLIVE, 0.8)
		Sound.play("click", 0.7)
		toggled.emit(true)


func _on_exit(body: Node3D) -> void:
	if not body in _inside:
		return
	_inside.erase(body)
	if _inside.is_empty():
		_plate.position.y = 0.09
		_plate.material_override = _kit.material(PaperProps.RED, 0.6)
		toggled.emit(false)
