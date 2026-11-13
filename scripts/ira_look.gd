class_name IraLook
extends Node3D
## Ira's look, built from Godot shapes in SHUNYA's paper-craft style (flat colours + ink outlines,
## no downloads), after the concept sheet "IRA - The Memory Finder" (art/reference/):
## warm brown skin, a small bindi, big brown eyes, a gentle smile, small gold earrings; voluminous
## wavy black hair with ONE thick braid down her back and colourful beads; an olive oversized
## jacket with patches and round pins, sleeves pushed up; a maroon patterned tank and a necklace;
## cropped frayed blue jeans with tiny flowers; thread bangles; a slouchy patchwork backpack slung
## over her right shoulder with tassel keychains; olive canvas high-tops with white soles.
## The "champion" variant (Chapter 2) is the same design in gold and black with a crown headset.
## Face is on +Z (her right hand is on -X), origin at her feet. Slightly big head.
##
## Life (driven by Ira: set_motion / on_jump / on_land / happy): breathing, blinking, a look-around
## when idle, run bounce with swinging limbs, squash and stretch, a braid and backpack tassels that
## swing on springs, and a happy pose for a Yaad. In 2D the Flattener above turns it into a flat
## paper cutout of the same design.

const INK: Material = preload("res://art/ink_outline.tres")
const IDLE_LOOK_AFTER: float = 4.0
const HAPPY_SECONDS: float = 0.9
const BEADS: Array[Color] = [Color(0.85, 0.2, 0.18), Color(0.95, 0.75, 0.2), Color(0.15, 0.62, 0.6), Color(0.55, 0.3, 0.8)]
const GOLD: Color = Color(0.93, 0.74, 0.3)

## Every colour of the outfit, per variant (concept palette: dark brown, terracotta, olive, red,
## slate blue, mustard).
const PALETTES: Dictionary = {
	"memory_finder": {
		"skin": Color(0.62, 0.42, 0.3), "hair": Color(0.08, 0.06, 0.07), "eye": Color(0.36, 0.2, 0.1),
		"jacket": Color(0.45, 0.48, 0.26), "jacket_dark": Color(0.36, 0.39, 0.2), "shirt": Color(0.45, 0.13, 0.16),
		"shirt_dots": Color(0.9, 0.62, 0.35), "jeans": Color(0.33, 0.47, 0.68), "fray": Color(0.78, 0.85, 0.93),
		"shoe": Color(0.42, 0.45, 0.26), "sole": Color(0.97, 0.96, 0.92), "strap": Color(0.33, 0.22, 0.15),
		"pack": [Color(0.78, 0.4, 0.27), Color(0.9, 0.7, 0.25), Color(0.47, 0.5, 0.28), Color(0.38, 0.47, 0.6)],
		"patches": [Color(0.78, 0.4, 0.27), Color(0.38, 0.47, 0.6), Color(0.9, 0.7, 0.25)],
		"pins": [Color(0.85, 0.2, 0.18), Color(0.15, 0.62, 0.6)],
		"bindi": Color(0.55, 0.08, 0.12), "glow": 0.0,
	},
	"champion": {
		"skin": Color(0.62, 0.42, 0.3), "hair": Color(0.08, 0.06, 0.07), "eye": Color(0.36, 0.2, 0.1),
		"jacket": Color(0.1, 0.09, 0.11), "jacket_dark": Color(0.06, 0.05, 0.07), "shirt": Color(0.95, 0.75, 0.25),
		"shirt_dots": Color(0.1, 0.09, 0.11), "jeans": Color(0.12, 0.11, 0.14), "fray": Color(0.95, 0.78, 0.3),
		"shoe": Color(0.95, 0.75, 0.25), "sole": Color(0.1, 0.09, 0.11), "strap": Color(0.95, 0.75, 0.25),
		"pack": [Color(0.95, 0.75, 0.25), Color(0.1, 0.09, 0.11), Color(0.95, 0.75, 0.25), Color(0.1, 0.09, 0.11)],
		"patches": [Color(0.95, 0.75, 0.25), Color(0.95, 0.75, 0.25), Color(0.95, 0.75, 0.25)],
		"pins": [Color(0.95, 0.75, 0.25), Color(1.0, 0.9, 0.5)],
		"bindi": Color(0.95, 0.75, 0.25), "glow": 0.8,
	},
}

