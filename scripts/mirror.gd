class_name Mirror
extends Node3D
## Ira's tall mirror. Three states: whole, cracked (glowing purple cracks) and portal (a swirling
## wormhole). In the portal state, Ira walking into it emits `ira_entered`.
## The node's origin is on the floor against the wall; the glass faces +Z (into the room).

signal ira_entered

enum State { WHOLE, CRACKED, PORTAL }

const PAPER: StandardMaterial3D = preload("res://art/paper.tres")
const WORMHOLE: Shader = preload("res://art/wormhole.gdshader")
const GLASS_SIZE: Vector2 = Vector2(1.1, 2.2)
const GLASS_CENTER: Vector3 = Vector3(0.0, 1.35, 0.125)
const CRACK_CENTER: Vector3 = Vector3(0.12, 1.55, 0.14)
## Crack lines from the centre: [angle in degrees, length, kink angle, kink length].
const CRACKS: Array[Vector4] = [
	Vector4(15, 0.30, 40, 0.18), Vector4(70, 0.35, 50, 0.25), Vector4(130, 0.32, 160, 0.2),
	Vector4(190, 0.36, 215, 0.12), Vector4(245, 0.4, 270, 0.3), Vector4(290, 0.3, 320, 0.25),
	Vector4(340, 0.25, 0, 0.15),
]

var state: State = State.WHOLE
var _crack: Node3D
var _crack_light: OmniLight3D
var _portal: MeshInstance3D
var _portal_material: ShaderMaterial
var _area: Area3D
var _time: float = 0.0


func _ready() -> void:
	var frame: PaperBlock = PaperBlock.new()
	frame.size = Vector3(GLASS_SIZE.x + 0.3, GLASS_SIZE.y + 0.3, 0.12)
	frame.paper_color = Color(0.62, 0.46, 0.36)
	frame.position = Vector3(0.0, GLASS_CENTER.y, 0.06)
	add_child(frame)
	_add_glass()
	_add_crack()
	_add_portal()


## Glowing purple cracks spread from one point. `animated` = false jumps straight there.
func crack(animated: bool = true) -> void:
	if state != State.WHOLE:
		return
	state = State.CRACKED
	_crack.visible = true
	_crack_light.visible = true
	if not animated:
		_crack.scale = Vector3.ONE
		return
	_crack.scale = Vector3.ONE * 0.05
	var tween: Tween = create_tween()
	tween.tween_property(_crack, "scale", Vector3.ONE * 0.6, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.35)
	tween.tween_property(_crack, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


## The cracked glass becomes a swirling wormhole that Ira can walk into.
func open_portal(animated: bool = true) -> void:
	if state == State.PORTAL:
		return
	if state == State.WHOLE:
		crack(false)
	state = State.PORTAL
	_portal.visible = true
	_area.monitoring = true
	if not animated:
		_portal_material.set_shader_parameter("open_amount", 1.0)
		_crack.visible = false
		return
	_portal_material.set_shader_parameter("open_amount", 0.0)
	var tween: Tween = create_tween()
	tween.tween_method(_set_open, 0.0, 1.0, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_crack.hide)


func is_portal_open() -> bool:
	return state == State.PORTAL


func _set_open(amount: float) -> void:
	_portal_material.set_shader_parameter("open_amount", clampf(amount, 0.0, 1.0))


func _process(delta: float) -> void:
	if state == State.WHOLE:
		return
	_time += delta
	var flicker: float = 0.85 + 0.15 * sin(_time * 9.0) * sin(_time * 3.7)
	_crack_light.light_energy = (2.0 if state == State.PORTAL else 1.3) * flicker


func _on_body_entered(body: Node3D) -> void:
	if state == State.PORTAL and body is Ira:
		ira_entered.emit()


func _add_glass() -> void:
	var glass_material: StandardMaterial3D = StandardMaterial3D.new()
	glass_material.albedo_color = Color(0.72, 0.8, 0.9)
	glass_material.metallic = 0.6
	glass_material.roughness = 0.2
	var glass: MeshInstance3D = _box(Vector3(GLASS_SIZE.x, GLASS_SIZE.y, 0.01), GLASS_CENTER, glass_material)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shine_material: StandardMaterial3D = StandardMaterial3D.new()
	shine_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine_material.albedo_color = Color(0.95, 0.97, 1.0)
	for shine: Vector3 in [Vector3(-0.25, 1.9, 0.07), Vector3(-0.05, 1.75, 0.035)]:  # x, y, width
		var strip: MeshInstance3D = _box(Vector3(shine.z, 0.7, 0.004), Vector3(shine.x, shine.y, 0.133), shine_material)
		strip.rotation.z = deg_to_rad(-35.0)


func _add_crack() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.85, 0.65, 1.0)
	_crack = Node3D.new()
	_crack.position = CRACK_CENTER
	_crack.visible = false
	add_child(_crack)
	for line: Vector4 in CRACKS:
		var tip: Vector3 = _crack_segment(Vector3.ZERO, line.x, line.y, 0.035, material)
		_crack_segment(tip, line.z, line.w, 0.022, material)
	_crack_light = OmniLight3D.new()
	_crack_light.light_color = Color(0.65, 0.4, 1.0)
	_crack_light.omni_range = 4.0
	_crack_light.position = Vector3(0.0, 0.0, 0.4)
	_crack_light.visible = false
	_crack.add_child(_crack_light)


## One straight piece of crack from `from`, `length` long at `angle_deg`. Returns its far end.
func _crack_segment(from: Vector3, angle_deg: float, length: float, width: float, material: Material) -> Vector3:
	var direction: Vector3 = Vector3(cos(deg_to_rad(angle_deg)), sin(deg_to_rad(angle_deg)), 0.0)
	var piece: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(length, width, 0.006)
	piece.mesh = box
	piece.material_override = material
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.position = from + direction * length * 0.5
	piece.rotation.z = deg_to_rad(angle_deg)
	_crack.add_child(piece)
	return from + direction * length


func _add_portal() -> void:
	_portal_material = ShaderMaterial.new()
	_portal_material.shader = WORMHOLE
	_portal = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = GLASS_SIZE + Vector2(0.06, 0.06)
	_portal.mesh = quad
	_portal.material_override = _portal_material
	_portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_portal.position = GLASS_CENTER + Vector3(0.0, 0.0, 0.02)
	_portal.visible = false
	add_child(_portal)
	_area = Area3D.new()
	_area.monitoring = false
	_area.monitorable = false
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(GLASS_SIZE.x - 0.1, 2.0, 0.7)
	shape.shape = box
	shape.position = Vector3(0.0, 1.0, 0.12 + 0.35)
	_area.add_child(shape)
	add_child(_area)
	_area.body_entered.connect(_on_body_entered)


func _box(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.material_override = material
	mesh_instance.position = at
	add_child(mesh_instance)
	return mesh_instance
