class_name IraLook
extends Node3D
## Ira's look, built from Godot shapes in SHUNYA's paper-craft style (flat colours + ink outlines,
## no downloads). Slim and slender: fair skin, light freckles, big blue-grey eyes with highlights,
## rosy cheeks, a small smile; chestnut-brown hair in two space buns with a small star clip; a
## fitted pastel-lavender cropped hoodie with a soft purple glow trim (Chhotu's colour), a denim
## skirt, striped knee socks, white sneakers and a small moon-shaped backpack.
## The "champion" variant (Chamak Nagar) is the same design in black and gold with a crown headset.
## Face is on +Z (her right hand is on -X), origin at her feet. Slightly big head for a cute,
## clear silhouette from far away (two buns on top read even as a tiny shape).
##
## Life (driven by Ira: set_motion / on_jump / on_land / happy): breathing, blinking, a look-around
## when idle, run bounce with swinging limbs, squash and stretch, buns that bounce on a spring, and
## a happy pose. In 2D the Flattener above turns it into a flat paper cutout of the same design.

const INK: Material = preload("res://art/ink_outline.tres")
const IDLE_LOOK_AFTER: float = 4.0
const HAPPY_SECONDS: float = 0.9

## Every colour of the outfit, per variant.
const PALETTES: Dictionary = {
	"memory_finder": {
		"skin": Color(0.98, 0.86, 0.78), "hair": Color(0.45, 0.26, 0.16), "hair_dark": Color(0.36, 0.2, 0.12),
		"eye": Color(0.45, 0.55, 0.66), "cheek": Color(0.97, 0.6, 0.62), "freckle": Color(0.78, 0.55, 0.44),
		"hoodie": Color(0.8, 0.74, 0.95), "hoodie_dark": Color(0.7, 0.63, 0.88), "trim": Color(0.66, 0.4, 1.0),
		"skirt": Color(0.36, 0.5, 0.72), "skirt_seam": Color(0.88, 0.78, 0.5),
		"sock": Color(0.98, 0.97, 0.95), "stripe": Color(0.72, 0.62, 0.92),
		"shoe": Color(0.98, 0.98, 0.97), "sole": Color(0.82, 0.8, 0.84), "lace": Color(0.66, 0.4, 1.0),
		"moon": Color(0.98, 0.9, 0.55), "moon_dark": Color(0.85, 0.74, 0.4), "clip": Color(1.0, 0.85, 0.35),
		"glow": 1.6,
	},
	"champion": {
		"skin": Color(0.98, 0.86, 0.78), "hair": Color(0.1, 0.08, 0.09), "hair_dark": Color(0.05, 0.04, 0.05),
		"eye": Color(0.45, 0.55, 0.66), "cheek": Color(0.97, 0.6, 0.62), "freckle": Color(0.78, 0.55, 0.44),
		"hoodie": Color(0.1, 0.09, 0.11), "hoodie_dark": Color(0.06, 0.05, 0.07), "trim": Color(1.0, 0.78, 0.25),
		"skirt": Color(0.12, 0.11, 0.14), "skirt_seam": Color(1.0, 0.78, 0.25),
		"sock": Color(0.1, 0.09, 0.11), "stripe": Color(1.0, 0.78, 0.25),
		"shoe": Color(1.0, 0.8, 0.3), "sole": Color(0.1, 0.09, 0.11), "lace": Color(0.1, 0.09, 0.11),
		"moon": Color(1.0, 0.8, 0.3), "moon_dark": Color(0.8, 0.6, 0.2), "clip": Color(1.0, 0.85, 0.35),
		"glow": 1.2,
	},
}

@export_enum("memory_finder", "champion") var variant: String = "memory_finder"

var speed: float = 0.0
var on_floor: bool = true
var vertical_speed: float = 0.0
var hanging: bool = false  ## arms up, holding a ledge