@export_enum("memory_finder", "champion") var variant: String = "memory_finder"

var speed: float = 0.0
var on_floor: bool = true
var vertical_speed: float = 0.0

var _time: float = 0.0
var _run_phase: float = 0.0
var _idle_time: float = 0.0
var _happy_left: float = 0.0
var _squash: Vector3 = Vector3.ONE
var _last_vertical: float = 0.0
var _materials: Dictionary = {}
var _pal: Dictionary = {}
## Spring for the braid and tassels: x = swing back/forward, y = side to side.
var _swing: Vector2 = Vector2.ZERO
var _swing_speed: Vector2 = Vector2.ZERO

var _body: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _braid: Array[Node3D] = []
var _tassels: Array[Node3D] = []
var _eyes: Array[Node3D] = []


func _ready() -> void:
	_pal = PALETTES.get(variant, PALETTES["memory_finder"])
	_body = _pivot(self, Vector3.ZERO)
	_leg_l = _build_leg(-1.0)
	_leg_r = _build_leg(1.0)
	_torso = _pivot(_body, Vector3(0, 0.42, 0))
	_build_jacket()
	_build_backpack()
	_arm_l = _build_arm(-1.0)
	_arm_r = _build_arm(1.0)
	_head = _pivot(_torso, Vector3(0, 0.46, 0))
	_build_head()


## Ira tells her look how she moves, every physics step.
func set_motion(ground_speed: float, is_on_floor: bool, vertical: float) -> void:
	speed = ground_speed
	on_floor = is_on_floor
	vertical_speed = vertical


func on_jump(long: bool) -> void:
	_squash = Vector3(0.84, 1.2, 0.84) if not long else Vector3(0.8, 1.12, 1.15)
	_swing_speed.x += 4.0 if long else 2.5


func on_land(strength: float) -> void:
	_squash = Vector3(1.0 + 0.22 * strength, 1.0 - 0.28 * strength, 1.0 + 0.22 * strength)
	_swing_speed.x -= 4.0 * strength


func happy() -> void:
	_happy_left = HAPPY_SECONDS
	_squash = Vector3(0.9, 1.12, 0.9)
	_swing_speed += Vector2(3.0, 2.0)


func is_happy() -> bool:
	return _happy_left > 0.0


func braid_swing() -> float:
	return _swing.x


func _process(delta: float) -> void:
	_time += delta
	var run: float = clampf(speed / 5.0, 0.0, 1.0) if on_floor else 0.0
	_run_phase += delta * (4.0 + 9.0 * run)
	_idle_time = _idle_time + delta if (speed < 0.3 and on_floor and _happy_left <= 0.0) else 0.0
	_happy_left = maxf(_happy_left - delta, 0.0)
	_squash = _squash.lerp(Vector3.ONE, 1.0 - exp(-delta * 11.0))
	_body.scale = _squash
	var swing: float = sin(_run_phase)
	_body.position.y = absf(swing) * 0.05 * run
	_torso.rotation.x = 0.14 * run
	var breath: float = sin(_time * 2.4) * (1.0 - run)
	_torso.scale = Vector3(1.0 + 0.012 * breath, 1.0 + 0.02 * breath, 1.0 + 0.012 * breath)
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
	if _happy_left > 0.0:  # arms up, a little hop, eyes squeezed in a smile (^ ^)
		var p: float = 1.0 - _happy_left / HAPPY_SECONDS
		raise = sin(p * PI)
		_body.position.y += 0.12 * sin(minf(p * 2.0, 1.0) * PI)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, -arm_lift - 2.3 * raise, 1.0 - exp(-delta * 14.0))
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, arm_lift + 2.3 * raise, 1.0 - exp(-delta * 14.0))
	for eye: Node3D in _eyes:
		eye.scale.y = lerpf(eye.scale.y, 0.25 if raise > 0.3 else _blink(), 1.0 - exp(-delta * 20.0))
	var look: float = 0.0
	if _idle_time > IDLE_LOOK_AFTER:
		var t: float = _idle_time - IDLE_LOOK_AFTER
		look = sin(t * 1.1) * 0.65 * minf(t, 1.0)
	_head.rotation.y = lerpf(_head.rotation.y, look, 1.0 - exp(-delta * 4.0))
	_head.rotation.x = 0.03 * breath - 0.08 * run
	_update_springs(delta, swing, run)


