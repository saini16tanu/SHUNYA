@tool
class_name PaperBlock
extends StaticBody3D
## A block of folded paper: cream card with an ink outline, and a box collider of the same size.
## Floors, platforms and walls are all PaperBlocks: change `size` and `paper_color` in the
## Inspector (it updates live in the editor, thanks to @tool).

const PAPER: StandardMaterial3D = preload("res://art/paper.tres")
const INK_HULL: Material = preload("res://art/ink_hull.tres")
const INK_WIDTH: float = 0.03

@export var size: Vector3 = Vector3(2.0, 1.0, 2.0):
	set(value):
		size = value
		if is_node_ready():
			_rebuild()
@export var paper_color: Color = Color(1.0, 0.98, 0.94):
	set(value):
		paper_color = value
		if is_node_ready():
			_rebuild()
## Off = an invisible collider (a prop drawn on top shows what it is, e.g. a round water tank).
@export var show_box: bool = true:
	set(value):
		show_box = value
		if is_node_ready():
			_rebuild()

# Made in code and never saved into the scene (no owner), so the .tscn stays small.
var _mesh: MeshInstance3D
var _hull: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_hull = MeshInstance3D.new()
	_hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shape = CollisionShape3D.new()
	add_child(_mesh)
	add_child(_hull)
	add_child(_shape)
	_rebuild()


func _rebuild() -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	_mesh.mesh = box
	var material: StandardMaterial3D = PAPER.duplicate() as StandardMaterial3D
	material.albedo_color = paper_color
	_mesh.material_override = material
	var hull: BoxMesh = BoxMesh.new()
	hull.size = size + Vector3.ONE * INK_WIDTH * 2.0
	_hull.mesh = hull
	_hull.material_override = INK_HULL
	_mesh.visible = show_box
	_hull.visible = show_box
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	_shape.shape = shape
