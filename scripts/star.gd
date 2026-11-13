class_name Star
extends Area3D
## A paper star (SITARE) to collect. Spins and bobs; when Ira touches it, it emits `collected`
## and shrinks away. The star mesh is built in code: a 10-point outline, extruded.

signal collected

const GOLD: Material = preload("res://art/star_gold.tres")
const INK_HULL: Material = preload("res://art/ink_hull.tres")

@export var spin_speed: float = 1.6

var _taken: bool = false
var _time: float = 0.0

@onready var _pivot: Node3D = $Pivot


func _ready() -> void:
	var mesh: ArrayMesh = make_star_mesh(0.32, 0.14, 0.08)
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = mesh
	body.material_override = GOLD
	var hull: MeshInstance3D = MeshInstance3D.new()  # ink outline: a bigger copy, back faces only
	hull.mesh = mesh
	hull.scale = Vector3(1.16, 1.16, 1.8)
	hull.material_override = INK_HULL
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(body)
	_pivot.add_child(hull)
	_time = position.x + position.z  # stars bob out of step with each other
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	_pivot.rotation.y += spin_speed * delta
	_pivot.position.y = 0.08 * sin(_time * 2.0)


func _on_body_entered(body: Node3D) -> void:
	if _taken or not body is Ira:
		return
	_taken = true
	collected.emit()
	var tween: Tween = create_tween()
	tween.tween_property(_pivot, "scale", Vector3.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


## A five-point star in the XY plane, `depth` thick. Godot draws clockwise triangles as front
## faces, so the winding below makes every face point outward (the ink hull relies on that).
static func make_star_mesh(outer: float, inner: float, depth: float) -> ArrayMesh:
	var points: Array[Vector3] = []
	for i: int in 10:
		var angle: float = PI / 2.0 + i * PI / 5.0
		var radius: float = outer if i % 2 == 0 else inner
		points.append(Vector3(cos(angle) * radius, sin(angle) * radius, 0.0))
	var front: Vector3 = Vector3(0, 0, depth * 0.5)
	var back: Vector3 = -front
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 10:
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i + 1) % 10]
		st.set_normal(Vector3.BACK)  # front face (+Z)
		st.add_vertex(front)
		st.add_vertex(b + front)
		st.add_vertex(a + front)
		st.set_normal(Vector3.FORWARD)  # back face (-Z)
		st.add_vertex(back)
		st.add_vertex(a + back)
		st.add_vertex(b + back)
		var side: Vector3 = Vector3(b.y - a.y, a.x - b.x, 0.0).normalized()  # outward edge normal
		st.set_normal(side)
		st.add_vertex(a + front)
		st.add_vertex(b + front)
		st.add_vertex(a + back)
		st.add_vertex(b + front)
		st.add_vertex(b + back)
		st.add_vertex(a + back)
	return st.commit()
