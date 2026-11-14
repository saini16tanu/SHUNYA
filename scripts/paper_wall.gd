class_name PaperWall
extends StaticBody3D
## A wall on a rooftop, in one of two kinds (Quest 1, "The Chaiwala's lost kettle"):
##   PAPER - thin, light and see-through, with purple thread stitches. It blocks walking, but
##           Chhotu's Tez-Keeda (X) zips right through it (it is on Ira.PAPER_LAYER only).
##   STONE - thick grey bricks on the world layer: nothing goes through, not even Tez-Keeda.
## The box is `size`, centred on the node; walls stand on the roof, so put the node at half height.

@export var size: Vector3 = Vector3(0.2, 4.0, 4.0)
@export var stone: bool = false

var _kit: PaperProps = PaperProps.new()


func _ready() -> void:
	add_to_group("paper_walls")
	collision_layer = 1 if stone else Ira.PAPER_LAYER
	collision_mask = 0
	var holder: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	holder.shape = box
	add_child(holder)
	if stone:
		_build_stone()
	else:
		_build_paper()


func is_paper() -> bool:
	return not stone


func _build_stone() -> void:
	_kit.box(self, size, Vector3.ZERO, Color(0.55, 0.53, 0.56), 0.0, true, true)
	var long: bool = size.x > size.z
	var length: float = size.x if long else size.z
	var depth: float = size.z if long else size.x
	for row: int in int(size.y / 0.45):  # brick courses on both faces
		var y: float = -size.y * 0.5 + 0.45 * (row + 1)
		for face: float in [-1.0, 1.0]:
			var at: Vector3 = Vector3(0, y, (depth * 0.5 + 0.01) * face) if long else Vector3((depth * 0.5 + 0.01) * face, y, 0)
			_kit.box(self, Vector3(length, 0.03, 0.02) if long else Vector3(0.02, 0.03, length), at, Color(0.38, 0.36, 0.4), 0.0, false)
	_kit.box(self, Vector3(size.x + 0.12, 0.12, size.z + 0.12), Vector3(0, size.y * 0.5, 0), Color(0.45, 0.43, 0.47), 0.0, true)  # cap


func _build_paper() -> void:
	var sheet: MeshInstance3D = _kit.box(self, size, Vector3.ZERO, Color(0.99, 0.96, 0.88), 0.0, true)
	var light: StandardMaterial3D = (sheet.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.albedo_color.a = 0.45  # thin paper: you can see through it
	sheet.material_override = light
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var long: bool = size.x > size.z
	var length: float = size.x if long else size.z
	var thread: Color = Color(0.66, 0.4, 1.0)
	for k: int in int(length / 0.5):  # a running stitch of purple thread along the top and bottom
		for y: float in [size.y * 0.5 - 0.15, -size.y * 0.5 + 0.15]:
			var along: float = -length * 0.5 + 0.25 + k * 0.5
			var at: Vector3 = Vector3(along, y, 0) if long else Vector3(0, y, along)
			_kit.box(self, Vector3(0.25, 0.04, size.z + 0.02) if long else Vector3(size.x + 0.02, 0.04, 0.25), at, thread, 1.4, false)
	for face: float in [-1.0, 1.0]:  # a hint drawn on it: "zip through" arrows
		var at2: Vector3 = Vector3(0, 0.2, (size.z * 0.5 + 0.02) * face) if long else Vector3((size.x * 0.5 + 0.02) * face, 0.2, 0)
		var arrow: Label3D = _kit.label(self, ">>", at2, 90, thread.darkened(0.2))
		arrow.rotation.y = 0.0 if long else PI / 2.0
