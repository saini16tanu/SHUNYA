class_name IraLook
extends Node3D
## Ira's look: a stylish gamer girl in SHUNYA's paper-craft style, built from Godot shapes with ink
## outlines (no downloads). Oversized dark hoodie with glowing purple trim (Chhotu's colour),
## headphones round her neck, joggers, chunky sneakers, a wolf-cut with a purple streak and a
## cute face. Slightly big head. Her face is on the +Z side; the origin is at her feet.
##
## Little life, driven by Ira each physics step (set_motion / on_jump / on_land / happy):
## breathing, a look-around after a few idle seconds, run bounce with swinging arms and legs,
## squash and stretch on jump and land, headphones that bounce, and a happy pose for a Yaad.
## In 2D the Flattener above this node squashes it into a flat paper cutout of the same design.

const INK: Material = preload("res://art/ink_outline.tres")
const HOODIE: Color = Color(0.13, 0.12, 0.17)
const HOODIE_DARK: Color = Color(0.09, 0.08, 0.12)
const GLOW: Color = Color(0.68, 0.42, 1.0)
const JOGGERS: Color = Color(0.27, 0.27, 0.33)
const SNEAKER: Color = Color(0.96, 0.95, 0.97)
const PHONES: Color = Color(0.74, 0.72, 0.84)  ## light silver-lilac, so they show on the dark hoodie
const SKIN: Color = Color(0.8, 0.58, 0.43)
const HAIR: Color = Color(0.12, 0.08, 0.13)
const FACE_INK: Color = Color(0.1, 0.07, 0.12)
const BLUSH: Color = Color(0.95, 0.55, 0.55)
const IDLE_LOOK_AFTER: float = 4.0
const HAPPY_SECONDS: float = 0.9

var speed: float = 0.0
var on_floor: bool = true
var vertical_speed: float = 0.0

var _time: float = 0.0
var _run_phase: float = 0.0
var _idle_time: float = 0.0
var _happy_left: float = 0.0
var _squash: Vector3 = Vector3.ONE
var _phones_drop: float = 0.0  ## headphones lag behind vertical moves (spring)
var _phones_speed: float = 0.0
var _last_vertical: float = 0.0
var _materials: Dictionary = {}

var _body: Node3D
var _torso: Node3D
var _head: Node3D
var _phones: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _eyes: Array[Node3D] = []


func _ready() -> void:
	_body = _pivot(self, Vector3.ZERO)
	_leg_l = _build_leg(-1.0)
	_leg_r = _build_leg(1.0)
	_torso = _pivot(_body, Vector3(0, 0.42, 0))
	_build_hoodie()
	_arm_l = _build_arm(-1.0)
	_arm_r = _build_arm(1.0)
	_phones = _build_headphones()
	_head = _pivot(_torso, Vector3(0, 0.46, 0))
	_build_head()


## Ira tells her look how she moves, every physics step.
func set_motion(ground_speed: float, is_on_floor: bool, vertical: float) -> void:
	speed = ground_speed
	on_floor = is_on_floor
	vertical_speed = vertical


func on_jump(long: bool) -> void:
	_squash = Vector3(0.84, 1.2, 0.84) if not long else Vector3(0.8, 1.12, 1.15)
	_phones_speed -= 1.2


func on_land(strength: float) -> void:
	_squash = Vector3(1.0 + 0.22 * strength, 1.0 - 0.28 * strength, 1.0 + 0.22 * strength)
	_phones_speed -= 2.0 * strength


func happy() -> void:
	_happy_left = HAPPY_SECONDS
	_squash = Vector3(0.9, 1.12, 0.9)


func is_happy() -> bool:
	return _happy_left > 0.0


