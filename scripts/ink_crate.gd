class_name InkCrate
extends StaticBody3D
## A crate drawn in ink (Quest 2's twist). Real only in 2D: solid and standable in the side view;
## in 3D it vanishes (just a faint ghost of lines, and no collider). Ira can never fold flat into
## one (Ira.can_go_flat checks the "ink_objects" group).

@export var size: Vector3 = Vector3(1.4, 1.6, 1.4)

var _kit: PaperProps = PaperProps.new()
var _shape: CollisionShape3D
var _look: Node3D


func _ready() -> void:
	add_to_group("ink_objects")
	collision_layer = 1
	collision_mask = 0
	_shape = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = size
	_shape.shape = box_shape
	add_child(_shape)
	_look = _kit.node(self, Vector3.ZERO)
	var ink: Color = Color(0.45, 0.25, 0.85)
	var fill: MeshInstance3D = _kit.box(_look, size * 0.98, Vector3.ZERO, Color(0.85, 0.8, 0.98), 0.4, false)
	var see_through: StandardMaterial3D = (fill.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	see_through.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	see_through.albedo_color.a = 0.55
	fill.material_override = see_through
	var h: Vector3 = size * 0.5
	for a: int in 3:  # the 12 inked edges
		for s1: float in [-1.0, 1.0]:
			for s2: float in [-1.0, 1.0]:
				var edge: Vector3 = Vector3(0.05, 0.05, 0.05)
				var at: Vector3 = Vector3.ZERO
				match a:
					0:
						edge.x = size.x
						at = Vector3(0, h.y * s1, h.z * s2)
					1:
						edge.y = size.y
						at = Vector3(h.x * s1, 0, h.z * s2)
					_:
						edge.z = size.z
						at = Vector3(h.x * s1, h.y * s2, 0)
				_kit.box(_look, edge, at, ink, 1.2, false)
	_kit.box(_look, Vector3(size.x * 0.9, 0.05, 0.03), Vector3(0, 0, h.z + 0.01), ink, 1.2, false).rotation.z = atan2(size.y, size.x)  # an X drawn on the front
	_kit.box(_look, Vector3(size.x * 0.9, 0.05, 0.03), Vector3(0, 0, h.z + 0.01), ink, 1.2, false).rotation.z = -atan2(size.y, size.x)
	DimensionManager.dimension_changed.connect(_on_dimension_changed)
	_apply(DimensionManager.is_flat())


func is_solid() -> bool:
	return not _shape.disabled


## The crate's box in world space.
func box() -> AABB:
	return AABB(global_position - size * 0.5, size)


func _on_dimension_changed(_old_dim: DimensionSystem.Dim, _new_dim: DimensionSystem.Dim) -> void:
	_apply(DimensionManager.is_flat())


func _apply(flat: bool) -> void:
	_shape.disabled = not flat
	_look.visible = true
	_look.scale = Vector3.ONE if flat else Vector3.ONE * 0.98
	for part: Node in _look.get_children():
		var mesh: MeshInstance3D = part as MeshInstance3D
		if mesh != null:
			mesh.transparency = 0.0 if flat else 0.88  # 3D: only a faint ghost is left
