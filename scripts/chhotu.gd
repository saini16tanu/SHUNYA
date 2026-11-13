class_name Chhotu
extends Node3D
## Chhotu, the baby wormhole-worm: a chain of glowing purple spheres floating beside Ira, over her
## left shoulder. Visual only: he reads Ira (position, facing, teleport cooldown) and never changes her.
## Bright and pulsing when teleport is ready, dim while it recharges.
##
## His body leans diagonally: out to the side, a little up and a little back. So the spheres never
## line up with the camera, whether it looks from behind (3D) or from the side (2D). A wave runs from
## head to tail so he wiggles like a small worm.
##
## Before he meets Ira (`ira` empty, the opening scene) he is "free": his head sits exactly at
## `free_position` and looks along `look_yaw`, so a story script can drop, bounce and turn him.
## `join(ira)` makes him fly to her shoulder and follow her from then on.

const SEGMENTS: int = 5
const SPACING: float = 0.2
const INK: Material = preload("res://art/ink_outline.tres")
const BRIGHT: Color = Color(0.69, 0.5, 1.0)
const DIM: Color = Color(0.55, 0.5, 0.65)

@export var ira: Ira
@export var follow_half_life: float = 0.15
@export var offset_behind: float = 0.35
@export var offset_side: float = 0.7  ## beside her left shoulder, so he doesn't hide behind her head
@export var offset_up: float = 1.5
@export var body_side: float = 0.75  ## the body's direction, head to tail: out to the side...
@export var body_up: float = 0.45  ## ...a little up...
@export var body_back: float = 0.65  ## ...and a little back
@export var wiggle_size: float = 0.05
@export var wiggle_speed: float = 6.0

var free_position: Vector3 = Vector3.ZERO
var look_yaw: float = 0.0  ## free mode: where he looks (0 = +Z, same as Ira's facing angle)
var glow: float = 1.0
var _time: float = 0.0
var _segments: Array[MeshInstance3D] = []
var _facing: Vector3 = Vector3.FORWARD  ## Ira's facing, smoothed, so he swings round gently
var _material: StandardMaterial3D
var _light: OmniLight3D


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = BRIGHT
	_material.emission_enabled = true
	_material.emission = Color(0.55, 0.3, 1.0)
	_material.roughness = 0.6
	_material.next_pass = INK
	free_position = global_position
	_facing = ira.facing if ira != null else look_direction()
	var start: Vector3 = _target() if ira != null else free_position
	for i: int in SEGMENTS:
		var radius: float = lerpf(0.13, 0.06, float(i) / float(SEGMENTS - 1))
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = radius
		sphere.height = radius * 2.0
		var segment: MeshInstance3D = MeshInstance3D.new()
		segment.mesh = sphere
		segment.material_override = _material
		segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		segment.top_level = true  # moves in world space, not with this node
		add_child(segment)
		segment.global_position = start + _body_offset(i)
		_segments.append(segment)
	_add_eyes(_segments[0])
	_light = OmniLight3D.new()
	_light.light_color = Color(0.6, 0.4, 1.0)  # a purple tint on the paper, not a white spot
	_light.omni_range = 2.5
	_segments[0].add_child(_light)


## He meets Ira: from now on he floats beside her and his glow shows her teleport.
func join(new_ira: Ira) -> void:
	ira = new_ira


## Turns horizontal direction `from` part of the way (`weight` 0..1) toward `to`, round the up axis.
## (Vector3.slerp built its own axis from a cross product; when the two directions were almost
## opposite that axis came out slightly longer than 1 and Godot printed "must be normalized".)
static func turn_toward(from: Vector3, to: Vector3, weight: float) -> Vector3:
	var flat_from: Vector3 = Vector3(from.x, 0.0, from.z)
	var flat_to: Vector3 = Vector3(to.x, 0.0, to.z)
	if flat_to.length_squared() < 0.000001:
		return from
	if flat_from.length_squared() < 0.000001:
		return flat_to.normalized()
	var angle: float = flat_from.signed_angle_to(flat_to, Vector3.UP)
	if absf(angle) < 0.0001:
		return flat_to.normalized()  # already there: no rotation, no axis needed
	var axis: Vector3 = Vector3.UP.normalized()  # exactly unit length
	return flat_from.normalized().rotated(axis, angle * clampf(weight, 0.0, 1.0)).normalized()