func _process(delta: float) -> void:
	_time += delta
	var run: float = clampf(speed / 5.0, 0.0, 1.0) if on_floor else 0.0
	_run_phase += delta * (4.0 + 9.0 * run)
	_idle_time = _idle_time + delta if (speed < 0.3 and on_floor and _happy_left <= 0.0) else 0.0
	_happy_left = maxf(_happy_left - delta, 0.0)
	# squash and stretch springs back to normal
	_squash = _squash.lerp(Vector3.ONE, 1.0 - exp(-delta * 11.0))
	_body.scale = _squash
	# run bounce + lean, or a gentle breath when still
	var swing: float = sin(_run_phase)
	_body.position.y = absf(swing) * 0.05 * run
	_torso.rotation.x = 0.14 * run
	var breath: float = sin(_time * 2.4) * (1.0 - run)
	_torso.scale = Vector3(1.0 + 0.012 * breath, 1.0 + 0.02 * breath, 1.0 + 0.012 * breath)
	# legs and arms
	var legs: float = 0.75 * swing * run
	var arm_lift: float = 0.12
	if not on_floor:  # in the air: one knee up, arms out for balance
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -0.55, 1.0 - exp(-delta * 12.0))
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.25, 1.0 - exp(-delta * 12.0))
		arm_lift = 0.75
	else:
		_leg_l.rotation.x = legs
		_leg_r.rotation.x = -legs
	_arm_l.rotation.x = -legs * 0.8
	_arm_r.rotation.x = legs * 0.8
	var raise: float = 0.0
	if _happy_left > 0.0:  # arms up, a little hop, eyes squeezed shut in a smile (^ ^)
		var p: float = 1.0 - _happy_left / HAPPY_SECONDS
		raise = sin(p * PI)
		_body.position.y += 0.12 * sin(minf(p * 2.0, 1.0) * PI)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, -arm_lift - 2.3 * raise, 1.0 - exp(-delta * 14.0))
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, arm_lift + 2.3 * raise, 1.0 - exp(-delta * 14.0))
	for eye: Node3D in _eyes:
		eye.scale.y = lerpf(eye.scale.y, 0.25 if raise > 0.3 else _blink(), 1.0 - exp(-delta * 20.0))
	# head: looks around after a few still seconds, and nods with each breath
	var look: float = 0.0
	if _idle_time > IDLE_LOOK_AFTER:
		var t: float = _idle_time - IDLE_LOOK_AFTER
		look = sin(t * 1.1) * 0.65 * minf(t, 1.0)
	_head.rotation.y = lerpf(_head.rotation.y, look, 1.0 - exp(-delta * 4.0))
	_head.rotation.x = 0.03 * breath - 0.08 * run
	# headphones: a spring that lags behind bounces, jumps and landings
	var vertical_change: float = (vertical_speed - _last_vertical) if not on_floor else 0.0
	_last_vertical = vertical_speed
	_phones_speed += (-_phones_drop * 160.0 - _phones_speed * 9.0) * delta - vertical_change * 0.02
	_phones_speed -= swing * run * 0.35 * delta * 10.0
	_phones_drop = clampf(_phones_drop + _phones_speed * delta, -0.035, 0.035)
	_phones.position.y = 0.44 + _phones_drop
	_phones.rotation.x = 0.35 + _phones_drop * 4.0


## Eyes blink now and then (scale y of the eye: 1 open, ~0.1 closed).
func _blink() -> float:
	var cycle: float = fmod(_time, 3.7)
	return 0.12 if cycle > 3.58 else 1.0


# ---- building ---------------------------------------------------------------------------------

func _build_leg(side: float) -> Node3D:
	var hip: Node3D = _pivot(_body, Vector3(0.085 * side, 0.42, 0))
	_cylinder(hip, 0.072, 0.062, 0.3, Vector3(0, -0.15, 0), JOGGERS)  # joggers
	_cylinder(hip, 0.064, 0.064, 0.045, Vector3(0, -0.3, 0), HOODIE_DARK)  # cuff
	_box(hip, Vector3(0.13, 0.095, 0.24), Vector3(0, -0.355, 0.035), SNEAKER)  # chunky sneaker
	_box(hip, Vector3(0.145, 0.04, 0.255), Vector3(0, -0.41, 0.035), GLOW, 0.5)  # glowing sole
	_box(hip, Vector3(0.135, 0.03, 0.06), Vector3(0, -0.32, 0.14), HOODIE_DARK)  # laces / toe cap
	return hip