## Braid and tassels: a damped spring pushed by running (backwards), steps (side to side) and
## jumps/landings (kicks).
func _update_springs(delta: float, swing: float, run: float) -> void:
	var vertical_change: float = (vertical_speed - _last_vertical) if not on_floor else 0.0
	_last_vertical = vertical_speed
	var target: Vector2 = Vector2(0.35 * run + clampf(-vertical_speed * 0.04, -0.3, 0.4), 0.25 * swing * run)
	_swing_speed += ((target - _swing) * 60.0 - _swing_speed * 7.0) * delta
	_swing_speed.x -= vertical_change * 0.03
	_swing += _swing_speed * delta
	_swing = _swing.clamp(Vector2(-0.6, -0.6), Vector2(0.9, 0.6))
	for i: int in _braid.size():  # each braid segment bends a bit more than the one above it
		_braid[i].rotation = Vector3(_swing.x * (0.35 + 0.15 * i), 0.0, _swing.y * (0.4 + 0.12 * i))
	for k: int in _tassels.size():
		_tassels[k].rotation = Vector3(_swing.x * 1.4, 0.0, _swing.y * 1.6 * (1.0 if k % 2 == 0 else -1.0))


func _blink() -> float:
	var cycle: float = fmod(_time, 3.7)
	return 0.12 if cycle > 3.58 else 1.0


func _c(key: String) -> Color:
	return _pal[key]


# ---- building ---------------------------------------------------------------------------------

func _build_leg(side: float) -> Node3D:
	var hip: Node3D = _pivot(_body, Vector3(0.085 * side, 0.42, 0))
	_cylinder(hip, 0.074, 0.068, 0.25, Vector3(0, -0.125, 0), _c("jeans"))  # cropped jeans
	_torus(hip, 0.058, 0.08, Vector3(0, -0.25, 0), Vector3.ZERO, _c("fray"))  # frayed hem
	for f: Vector3 in [Vector3(0.05 * side, -0.06, 0.06), Vector3(-0.02 * side, -0.17, 0.068)]:
		_flower(hip, f)  # tiny embroidered flowers
	_cylinder(hip, 0.05, 0.05, 0.06, Vector3(0, -0.28, 0), _c("skin"))  # ankle peeking out
	_box(hip, Vector3(0.12, 0.13, 0.2), Vector3(0, -0.33, 0.03), _c("shoe"))  # olive high-top
	_box(hip, Vector3(0.135, 0.045, 0.235), Vector3(0, -0.4, 0.035), _c("sole"))  # white sole
	_box(hip, Vector3(0.125, 0.04, 0.06), Vector3(0, -0.375, 0.12), _c("sole"))  # toe cap
	for k: int in 2:  # colourful laces
		_box(hip, Vector3(0.06, 0.012, 0.012), Vector3(0, -0.29 - k * 0.03, 0.135), BEADS[k + 1], 0.0, false)
	return hip