var _time: float = 0.0
var _run_phase: float = 0.0
var _idle_time: float = 0.0
var _happy_left: float = 0.0
var _squash: Vector3 = Vector3.ONE
var _last_vertical: float = 0.0
var _materials: Dictionary = {}
var _pal: Dictionary = {}
## Spring for the buns and the backpack: x = bounce up/down, y = side to side.
var _bounce: Vector2 = Vector2.ZERO
var _bounce_speed: Vector2 = Vector2.ZERO

var _body: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _buns: Array[Node3D] = []
var _pack: Node3D
var _eyes: Array[Node3D] = []
var _smile: Node3D


func _ready() -> void:
	_pal = PALETTES.get(variant, PALETTES["memory_finder"])
	_body = _pivot(self, Vector3.ZERO)
	_leg_l = _build_leg(-1.0)
	_leg_r = _build_leg(1.0)
	_build_skirt()
	_torso = _pivot(_body, Vector3(0, 0.5, 0))
	_build_hoodie()
	_build_backpack()
	_arm_l = _build_arm(-1.0)
	_arm_r = _build_arm(1.0)
	_head = _pivot(_torso, Vector3(0, 0.33, 0))
	_build_head()


## Ira tells her look how she moves, every physics step.
func set_motion(ground_speed: float, is_on_floor: bool, vertical: float) -> void:
	speed = ground_speed
	on_floor = is_on_floor
	vertical_speed = vertical


func on_jump(long: bool) -> void:
	_squash = Vector3(0.84, 1.2, 0.84) if not long else Vector3(0.8, 1.12, 1.15)
	_bounce_speed.x += 4.0 if long else 2.5


func on_land(strength: float) -> void:
	_squash = Vector3(1.0 + 0.22 * strength, 1.0 - 0.28 * strength, 1.0 + 0.22 * strength)
	_bounce_speed.x -= 5.0 * strength


func happy() -> void:
	_happy_left = HAPPY_SECONDS
	_squash = Vector3(0.9, 1.12, 0.9)
	_bounce_speed += Vector2(3.0, 2.0)


func set_hanging(on: bool) -> void:
	hanging = on


func is_happy() -> bool:
	return _happy_left > 0.0


## How far the buns are bouncing right now (0 = still).
func bun_bounce() -> float:
	return _bounce.length()


## Names of the outfit pieces (for tests: the old outfit must be gone).
func part_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	_collect_names(self, names)
	return names


func _collect_names(node: Node, names: PackedStringArray) -> void:
	for child: Node in node.get_children():
		names.append(str(child.name))
		_collect_names(child, names)


func _process(delta: float) -> void:
	_time += delta
	var run: float = clampf(speed / 5.0, 0.0, 1.0) if on_floor else 0.0
	_run_phase += delta * (4.0 + 9.0 * run)
	_idle_time = _idle_time + delta if (speed < 0.3 and on_floor and _happy_left <= 0.0) else 0.0
	_happy_left = maxf(_happy_left - delta, 0.0)
	_squash = _squash.lerp(Vector3.ONE, 1.0 - exp(-delta * 11.0))
	_body.scale = _squash
	var swing: float = sin(_run_phase)
	_body.position.y = absf(swing) * 0.06 * run  # run bounce
	_torso.rotation.x = 0.12 * run
	var breath: float = sin(_time * 2.4) * (1.0 - run)
	_torso.scale = Vector3(1.0 + 0.015 * breath, 1.0 + 0.022 * breath, 1.0 + 0.015 * breath)
	var legs: float = 0.75 * swing * run
	var arm_lift: float = 0.1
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
	if _happy_left > 0.0:  # arms up, a little hop, eyes squeezed in a smile (^ ^)
		var p: float = 1.0 - _happy_left / HAPPY_SECONDS
		raise = sin(p * PI)
		_body.position.y += 0.14 * sin(minf(p * 2.0, 1.0) * PI)
	if hanging:  # both hands up on the ledge, legs together
		raise = 1.0
		_leg_l.rotation.x = 0.1
		_leg_r.rotation.x = -0.1
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, -arm_lift - 2.3 * raise, 1.0 - exp(-delta * 14.0))
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, arm_lift + 2.3 * raise, 1.0 - exp(-delta * 14.0))
	for eye: Node3D in _eyes:
		eye.scale.y = lerpf(eye.scale.y, 0.25 if raise > 0.3 and not hanging else _blink(), 1.0 - exp(-delta * 20.0))
	_smile.scale = Vector3.ONE * (1.0 + 0.5 * raise)
	var look: float = 0.0
	if _idle_time > IDLE_LOOK_AFTER:
		var t: float = _idle_time - IDLE_LOOK_AFTER
		look = sin(t * 1.1) * 0.65 * minf(t, 1.0)
	_head.rotation.y = lerpf(_head.rotation.y, look, 1.0 - exp(-delta * 4.0))
	_head.rotation.x = 0.03 * breath - 0.08 * run
	_update_springs(delta, swing, run)