func _build_hoodie() -> void:
	_cylinder(_torso, 0.2, 0.235, 0.44, Vector3(0, 0.21, 0), HOODIE)  # oversized body
	_torus(_torso, 0.215, 0.25, Vector3(0, 0.0, 0), Vector3.ZERO, GLOW, 1.4)  # glowing hem
	_box(_torso, Vector3(0.22, 0.11, 0.03), Vector3(0, 0.12, 0.215), HOODIE_DARK).rotation.x = -0.12  # pocket
	_torus(_torso, 0.022, 0.036, Vector3(0, 0.29, 0.198), Vector3(90, 0, 0), GLOW, 1.6)  # little worm-ring logo
	_sphere(_torso, 0.015, Vector3(0, 0.29, 0.205), GLOW, 1.6)
	for side: float in [-1.0, 1.0]:  # drawstrings with glowing tips
		var string: MeshInstance3D = _cylinder(_torso, 0.008, 0.008, 0.13, Vector3(0.045 * side, 0.34, 0.2), Color(0.85, 0.82, 0.9))
		string.rotation.z = 0.08 * side
		_sphere(string, 0.016, Vector3(0, -0.07, 0), GLOW, 1.4)
	var hood: MeshInstance3D = _sphere(_torso, 0.17, Vector3(0, 0.44, -0.12), HOODIE_DARK)
	hood.scale = Vector3(1.35, 0.7, 0.95)
	_torus(_torso, 0.105, 0.125, Vector3(0, 0.45, 0.0), Vector3(-8, 0, 0), GLOW, 1.2)  # glowing neckline


func _build_arm(side: float) -> Node3D:
	var shoulder: Node3D = _pivot(_torso, Vector3(0.215 * side, 0.38, 0))
	_cylinder(shoulder, 0.07, 0.08, 0.36, Vector3(0, -0.17, 0), HOODIE)  # baggy sleeve
	_torus(shoulder, 0.06, 0.085, Vector3(0, -0.35, 0), Vector3.ZERO, GLOW, 1.2)  # glowing cuff
	_sphere(shoulder, 0.052, Vector3(0, -0.4, 0), SKIN)  # hand
	shoulder.rotation.z = 0.12 * side
	return shoulder


func _build_headphones() -> Node3D:
	var phones: Node3D = _pivot(_torso, Vector3(0, 0.44, 0.05))
	phones.rotation.x = 0.35
	_torus(phones, 0.15, 0.175, Vector3.ZERO, Vector3.ZERO, PHONES)  # band round the neck
	for side: float in [-1.0, 1.0]:  # ear cups resting on her collarbones, glowing rings facing out
		var cup: MeshInstance3D = _cylinder(phones, 0.068, 0.068, 0.06, Vector3(0.13 * side, -0.02, 0.12), PHONES)
		cup.rotation = Vector3(0, 0.5 * side, PI / 2.0)
		_torus(phones, 0.035, 0.052, Vector3(0.162 * side, -0.02, 0.135), Vector3(0, 28.0 * side, 90), GLOW, 1.6)
	return phones


