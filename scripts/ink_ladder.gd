class_name InkLadder
extends Node3D
## A ladder drawn in ink on a wall panel (Quest 2). In 3D it is only a drawing: nothing to hold.
## In 2D (Aayam Chakra) ink drawings become real: standing in front of it in the side view, W climbs
## up, S down (Ira.ladder_here). The drawing faces the node's +Z; the side view must look at it
## (depth axis along its Z). Origin at the bottom middle. The panel itself has no collider.

@export var height: float = 3.4
@export var width: float = 0.9

var _kit: PaperProps = PaperProps.new()
var _ink: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group("ink_ladders")
	var panel: MeshInstance3D = _kit.box(self, Vector3(width + 0.5, height + 0.3, 0.06), Vector3(0, (height + 0.3) * 0.5, -0.05), Color(0.93, 0.88, 0.8), 0.0, true, true)
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink: Color = Color(0.22, 0.18, 0.28)
	for side: float in [-1.0, 1.0]:
		_ink.append(_kit.box(self, Vector3(0.06, height, 0.02), Vector3(side * width * 0.5, height * 0.5, 0.0), ink, 0.0, false))
	for k: int in int(height / 0.4):
		_ink.append(_kit.box(self, Vector3(width, 0.05, 0.02), Vector3(0, 0.3 + k * 0.4, 0.0), ink, 0.0, false))
	DimensionManager.dimension_changed.connect(_on_dimension_changed)
	_on_dimension_changed(DimensionManager.current, DimensionManager.current)


func top_y() -> float:
	return global_position.y + height


func facing() -> Vector3:
	return global_basis.z.normalized()


## Is Ira (feet at `feet`, 2D depth axis `depth_axis`) in front of the ladder in the side view?
func holds(feet: Vector3, depth_axis: Vector3) -> bool:
	if depth_axis == Vector3.ZERO or absf(depth_axis.dot(facing())) < 0.9:
		return false
	var right: Vector3 = global_basis.x.normalized()
	if absf((feet - global_position).dot(right)) > width * 0.5 + 0.15:
		return false
	if feet.y < global_position.y - 0.3 or feet.y > top_y() + 0.1:
		return false
	var depth: float = (global_position - feet).dot(depth_axis)  # >0: behind her plane
	return depth >= -DimensionSystem.FLAT_FRONT and depth <= DimensionSystem.FLAT_BEHIND


## In 2D the ink glows purple a little: it is real now.
func _on_dimension_changed(_old_dim: DimensionSystem.Dim, _new_dim: DimensionSystem.Dim) -> void:
	var real: bool = DimensionManager.is_flat()
	for part: MeshInstance3D in _ink:
		part.material_override = _kit.material(Color(0.55, 0.3, 0.95) if real else Color(0.22, 0.18, 0.28), 1.2 if real else 0.0, false)
