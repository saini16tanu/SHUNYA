class_name VismritiEdge
extends Node3D
## Vismriti at one edge of a level (visual only, no collider): a flat strip that greys the floor
## near the edge and reaches out past it as torn grey paper, slowly dissolving, with a few grey
## ash flakes drifting up. Put the node on the floor's edge and turn it so local +Z points OUT.
## A dry crackle sound follows the camera along the edge, so it is heard only near the edge.
## `pull_back()` (all Yaadein found) heals the strip a little and quiets the crackle.

const MATERIAL: ShaderMaterial = preload("res://art/vismriti.tres")

@export var length: float = 12.0  ## along the edge
@export var inside: float = 1.6  ## how far the grey creeps in over the floor
@export var outside: float = 1.2  ## how far the torn paper reaches past the edge
@export var flakes: int = 10
@export var crackle_db: float = -6.0

var _material: ShaderMaterial
var _crackle: AudioStreamPlayer3D
var _particles: CPUParticles3D
var pulled_back: bool = false


func _ready() -> void:
	var strip: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(length, inside + outside)
	plane.center_offset = Vector3(0.0, 0.0, (outside - inside) * 0.5)
	strip.mesh = plane
	_material = MATERIAL.duplicate() as ShaderMaterial
	_material.set_shader_parameter("inside", inside)
	_material.set_shader_parameter("outside", outside)
	strip.material_override = _material
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip)
	if flakes > 0:
		_particles = _make_flakes()
		add_child(_particles)
	_crackle = AudioStreamPlayer3D.new()
	_crackle.stream = Sound.stream("vismriti_crackle")
	_crackle.bus = "SFX"
	_crackle.unit_size = 1.5
	_crackle.max_distance = 9.0
	_crackle.volume_db = crackle_db
	_crackle.autoplay = true
	add_child(_crackle)


## The crackle slides along the edge to the point nearest the camera (the listener).
func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var local: Vector3 = to_local(camera.global_position)
	_crackle.position = Vector3(clampf(local.x, -length * 0.5, length * 0.5), 0.1, outside * 0.3)


## Vismriti pulls back a little: the grey shrinks toward the edge and the crackle gets quieter.
func pull_back() -> void:
	if pulled_back:
		return
	pulled_back = true
	var tween: Tween = create_tween().set_parallel()
	tween.tween_method(_set_heal, 0.0, 1.0, 2.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_crackle, "volume_db", crackle_db - 12.0, 2.5)
	if _particles != null:
		_particles.amount = maxi(2, floori(flakes / 3.0))


func heal_amount() -> float:
	var value: Variant = _material.get_shader_parameter("heal")
	return 0.0 if value == null else float(value)


func _set_heal(value: float) -> void:
	_material.set_shader_parameter("heal", value)


func _make_flakes() -> CPUParticles3D:
	var flake_material: StandardMaterial3D = StandardMaterial3D.new()
	flake_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	flake_material.albedo_color = Color(0.5, 0.48, 0.53)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.07, 0.07)
	quad.material = flake_material
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.mesh = quad
	particles.amount = flakes
	particles.lifetime = 5.0
	particles.preprocess = 5.0  # already drifting when the level starts
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(length * 0.5, 0.02, outside * 0.5)
	particles.position = Vector3(0.0, 0.05, outside * 0.5)
	particles.direction = Vector3(0.0, 1.0, 0.3)
	particles.spread = 25.0
	particles.gravity = Vector3(0.0, 0.03, 0.0)
	particles.initial_velocity_min = 0.12
	particles.initial_velocity_max = 0.3
	particles.angular_velocity_min = -90.0
	particles.angular_velocity_max = 90.0
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.3
	particles.scale_amount_curve = shrink
	return particles