func _build_head() -> void:
	_sphere(_head, 0.2, Vector3(0, 0.2, 0), SKIN)  # big head (cute)
	var cap: MeshInstance3D = _sphere(_head, 0.218, Vector3(0, 0.23, -0.03), HAIR, 0.0, true)  # hair: top + back
	cap.rotation.x = -0.35
	for piece: Array in [  # wolf cut: shaggy layers round the back and sides [position, scale]
		[Vector3(0, 0.12, -0.15), Vector3(0.13, 0.12, 0.08)], [Vector3(-0.12, 0.13, -0.11), Vector3(0.09, 0.12, 0.08)],
		[Vector3(0.12, 0.13, -0.11), Vector3(0.09, 0.12, 0.08)], [Vector3(-0.19, 0.17, -0.01), Vector3(0.05, 0.12, 0.1)],
		[Vector3(0.19, 0.17, -0.01), Vector3(0.05, 0.12, 0.1)], [Vector3(0, 0.05, -0.12), Vector3(0.1, 0.08, 0.06)],
	]:
		_sphere(_head, 1.0, piece[0], HAIR).scale = piece[1]
	for bang: Array in [  # fringe pieces over the forehead [x, tilt, purple?]
		[-0.13, 0.35, false], [-0.065, 0.12, false], [0.0, -0.05, false], [0.065, -0.2, true], [0.13, -0.38, false],
	]:
		var strand: MeshInstance3D = _prism(_head, Vector3(0.085, 0.12, 0.05), Vector3(float(bang[0]), 0.3, 0.155), GLOW if bool(bang[2]) else HAIR, 0.9 if bool(bang[2]) else 0.0)
		strand.rotation = Vector3(-0.5, 0, PI + float(bang[1]))  # point down
	_prism(_head, Vector3(0.05, 0.16, 0.04), Vector3(0.175, 0.16, 0.06), GLOW, 0.9).rotation = Vector3(0, 0, PI + 0.15)  # purple streak by the ear
	for side: float in [-1.0, 1.0]:  # face
		var eye: MeshInstance3D = _face_part(_sphere(_head, 0.034, Vector3(0.075 * side, 0.185, 0.178), FACE_INK, 0.0, false, false))
		eye.scale = Vector3(1.0, 1.25, 0.5)
		_eyes.append(eye)
		_face_part(_sphere(eye, 0.011, Vector3(0.012, 0.014, 0.028), Color.WHITE, 0.0, false, false))  # sparkle
		var brow: MeshInstance3D = _face_part(_box(_head, Vector3(0.065, 0.014, 0.012), Vector3(0.078 * side, 0.255, 0.18), HAIR, 0.0, false))
		brow.rotation.z = -0.18 * side
		_face_part(_sphere(_head, 0.028, Vector3(0.12 * side, 0.13, 0.155), BLUSH, 0.0, false, false)).scale = Vector3(1.0, 0.55, 0.4)
	for k: int in 3:  # a small smile made of three ink dashes
		var dash: MeshInstance3D = _face_part(_box(_head, Vector3(0.024, 0.009, 0.01), Vector3((k - 1) * 0.02, 0.105 - (0.006 if k == 1 else 0.0), 0.196), FACE_INK, 0.0, false))
		dash.rotation.z = (k - 1) * 0.45


# ---- shape helpers (each part gets the paper look: flat colour + ink outline) -------------------

func _pivot(parent: Node3D, at: Vector3) -> Node3D:
	var node: Node3D = Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


func _material(color: Color, glow: float = 0.0, outline: bool = true, lit: bool = true) -> StandardMaterial3D:
	var key: String = "%s|%s|%s|%s" % [color.to_html(), glow, outline, lit]
	if _materials.has(key):
		return _materials[key]
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	if not lit:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if outline:
		material.next_pass = INK
	_materials[key] = material
	return material


func _add(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, glow: float, outline: bool, lit: bool = true) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _material(color, glow, outline, lit)
	part.position = at
	parent.add_child(part)
	return part


func _sphere(parent: Node3D, radius: float, at: Vector3, color: Color, glow: float = 0.0, half: bool = false, outline: bool = true) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * (1.0 if half else 2.0)
	mesh.is_hemisphere = half
	mesh.radial_segments = 16
	mesh.rings = 8
	return _add(parent, mesh, at, color, glow, outline)


func _cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, color: Color, glow: float = 0.0) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 1
	return _add(parent, mesh, at, color, glow, true)


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: float = 0.0, outline: bool = true) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, at, color, glow, outline)


func _prism(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: float = 0.0) -> MeshInstance3D:
	var mesh: PrismMesh = PrismMesh.new()
	mesh.size = size
	return _add(parent, mesh, at, color, glow, true)


func _torus(parent: Node3D, inner: float, outer: float, at: Vector3, rotation_deg: Vector3, color: Color, glow: float = 0.0) -> MeshInstance3D:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 20
	mesh.ring_segments = 8
	var part: MeshInstance3D = _add(parent, mesh, at, color, glow, glow <= 0.0)
	part.rotation_degrees = rotation_deg
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


## Face details: unshaded (always crisp), no shadow.
func _face_part(part: MeshInstance3D) -> MeshInstance3D:
	var material: StandardMaterial3D = (part.material_override as StandardMaterial3D)
	part.material_override = _material(material.albedo_color, 0.0, false, false)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part
