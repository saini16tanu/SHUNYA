class_name Wormhole
extends Node3D
## A swirling wormhole: an oval of the wormhole shader, an Area3D to walk into, and a looping hum.
## The node's origin is the middle of the oval, which faces +Z. Closed until `open()`.
## Used for the mirror portal and for the deep-purple Gehra-Keeda.

signal ira_entered

const SHADER: Shader = preload("res://art/wormhole.gdshader")

@export var size: Vector2 = Vector2(1.1, 2.2)
@export var deep_color: Color = Color(0.1, 0.02, 0.22)
@export var bright_color: Color = Color(0.78, 0.5, 1.0)
@export var spin_speed: float = 2.5
@export var hum: String = "wormhole_hum"  ## looping sound from art/sfx
@export var hum_db: float = -4.0
@export var area_depth: float = 0.7  ## how thick the walk-in zone is
@export var area_offset_z: float = 0.35  ## where it sits: + is in front of the oval
@export var double_sided_area: bool = false  ## zone on both sides (a wormhole standing free)

var is_open: bool = false
var _material: ShaderMaterial
var _quad: MeshInstance3D
var _area: Area3D
var _hum: AudioStreamPlayer3D


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("deep", deep_color)
	_material.set_shader_parameter("bright", bright_color)
	_material.set_shader_parameter("spin_speed", spin_speed)
	_material.set_shader_parameter("open_amount", 0.0)
	_quad = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	_quad.mesh = quad
	_quad.material_override = _material
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.visible = false
	add_child(_quad)
	_area = Area3D.new()
	_area.monitoring = false
	_area.monitorable = false
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	var depth: float = area_depth * (2.0 if double_sided_area else 1.0)
	box.size = Vector3(size.x - 0.1, size.y - 0.2, depth)
	shape.shape = box
	shape.position = Vector3(0.0, 0.0, 0.0 if double_sided_area else area_offset_z)
	_area.add_child(shape)
	add_child(_area)
	_area.body_entered.connect(_on_body_entered)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sound.stream(hum)
	_hum.bus = "SFX"
	_hum.unit_size = 3.0
	_hum.max_distance = 18.0
	_hum.volume_db = hum_db
	add_child(_hum)


## Swirls open (`animated` = false: at once) and starts humming. Ira can walk in from now on.
func open(animated: bool = true) -> void:
	if is_open:
		return
	is_open = true
	_quad.visible = true
	_area.monitoring = true
	_hum.play()
	if not animated:
		_material.set_shader_parameter("open_amount", 1.0)
		return
	var tween: Tween = create_tween()
	tween.tween_method(_set_open, 0.0, 1.0, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_open(amount: float) -> void:
	_material.set_shader_parameter("open_amount", clampf(amount, 0.0, 1.0))


func _on_body_entered(body: Node3D) -> void:
	if is_open and body is Ira:
		ira_entered.emit()
