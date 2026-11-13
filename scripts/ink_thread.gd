class_name InkThread
extends MeshInstance3D
## Tez-Keeda's mark: glowing purple ink threads sewn from where Ira was to where she lands, with a
## little cross-stitch at each end. The threads shoot across in a flash, then thin out and fade.
## One ImmediateMesh rebuilt for half a second, then freed: cheap.

const SECONDS: float = 0.5
const SEW_SECONDS: float = 0.09
const WIDTH: float = 0.035
const HEIGHTS: Array[float] = [0.35, 0.75, 1.1]

var from: Vector3 = Vector3.ZERO
var to: Vector3 = Vector3.ZERO
var _t: float = 0.0
var _mesh: ImmediateMesh
var _material: StandardMaterial3D


## Sews threads from `start` to `end` (both at Ira's feet) under `parent`.
static func spawn(parent: Node, start: Vector3, end: Vector3) -> InkThread:
	var thread: InkThread = InkThread.new()
	thread.from = start
	thread.to = end
	parent.add_child(thread)
	return thread


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh = ImmediateMesh.new()
	mesh = _mesh
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = Color(0.78, 0.6, 1.0)
	material_override = _material
	_rebuild()


func _process(delta: float) -> void:
	_t += delta
	if _t >= SECONDS:
		queue_free()
		return
	_rebuild()


func _rebuild() -> void:
	_mesh.clear_surfaces()
	var sewn: float = clampf(_t / SEW_SECONDS, 0.0, 1.0)
	var fade: float = clampf((_t - SEW_SECONDS) / (SECONDS - SEW_SECONDS), 0.0, 1.0)
	_material.albedo_color.a = 1.0 - fade
	var width: float = WIDTH * (1.0 - 0.7 * fade)
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in HEIGHTS.size():
		var points: Array[Vector3] = []
		for s: int in 13:
			var u: float = sewn * s / 12.0
			var sag: float = sin(u * PI) * (0.12 + 0.05 * k) * (1.0 - fade)
			var wiggle: float = sin(u * TAU * 2.0 + k) * 0.04
			points.append(from.lerp(to, u) + Vector3.UP * (HEIGHTS[k] - sag + wiggle))
		_ribbon(points, width)
	for end: Vector3 in [from, to]:  # cross-stitches
		var c: Vector3 = end + Vector3.UP * 0.75
		_ribbon([c + Vector3(-0.15, -0.15, 0), c + Vector3(0.15, 0.15, 0)], width)
		_ribbon([c + Vector3(-0.15, 0.15, 0), c + Vector3(0.15, -0.15, 0)], width)
	_mesh.surface_end()


## A flat strip along `points`, doubled (vertical + horizontal) so it shows from any side.
func _ribbon(points: Array[Vector3], width: float) -> void:
	for i: int in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var along: Vector3 = (b - a).normalized()
		var side: Vector3 = along.cross(Vector3.UP)
		if side.length_squared() < 0.0001:
			side = Vector3.RIGHT
		side = side.normalized()
		var up: Vector3 = side.cross(along).normalized()
		for offset: Vector3 in [side * width, up * width]:
			_mesh.surface_add_vertex(a - offset)
			_mesh.surface_add_vertex(a + offset)
			_mesh.surface_add_vertex(b + offset)
			_mesh.surface_add_vertex(a - offset)
			_mesh.surface_add_vertex(b + offset)
			_mesh.surface_add_vertex(b - offset)
