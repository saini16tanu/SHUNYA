class_name PaperProps
extends RefCounted
## A small kit for building paper-craft props from Godot shapes: flat colours, ink outlines and
## materials shared between props (one material per colour), so a whole street stays cheap.
##     var kit: PaperProps = PaperProps.new()
##     kit.box(parent, Vector3(1, 2, 1), Vector3(0, 1, 0), PaperProps.TERRACOTTA)

const INK: Material = preload("res://art/ink_outline.tres")
const PAPER_GRAIN: StandardMaterial3D = preload("res://art/paper.tres")

# SHUNYA's warm palette (same as Ira's concept sheet)
const DARK_BROWN: Color = Color(0.33, 0.22, 0.17)
const TERRACOTTA: Color = Color(0.8, 0.45, 0.32)
const OLIVE: Color = Color(0.47, 0.5, 0.28)
const RED: Color = Color(0.78, 0.22, 0.2)
const SLATE: Color = Color(0.4, 0.5, 0.64)
const MUSTARD: Color = Color(0.92, 0.7, 0.28)
const CREAM: Color = Color(0.98, 0.93, 0.84)
const WOOD: Color = Color(0.66, 0.47, 0.3)
const LEAF: Color = Color(0.35, 0.53, 0.29)
const LEAF_DARK: Color = Color(0.27, 0.43, 0.24)
const WINDOW_GLOW: Color = Color(1.0, 0.76, 0.42)

var _materials: Dictionary = {}


## A material for `color`. glow > 0 makes it shine (emission); outline adds the ink rim;
## grain uses the paper fibre texture (for big surfaces).
func material(color: Color, glow: float = 0.0, outline: bool = true, grain: bool = false) -> StandardMaterial3D:
	var key: String = "%s|%s|%s|%s" % [color.to_html(), glow, outline, grain]
	if _materials.has(key):
		return _materials[key]
	var made: StandardMaterial3D = (PAPER_GRAIN.duplicate() as StandardMaterial3D) if grain else StandardMaterial3D.new()
	made.albedo_color = color
	made.roughness = 1.0
	if glow > 0.0:
		made.emission_enabled = true
		made.emission = color
		made.emission_energy_multiplier = glow
	if outline:
		made.next_pass = INK
	_materials[key] = made
	return made


func mesh(parent: Node3D, shape: Mesh, at: Vector3, color: Color, glow: float = 0.0, outline: bool = true, grain: bool = false) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = shape
	part.material_override = material(color, glow, outline, grain)
	part.position = at
	parent.add_child(part)
	if glow > 0.0:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func box(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: float = 0.0, outline: bool = true, grain: bool = false) -> MeshInstance3D:
	var shape: BoxMesh = BoxMesh.new()
	shape.size = size
	return mesh(parent, shape, at, color, glow, outline, grain)


func cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, color: Color, glow: float = 0.0, outline: bool = true, sides: int = 16) -> MeshInstance3D:
	var shape: CylinderMesh = CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 1
	return mesh(parent, shape, at, color, glow, outline)


func sphere(parent: Node3D, radius: float, at: Vector3, color: Color, glow: float = 0.0, outline: bool = true) -> MeshInstance3D:
	var shape: SphereMesh = SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2.0
	shape.radial_segments = 12
	shape.rings = 6
	return mesh(parent, shape, at, color, glow, outline)


func prism(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: float = 0.0, outline: bool = true) -> MeshInstance3D:
	var shape: PrismMesh = PrismMesh.new()
	shape.size = size
	return mesh(parent, shape, at, color, glow, outline)


## A thin rod (rope, string, pole) from `a` to `b`.
func rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var shape: CylinderMesh = CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = a.distance_to(b)
	shape.radial_segments = 6
	shape.rings = 1
	var part: MeshInstance3D = mesh(parent, shape, (a + b) * 0.5, color, 0.0, false)
	var up: Vector3 = (b - a).normalized()
	var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	part.basis = Basis(side, up, side.cross(up))
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func label(parent: Node3D, text: String, at: Vector3, size: int, color: Color, glow: bool = false) -> Label3D:
	var words: Label3D = Label3D.new()
	words.text = text
	words.font_size = size
	words.pixel_size = 0.01
	words.modulate = color
	words.outline_size = 10
	words.outline_modulate = Color(0.294, 0.247, 0.333) if not glow else Color(color, 0.35)
	words.position = at
	words.shaded = false
	words.double_sided = true
	parent.add_child(words)
	return words


func node(parent: Node3D, at: Vector3, yaw: float = 0.0) -> Node3D:
	var made: Node3D = Node3D.new()
	made.position = at
	made.rotation.y = yaw
	parent.add_child(made)
	return made