## Buns and backpack: a damped spring kicked by steps, jumps and landings.
func _update_springs(delta: float, swing: float, run: float) -> void:
	var vertical_change: float = (vertical_speed - _last_vertical) if not on_floor else 0.0
	_last_vertical = vertical_speed
	var target: Vector2 = Vector2(0.25 * absf(swing) * run + clampf(-vertical_speed * 0.03, -0.25, 0.3), 0.2 * swing * run)
	_bounce_speed += ((target - _bounce) * 90.0 - _bounce_speed * 8.0) * delta
	_bounce_speed.x -= vertical_change * 0.03
	_bounce += _bounce_speed * delta
	_bounce = _bounce.clamp(Vector2(-0.5, -0.5), Vector2(0.6, 0.5))
	for i: int in _buns.size():
		var side: float = -1.0 if i == 0 else 1.0
		_buns[i].scale = Vector3(1.0 + 0.25 * _bounce.x, 1.0 - 0.3 * _bounce.x, 1.0 + 0.25 * _bounce.x)
		_buns[i].rotation.z = -0.3 * _bounce.y + 0.1 * side * _bounce.x
	_pack.rotation = Vector3(0.12 + 0.5 * _bounce.x, 0.0, 0.4 * _bounce.y)


func _blink() -> float:
	var cycle: float = fmod(_time, 3.7)
	return 0.12 if cycle > 3.58 else 1.0


func _c(key: String) -> Color:
	return _pal[key]


# ---- building ---------------------------------------------------------------------------------

## A slim leg: striped knee sock over a bare knee, and a white sneaker.
func _build_leg(side: float) -> Node3D:
	var hip: Node3D = _pivot(_body, Vector3(0.065 * side, 0.46, 0))
	hip.name = "LegL" if side < 0.0 else "LegR"
	_cylinder(hip, 0.045, 0.042, 0.2, Vector3(0, -0.1, 0), _c("skin"))  # thigh/knee
	_cylinder(hip, 0.041, 0.036, 0.2, Vector3(0, -0.29, 0), _c("sock"))  # knee sock
	for k: int in 3:  # stripes
		_torus(hip, 0.036, 0.046, Vector3(0, -0.21 - k * 0.06, 0), Vector3.ZERO, _c("stripe"))
	_box(hip, Vector3(0.09, 0.08, 0.17), Vector3(0, -0.41, 0.03), _c("shoe"))  # sneaker
	_box(hip, Vector3(0.1, 0.03, 0.19), Vector3(0, -0.445, 0.035), _c("sole"))
	_box(hip, Vector3(0.05, 0.012, 0.012), Vector3(0, -0.385, 0.12), _c("lace"), 0.0, false)
	return hip


## A short A-line denim skirt with a seam and two little pockets.
func _build_skirt() -> void:
	var skirt: MeshInstance3D = _cylinder(_body, 0.13, 0.19, 0.17, Vector3(0, 0.46, 0), _c("skirt"))
	skirt.name = "Skirt"
	_torus(_body, 0.13, 0.142, Vector3(0, 0.54, 0), Vector3.ZERO, _c("skirt_seam"))  # waistband stitch
	_box(_body, Vector3(0.012, 0.15, 0.01), Vector3(0, 0.46, 0.17), _c("skirt_seam"), 0.0, false).rotation.x = -0.35
	for side: float in [-1.0, 1.0]:
		var pocket: MeshInstance3D = _box(_body, Vector3(0.06, 0.05, 0.01), Vector3(0.08 * side, 0.48, 0.155), _c("skirt").darkened(0.12), 0.0, false)
		pocket.rotation.x = -0.35


