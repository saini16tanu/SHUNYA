class_name Yaad
extends Area3D
## A "Yaad" (memory page) to collect: a small glowing paper page with a few ink lines of writing.
## It turns slowly and bobs; when Ira touches it, it emits `collected` and flutters away.

signal collected

const PAGE: Material = preload("res://art/yaad_page.tres")
const GLOW: Material = preload("res://art/yaad_glow.tres")
const INK_HULL: Material = preload("res://art/ink_hull.tres")
const PAGE_SIZE: Vector3 = Vector3(0.34, 0.44, 0.015)
const INK_WIDTH: float = 0.02

static var _ink_lines: StandardMaterial3D

@export var spin_speed: float = 1.1

var _taken: bool = false
var _time: float = 0.0

@onready var _pivot: Node3D = $Pivot


func _ready() -> void:
	_pivot.rotation.z = deg_to_rad(-8.0)  # a page floats a little crooked
	_pivot.scale = Vector3.ONE * 1.3
	_add_mesh(BoxMesh.new(), PAGE_SIZE, Vector3.ZERO, PAGE)
	var hull: MeshInstance3D = _add_mesh(BoxMesh.new(), PAGE_SIZE + Vector3(INK_WIDTH, INK_WIDTH, INK_WIDTH) * 2.0, Vector3.ZERO, INK_HULL)
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i: int in 4:  # handwriting: short ink lines on both sides
		var width: float = 0.22 if i < 3 else 0.13
		var y: float = 0.12 - i * 0.075
		for side: float in [-1.0, 1.0]:
			var line: MeshInstance3D = _add_mesh(BoxMesh.new(), Vector3(width, 0.018, 0.002), Vector3((width - 0.22) * 0.5, y, side * 0.009), _lines_material())
			line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	halo.mesh = quad
	halo.material_override = GLOW
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)  # not on the pivot: the halo does not spin
	_time = position.x + position.z  # pages bob out of step with each other
	body_entered.connect(_on_body_entered)
	_pivot.add_child(_make_trail())


func _process(delta: float) -> void:
	_time += delta
	_pivot.rotation.y += spin_speed * delta
	_pivot.position = Vector3(0.18 * cos(_time * 1.3), 0.1 * sin(_time * 2.0), 0.18 * sin(_time * 1.3))  # floats in a little loop


func _on_body_entered(body: Node3D) -> void:
	if body is Ira:
		collect()


func is_taken() -> bool:
	return _taken


## Picks the page up: a soft chime, `collected`, and it flutters away. Only works once.
func collect() -> void:
	if _taken:
		return
	_taken = true
	set_deferred("monitoring", false)
	Sound.play("yaad", randf_range(0.97, 1.03))
	collected.emit()
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(_pivot, "position:y", 1.2, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_pivot, "rotation:y", _pivot.rotation.y + TAU, 0.5)
	# Not all the way to zero: a zero scale can't be inverted, and Godot prints "det == 0" errors.
	tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.chain().tween_callback(queue_free)


func _add_mesh(box: BoxMesh, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	box.size = size
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.mesh = box
	mesh_instance.material_override = material
	mesh_instance.position = at
	_pivot.add_child(mesh_instance)
	return mesh_instance


## A soft trail of warm glow specks left behind as the page floats round (world space).
func _make_trail() -> CPUParticles3D:
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.vertex_color_use_as_albedo = true
	var speck: QuadMesh = QuadMesh.new()
	speck.size = Vector2(0.12, 0.12)
	speck.material = glow
	var fade: Gradient = Gradient.new()
	fade.colors = PackedColorArray([Color(1.0, 0.8, 0.45, 0.8), Color(1.0, 0.7, 0.4, 0.0)])
	var trail: CPUParticles3D = CPUParticles3D.new()
	trail.mesh = speck
	trail.amount = 14
	trail.lifetime = 0.8
	trail.local_coords = false
	trail.gravity = Vector3(0, 0.15, 0)
	trail.initial_velocity_min = 0.0
	trail.initial_velocity_max = 0.05
	trail.scale_amount_min = 0.5
	trail.scale_amount_max = 1.0
	trail.color_ramp = fade
	return trail


static func _lines_material() -> StandardMaterial3D:
	if _ink_lines == null:
		_ink_lines = StandardMaterial3D.new()
		_ink_lines.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ink_lines.albedo_color = Color(0.36, 0.3, 0.42)
	return _ink_lines