func look_direction() -> Vector3:
	return Vector3(sin(look_yaw), 0.0, cos(look_yaw))


func _process(delta: float) -> void:
	_time += delta
	var want: Vector3 = ira.facing if ira != null else look_direction()
	_facing = turn_toward(_facing, want, 1.0 - pow(2.0, -delta / 0.12))
	var head: MeshInstance3D = _segments[0]
	if ira != null:
		head.global_position = head.global_position.lerp(_target(), 1.0 - pow(2.0, -delta / follow_half_life))
	else:
		head.global_position = free_position
	head.look_at(head.global_position + want, Vector3.UP)  # eyes look where she (or he) looks
	for i: int in range(1, SEGMENTS):  # each segment chases its spot a bit later than the one before
		var segment: MeshInstance3D = _segments[i]
		var lag: float = follow_half_life * 0.4 * i
		var goal: Vector3 = head.global_position + _body_offset(i)
		var pos: Vector3 = segment.global_position.lerp(goal, 1.0 - pow(2.0, -delta / lag))
		var previous: Vector3 = _segments[i - 1].global_position
		segment.global_position = previous + (pos - previous).limit_length(SPACING * 1.6)  # stay joined
	_update_glow(delta)


## Where segment `index` sits relative to the head: along the slanted body, plus the worm wave.
func _body_offset(index: int) -> Vector3:
	var right: Vector3 = _facing.cross(Vector3.UP)
	var along: Vector3 = (-right * body_side + Vector3.UP * body_up - _facing * body_back).normalized()
	var across: Vector3 = along.cross(Vector3.UP).normalized()  # sideways to the body
	var bend: Vector3 = along.cross(across)  # the body's own "up"
	var phase: float = _time * wiggle_speed - index * 1.2
	var amount: float = wiggle_size * float(index) / float(SEGMENTS - 1)  # the tail swings most
	var wave: Vector3 = across * sin(phase) + bend * 0.6 * cos(phase)
	return along * SPACING * index + wave * amount


func _target() -> Vector3:
	var bob: Vector3 = Vector3.UP * 0.08 * sin(_time * 2.5)
	var right: Vector3 = ira.facing.cross(Vector3.UP)
	return ira.global_position + Vector3.UP * offset_up - ira.facing * offset_behind - right * offset_side + bob


func _update_glow(delta: float) -> void:
	var ready: bool = ira == null or ira.is_teleport_ready()
	var want: float = 1.0 if ready else lerpf(0.1, 0.45, ira.teleport_ready_ratio())
	glow = lerpf(glow, want, 1.0 - pow(2.0, -delta / 0.06))
	var pulse: float = 0.85 + 0.15 * sin(_time * 5.0) if ready else 1.0
	_material.albedo_color = DIM.lerp(BRIGHT, glow)
	_material.emission_energy_multiplier = 0.1 + 1.1 * glow * pulse
	_light.light_energy = 0.05 + 0.7 * glow * pulse


func _add_eyes(head: MeshInstance3D) -> void:
	var eye_mesh: SphereMesh = SphereMesh.new()
	eye_mesh.radius = 0.022
	eye_mesh.height = 0.044
	var eye_material: StandardMaterial3D = StandardMaterial3D.new()
	eye_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_material.albedo_color = Color(0.1, 0.08, 0.12)
	for side: float in [-1.0, 1.0]:
		var eye: MeshInstance3D = MeshInstance3D.new()
		eye.mesh = eye_mesh
		eye.material_override = eye_material
		eye.position = Vector3(0.045 * side, 0.04, -0.11)  # look_at points -Z forward
		head.add_child(eye)


## Read-only view of the body for tests: [centre, radius] per segment, head first.
func segment_spheres() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for segment: MeshInstance3D in _segments:
		var p: Vector3 = segment.global_position
		out.append(Vector4(p.x, p.y, p.z, (segment.mesh as SphereMesh).radius))
	return out