## Fitted, cropped lavender hoodie; the hood folded at the back; a soft purple glowing trim.
func _build_hoodie() -> void:
	var body: MeshInstance3D = _cylinder(_torso, 0.13, 0.135, 0.3, Vector3(0, 0.14, 0), _c("hoodie"))
	body.name = "Hoodie"
	body.scale = Vector3(1.0, 1.0, 0.82)
	_torus(_torso, 0.128, 0.142, Vector3(0, 0.0, 0), Vector3.ZERO, _c("trim"), _pal["glow"])  # glowing hem
	_box(_torso, Vector3(0.11, 0.06, 0.02), Vector3(0, 0.05, 0.11), _c("hoodie_dark"))  # front pocket
	var hood: MeshInstance3D = _sphere(_torso, 1.0, Vector3(0, 0.27, -0.09), _c("hoodie_dark"))
	hood.scale = Vector3(0.13, 0.07, 0.06)
	_torus(_torso, 0.062, 0.074, Vector3(0, 0.3, -0.02), Vector3(90, 0, 0), _c("trim"), _pal["glow"])  # glowing neckline
	for side: float in [-1.0, 1.0]:  # drawstrings
		_box(_torso, Vector3(0.008, 0.09, 0.008), Vector3(0.03 * side, 0.22, 0.112), _c("sock"), 0.0, false)
		_sphere(_torso, 0.01, Vector3(0.03 * side, 0.17, 0.117), _c("trim"), _pal["glow"], false, false)


## A small moon-shaped backpack (a crescent) on two straps, with a tiny star charm.
func _build_backpack() -> void:
	_pack = _pivot(_torso, Vector3(0, 0.2, -0.12))
	_pack.name = "MoonPack"
	var moon: MeshInstance3D = _cylinder(_pack, 0.11, 0.11, 0.06, Vector3(0, -0.06, -0.03), _c("moon"))
	moon.rotation.x = PI / 2.0
	var bite: MeshInstance3D = _cylinder(_pack, 0.085, 0.085, 0.065, Vector3(0.06, -0.02, -0.035), _c("hoodie"))  # crescent cut-out
	bite.rotation.x = PI / 2.0
	_sphere(_pack, 0.012, Vector3(-0.05, -0.06, -0.068), _c("moon_dark"), 0.0, false, false)  # crater
	_sphere(_pack, 0.008, Vector3(-0.07, -0.1, -0.066), _c("moon_dark"), 0.0, false, false)
	_star(_pack, Vector3(0.0, -0.17, -0.04), 0.022, _c("clip"))
	for side: float in [-1.0, 1.0]:  # straps over the shoulders
		_box(_torso, Vector3(0.018, 0.2, 0.01), Vector3(0.085 * side, 0.17, 0.108), _c("hoodie_dark").darkened(0.15), 0.0, false)


func _build_arm(side: float) -> Node3D:
	var shoulder: Node3D = _pivot(_torso, Vector3(0.15 * side, 0.26, 0))
	shoulder.name = "ArmL" if side < 0.0 else "ArmR"
	_cylinder(shoulder, 0.042, 0.04, 0.2, Vector3(0, -0.1, 0), _c("hoodie"))  # sleeve
	_torus(shoulder, 0.032, 0.046, Vector3(0, -0.2, 0), Vector3.ZERO, _c("trim"), _pal["glow"])  # glowing cuff
	_cylinder(shoulder, 0.03, 0.028, 0.08, Vector3(0, -0.24, 0), _c("skin"))  # wrist
	_sphere(shoulder, 0.038, Vector3(0, -0.29, 0), _c("skin"))  # hand
	shoulder.rotation.z = 0.1 * side
	return shoulder