func _build_jacket() -> void:
	_cylinder(_torso, 0.17, 0.19, 0.42, Vector3(0, 0.21, 0), _c("shirt"))  # maroon tank underneath
	for k: int in 3:  # geometric pattern on the tank
		var diamond: MeshInstance3D = _box(_torso, Vector3(0.03, 0.03, 0.01), Vector3(-0.035 + k * 0.035, 0.24, 0.19), _c("shirt_dots"), 0.0, false)
		diamond.rotation.z = PI / 4.0
	_box(_torso, Vector3(0.11, 0.012, 0.01), Vector3(0, 0.2, 0.19), _c("shirt_dots"), 0.0, false)
	_torus(_torso, 0.085, 0.095, Vector3(0, 0.43, 0.02), Vector3(-25, 0, 0), Color(0.25, 0.18, 0.15))  # necklace
	_sphere(_torso, 0.014, Vector3(0, 0.36, 0.115), GOLD, 0.3, false, false)  # pendant
	for side: float in [-1.0, 1.0]:  # open oversized jacket: two front panels and the back
		var panel: MeshInstance3D = _box(_torso, Vector3(0.17, 0.44, 0.1), Vector3(0.135 * side, 0.21, 0.13), _c("jacket"))
		panel.rotation.y = -0.38 * side
		var lapel: MeshInstance3D = _prism(_torso, Vector3(0.07, 0.17, 0.03), Vector3(0.08 * side, 0.35, 0.19), _c("jacket_dark"))
		lapel.rotation = Vector3(0, 0, PI)
	_box(_torso, Vector3(0.46, 0.44, 0.2), Vector3(0, 0.21, -0.07), _c("jacket"))  # back + sides
	_box(_torso, Vector3(0.47, 0.06, 0.24), Vector3(0, 0.0, -0.05), _c("jacket_dark"))  # hem band
	var patches: Array = _pal["patches"]
	_box(_torso, Vector3(0.07, 0.07, 0.012), Vector3(0.16, 0.13, 0.215), patches[0]).rotation.z = 0.2  # patches
	_cylinder(_torso, 0.035, 0.035, 0.012, Vector3(-0.17, 0.07, 0.205), patches[1]).rotation.x = PI / 2.0
	for k: int in 3:  # patchwork on the back, like the concept
		_box(_torso, Vector3(0.06, 0.06, 0.012), Vector3(0.1 - k * 0.08, 0.12 + (k % 2) * 0.12, -0.175), patches[k])
	var pins: Array = _pal["pins"]
	for k: int in 3:  # round pins on the jacket front
		var pin: MeshInstance3D = _cylinder(_torso, 0.021, 0.021, 0.012, Vector3(0.15 + (k % 2) * 0.03, 0.3 - k * 0.04, 0.21), pins[k % 2], _pal["glow"])
		pin.rotation.x = PI / 2.0


## Slouchy patchwork backpack, slung over her right shoulder (-X), hanging at her back-right.
func _build_backpack() -> void:
	var pack: Node3D = _pivot(_torso, Vector3(-0.13, 0.17, -0.2))
	pack.rotation = Vector3(0.1, 0.35, 0.08)
	var colors: Array = _pal["pack"]
	for k: int in 4:  # patchwork squares
		var square: MeshInstance3D = _box(pack, Vector3(0.13, 0.14, 0.12), Vector3(-0.065 + (k % 2) * 0.13, 0.07 - floori(k / 2.0) * 0.14, -0.03), colors[k])
		square.rotation.z = 0.04 * (k - 1.5)
	var flap: MeshInstance3D = _sphere(pack, 1.0, Vector3(0, 0.15, -0.03), colors[0])
	flap.scale = Vector3(0.14, 0.07, 0.08)  # slouchy top
	_box(pack, Vector3(0.03, 0.06, 0.01), Vector3(0, 0.1, -0.095), _pal["strap"])  # buckle strap
	_box(_torso, Vector3(0.045, 0.32, 0.02), Vector3(-0.11, 0.25, 0.205), _pal["strap"]).rotation.x = -0.1  # strap
	for k: int in 2:  # tassel keychains that swing
		var tassel: Node3D = _pivot(pack, Vector3(-0.09 + k * 0.18, -0.12, -0.06))
		_cylinder(tassel, 0.006, 0.006, 0.06, Vector3(0, -0.03, 0), _pal["strap"])
		_sphere(tassel, 0.015, Vector3(0, -0.065, 0), BEADS[k * 2])
		_cylinder(tassel, 0.012, 0.024, 0.07, Vector3(0, -0.11, 0), BEADS[k * 2 + 1])
		_tassels.append(tassel)


