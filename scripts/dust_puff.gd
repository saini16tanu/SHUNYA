class_name DustPuff
extends CPUParticles3D
## A little puff of paper dust where Ira lands (bigger for a harder landing). Frees itself.

static var _mesh: QuadMesh


static func spawn(parent: Node, at: Vector3, strength: float) -> DustPuff:
	var puff: DustPuff = DustPuff.new()
	if _mesh == null:
		var dust: StandardMaterial3D = StandardMaterial3D.new()
		dust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dust.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dust.vertex_color_use_as_albedo = true
		_mesh = QuadMesh.new()
		_mesh.size = Vector2(0.12, 0.12)
		_mesh.material = dust
	puff.mesh = _mesh
	puff.amount = int(8 + 14 * strength)
	puff.lifetime = 0.5
	puff.one_shot = true
	puff.explosiveness = 1.0
	puff.direction = Vector3.UP
	puff.spread = 80.0
	puff.gravity = Vector3(0, -2.0, 0)
	puff.initial_velocity_min = 0.8
	puff.initial_velocity_max = 1.6 + 1.5 * strength
	puff.damping_min = 2.0
	puff.damping_max = 3.0
	puff.scale_amount_min = 0.6
	puff.scale_amount_max = 1.4
	var fade: Gradient = Gradient.new()
	fade.colors = PackedColorArray([Color(0.96, 0.9, 0.8, 0.9), Color(0.96, 0.9, 0.8, 0.0)])
	puff.color_ramp = fade
	parent.add_child(puff)
	puff.global_position = at + Vector3.UP * 0.05
	puff.emitting = true
	puff.finished.connect(puff.queue_free)
	return puff