func _build_head() -> void:
	_sphere(_head, 0.19, Vector3(0, 0.19, 0), _c("skin"))
	var cap: MeshInstance3D = _sphere(_head, 0.205, Vector3(0, 0.225, -0.025), _c("hair"), 0.0, true)
	cap.rotation.x = -0.5
	cap.scale = Vector3(1.04, 1.0, 1.04)
	var back: MeshInstance3D = _sphere(_head, 1.0, Vector3(0, 0.12, -0.1), _c("hair"))
	back.scale = Vector3(0.19, 0.18, 0.12)
	for part: Array in [[-0.09, 0.5], [0.08, -0.5], [0.0, 0.0]]:  # soft side-swept fringe
		var fringe: MeshInstance3D = _sphere(_head, 1.0, Vector3(float(part[0]), 0.32, 0.12), _c("hair"))
		fringe.scale = Vector3(0.09, 0.045, 0.06)
		fringe.rotation.z = float(part[1])
	for side: float in [-1.0, 1.0]:  # two space buns: they make her silhouette
		var holder: Node3D = _pivot(_head, Vector3(0.13 * side, 0.36, -0.02))
		holder.name = "BunL" if side < 0.0 else "BunR"
		var bun: MeshInstance3D = _sphere(holder, 0.085, Vector3(0, 0.03, 0), _c("hair"))
		bun.scale = Vector3(1.0, 0.95, 1.0)
		var twist: MeshInstance3D = _torus(holder, 0.05, 0.07, Vector3(0, 0.03, 0), Vector3(0, 0, 25 * side), _c("hair_dark"))
		twist.scale = Vector3(1.0, 1.4, 1.0)
		_torus(holder, 0.06, 0.072, Vector3(0, -0.04, 0), Vector3.ZERO, _c("trim"), _pal["glow"] * 0.6)  # scrunchie
		_buns.append(holder)
		var strand: MeshInstance3D = _sphere(_head, 1.0, Vector3(0.175 * side, 0.12, 0.06), _c("hair"))  # face-framing strands
		strand.scale = Vector3(0.035, 0.09, 0.04)
	_star(_buns[1], Vector3(-0.05, 0.0, 0.07), 0.025, _c("clip"))  # small star clip on the right bun
	# face: big blue-grey eyes with highlights, rosy cheeks, light freckles, small smile
	for side: float in [-1.0, 1.0]:
		var white: MeshInstance3D = _face_part(_sphere(_head, 0.046, Vector3(0.072 * side, 0.18, 0.157), Color(0.99, 0.99, 0.98), 0.0, false, false))
		white.scale = Vector3(0.95, 1.2, 0.45)
		var iris: MeshInstance3D = _face_part(_sphere(white, 0.036, Vector3(0, -0.004, 0.03), _c("eye"), 0.0, false, false))
		_face_part(_sphere(iris, 0.017, Vector3(0, -0.002, 0.018), Color(0.12, 0.13, 0.18), 0.0, false, false))  # pupil
		_face_part(_sphere(iris, 0.011, Vector3(0.012, 0.014, 0.027), Color.WHITE, 0.0, false, false))  # big highlight
		_face_part(_sphere(iris, 0.005, Vector3(-0.01, -0.012, 0.027), Color.WHITE, 0.0, false, false))  # small highlight
		_eyes.append(white)
		var lash: MeshInstance3D = _face_part(_box(white, Vector3(0.08, 0.01, 0.012), Vector3(0.006 * side, 0.042, 0.02), Color(0.2, 0.12, 0.1), 0.0, false))
		lash.rotation.z = 0.2 * side
		var brow: MeshInstance3D = _face_part(_box(_head, Vector3(0.05, 0.011, 0.012), Vector3(0.072 * side, 0.255, 0.17), _c("hair_dark"), 0.0, false))
		brow.rotation.z = -0.1 * side
		_face_part(_sphere(_head, 0.03, Vector3(0.112 * side, 0.115, 0.15), _c("cheek"), 0.0, false, false)).scale = Vector3(1.0, 0.6, 0.35)
		for k: int in 3:  # light freckles over the nose and cheeks
			_face_part(_sphere(_head, 0.0055, Vector3((0.04 + k * 0.016) * side, 0.135 + (k % 2) * 0.01, 0.181 - k * 0.006), _c("freckle"), 0.0, false, false))
	_face_part(_sphere(_head, 0.011, Vector3(0, 0.14, 0.19), _c("skin").darkened(0.1), 0.0, false, false))  # nose
	_smile = _pivot(_head, Vector3(0, 0.098, 0.183))
	for k: int in 3:  # small smile
		var dash: MeshInstance3D = _face_part(_box(_smile, Vector3(0.02, 0.008, 0.01), Vector3((k - 1) * 0.016, -0.004 if k == 1 else 0.0, 0), Color(0.6, 0.25, 0.3), 0.0, false))
		dash.rotation.z = (k - 1) * 0.5
	if variant == "champion":  # crown-shaped headset
		var gold: Color = _c("trim")
		_torus(_head, 0.19, 0.212, Vector3(0, 0.3, -0.01), Vector3(0, 0, 0), gold, 1.0)
		for k: int in 5:
			var a: float = PI * (0.1 + 0.2 * k)
			var spike: MeshInstance3D = _prism(_head, Vector3(0.045, 0.075, 0.03), Vector3(cos(a) * 0.18, 0.35, sin(a) * 0.18 - 0.02), gold, 1.0)
			spike.rotation.y = -a + PI / 2.0
		for side: float in [-1.0, 1.0]:  # ear cups
			_cylinder(_head, 0.06, 0.06, 0.045, Vector3(0.2 * side, 0.18, 0), gold, 0.8).rotation.z = PI / 2.0
		var mic: MeshInstance3D = _cylinder(_head, 0.008, 0.008, 0.13, Vector3(-0.17, 0.12, 0.08), gold, 0.6)
		mic.rotation = Vector3(0.9, 0, 0.3)