func _build_arm(side: float) -> Node3D:
	var shoulder: Node3D = _pivot(_torso, Vector3(0.225 * side, 0.38, 0))
	_cylinder(shoulder, 0.078, 0.085, 0.22, Vector3(0, -0.1, 0), _c("jacket"))  # baggy sleeve, pushed up
	_torus(shoulder, 0.055, 0.092, Vector3(0, -0.22, 0), Vector3.ZERO, _c("jacket_dark"))  # bunched cuff
	_cylinder(shoulder, 0.045, 0.042, 0.16, Vector3(0, -0.29, 0), _c("skin"))  # forearm
	for k: int in 4:  # colourful thread bangles
		_torus(shoulder, 0.043, 0.053, Vector3(0, -0.325 - k * 0.016, 0), Vector3.ZERO, BEADS[(k + (0 if side < 0 else 2)) % 4])
	_sphere(shoulder, 0.05, Vector3(0, -0.4, 0), _c("skin"))  # hand
	shoulder.rotation.z = 0.12 * side
	return shoulder


func _build_head() -> void:
	_sphere(_head, 0.2, Vector3(0, 0.2, 0), _c("skin"))
	var cap: MeshInstance3D = _sphere(_head, 0.225, Vector3(0, 0.235, -0.03), _c("hair"), 0.0, true)
	cap.rotation.x = -0.45
	cap.scale = Vector3(1.08, 1.05, 1.05)  # a bit of volume on top
	for side: float in [-1.0, 1.0]:  # voluminous wavy hair to the shoulders
		for k: int in 4:
			var wave: MeshInstance3D = _sphere(_head, 1.0, Vector3((0.2 + 0.03 * (k % 2)) * side, 0.2 - k * 0.09, -0.05 - 0.012 * k), _c("hair"))
			wave.scale = Vector3(0.08, 0.085, 0.11)
		_sphere(_head, 0.016, Vector3(0.215 * side, 0.12, 0.04), BEADS[1 if side > 0 else 2], _pal["glow"])  # beads in the waves
		_sphere(_head, 0.012, Vector3(0.198 * side, 0.15, 0.03), GOLD, 0.3, false, false)  # small earring
	var back: MeshInstance3D = _sphere(_head, 1.0, Vector3(0, 0.07, -0.14), _c("hair"))
	back.scale = Vector3(0.22, 0.24, 0.11)
	for part: Array in [[-0.1, 0.45], [0.1, -0.45], [0.0, 0.0]]:  # soft wavy fringe
		var fringe: MeshInstance3D = _sphere(_head, 1.0, Vector3(float(part[0]), 0.34, 0.11), _c("hair"))
		fringe.scale = Vector3(0.1, 0.05, 0.08)
		fringe.rotation.z = float(part[1])
	# ONE thick braid down her back with colourful beads (hangs clear of the backpack)
	var top: Node3D = _pivot(_head, Vector3(0, 0.03, -0.19))
	top.rotation.x = 0.4
	var parent: Node3D = top
	for i: int in 7:
		var segment: Node3D = _pivot(parent, Vector3(0, -0.085 if i > 0 else 0.0, 0))
		var lump: MeshInstance3D = _sphere(segment, 0.056 - i * 0.004, Vector3(0, -0.043, 0), _c("hair"))
		lump.scale = Vector3(1.0, 1.1, 0.85)
		lump.rotation.z = 0.35 * (1.0 if i % 2 == 0 else -1.0)  # plaited look
		if i % 2 == 1:
			_sphere(segment, 0.022, Vector3(0.03, -0.07, 0.01), BEADS[floori(i / 2.0) % 4], _pal["glow"])
		_braid.append(segment)
		parent = segment
	_sphere(parent, 0.028, Vector3(0, -0.12, 0), BEADS[3], _pal["glow"])  # tie at the end
	# face
	for side: float in [-1.0, 1.0]:
		var white: MeshInstance3D = _face_part(_sphere(_head, 0.046, Vector3(0.078 * side, 0.18, 0.168), Color(0.98, 0.97, 0.95), 0.0, false, false))
		white.scale = Vector3(1.0, 1.15, 0.45)
		var iris: MeshInstance3D = _face_part(_sphere(white, 0.034, Vector3(0, -0.003, 0.03), _c("eye"), 0.0, false, false))
		_face_part(_sphere(iris, 0.016, Vector3(0, 0, 0.018), Color(0.06, 0.04, 0.05), 0.0, false, false))  # pupil
		_face_part(_sphere(iris, 0.009, Vector3(0.012, 0.014, 0.026), Color.WHITE, 0.0, false, false))  # sparkle
		_eyes.append(white)
		var lash: MeshInstance3D = _face_part(_box(white, Vector3(0.08, 0.012, 0.012), Vector3(0, 0.04, 0.02), Color(0.06, 0.04, 0.05), 0.0, false))
		lash.rotation.z = 0.15 * side
		var brow: MeshInstance3D = _face_part(_box(_head, Vector3(0.06, 0.014, 0.012), Vector3(0.078 * side, 0.262, 0.18), _c("hair"), 0.0, false))
		brow.rotation.z = -0.12 * side
		_face_part(_sphere(_head, 0.026, Vector3(0.125 * side, 0.12, 0.155), Color(0.82, 0.45, 0.4), 0.0, false, false)).scale = Vector3(1.0, 0.55, 0.4)
	_face_part(_sphere(_head, 0.012, Vector3(0, 0.275, 0.19), _c("bindi"), _pal["glow"], false, false))  # small bindi
	_face_part(_sphere(_head, 0.012, Vector3(0, 0.145, 0.2), _c("skin").darkened(0.12), 0.0, false, false))  # nose
	for k: int in 3:  # gentle smile
		var dash: MeshInstance3D = _face_part(_box(_head, Vector3(0.024, 0.009, 0.01), Vector3((k - 1) * 0.02, 0.1 - (0.006 if k == 1 else 0.0), 0.196), Color(0.35, 0.12, 0.12), 0.0, false))
		dash.rotation.z = (k - 1) * 0.45
	if variant == "champion":  # crown-shaped headset
		_torus(_head, 0.2, 0.225, Vector3(0, 0.33, -0.01), Vector3.ZERO, _c("shirt"), 1.0)
		for k: int in 5:
			var a: float = PI * (0.1 + 0.2 * k)
			var spike: MeshInstance3D = _prism(_head, Vector3(0.05, 0.08, 0.03), Vector3(cos(a) * 0.19, 0.39, sin(a) * 0.19 - 0.02), _c("shirt"), 1.0)
			spike.rotation.y = -a + PI / 2.0
		for side: float in [-1.0, 1.0]:
			_cylinder(_head, 0.065, 0.065, 0.05, Vector3(0.21 * side, 0.19, 0), _c("shirt"), 0.8).rotation.z = PI / 2.0


func _flower(parent: Node3D, at: Vector3) -> void:
	for k: int in 4:
		var a: float = k * PI / 2.0
		_sphere(parent, 0.008, at + Vector3(cos(a) * 0.01, sin(a) * 0.01, 0), Color(0.98, 0.9, 0.95), 0.0, false, false)
	_sphere(parent, 0.007, at + Vector3(0, 0, 0.004), Color(0.95, 0.75, 0.2), 0.0, false, false)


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
	return _add(parent, mesh, at, color, glow, true)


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
