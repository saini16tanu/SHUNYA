class_name VismritiEdge
extends Node3D
## Vismriti at one edge of a level (visual only, no collider): a flat strip that greys the floor
## near the edge and reaches out past it as torn grey paper, slowly dissolving, with a few grey
## ash flakes drifting up. Put the node on the floor's edge and turn it so local +Z points OUT.

const MATERIAL: ShaderMaterial = preload("res://art/vismriti.tres")

@export var length: float = 12.0  ## along the edge
@export var inside: float = 1.6  ## how far the grey creeps in over the floor
@export var outside: float = 1.2  ## how far the torn paper reaches past the edge
@export var flakes: int = 10


func _ready() -> void:
	var strip: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(length, inside + outside)
	plane.center_offset = Vector3(0.0, 0.0, (outside - inside) * 0.5)
	strip.mesh = plane
	var material: ShaderMaterial = MATERIAL.duplicate() as ShaderMaterial
	material.set_shader_parameter("inside", inside)
	material.set_shader_parameter("outside", outside)
	strip.material_override = material
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip)
	if flakes > 0:
		add_child(_make_flakes())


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