## A small flat five-point star (the hair clip, the backpack charm).
func _star(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	for k: int in 5:
		var point: MeshInstance3D = _prism(parent, Vector3(radius * 0.7, radius, 0.012), at, color, 0.6)
		point.rotation.z = k * TAU / 5.0
		point.position = at + Vector3(sin(-k * TAU / 5.0), cos(k * TAU / 5.0), 0) * radius * 0.5
		point.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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


func _add(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, glow: float, outline: bool) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _material(color, glow, outline)
	part.position = at
	parent.add_child(part)
	return part


func _sphere(parent: Node3D, radius: float, at: Vector3, color: Color, glow: float = 0.0, half: bool = false, outline: bool = true) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * (1.0 if half else 2.0)
	mesh.is_hemisphere = half
	mesh.radial_segments = 14
	mesh.rings = 7
	return _add(parent, mesh, at, color, glow, outline)


func _cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, color: Color, glow: float = 0.0) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	return _add(parent, mesh, at, color, glow, true)


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: float = 0.0, outline: bool = true) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, at, color, glow, outline)


func _prism(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: float = 0.0) -> MeshInstance3D:
	var mesh: PrismMesh = PrismMesh.new()
	mesh.size = size
	return _add(parent, mesh, at, color, glow, false)


func _torus(parent: Node3D, inner: float, outer: float, at: Vector3, rotation_deg: Vector3, color: Color, glow: float = 0.0) -> MeshInstance3D:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 16
	mesh.ring_segments = 6
	var part: MeshInstance3D = _add(parent, mesh, at, color, glow, false)
	part.rotation_degrees = rotation_deg
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


## Face details: unshaded (always crisp), no shadow, no outline.
func _face_part(part: MeshInstance3D) -> MeshInstance3D:
	var material: StandardMaterial3D = part.material_override as StandardMaterial3D
	var energy: float = material.emission_energy_multiplier if material.emission_enabled else 0.0
	part.material_override = _material(material.albedo_color, energy, false, false)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part
