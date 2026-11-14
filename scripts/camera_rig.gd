class_name CameraRig
extends Node3D
## Third-person orbit camera round Ira. Free mouse look: during gameplay the mouse is captured
## (autoload GameInput) and moving it orbits the camera round her and tilts it up/down, no button.
## The arrow keys also turn (left/right) and tilt (up/down). Mouse sensitivity and invert Y come
## from Settings (autoload Sound). ESC or any menu releases the mouse.
##
## In 2D (Aayam Chakra) it swings to a side view and becomes orthographic. The swing is a "dolly
## zoom": the camera backs away while its lens narrows, so Ira keeps the same size on screen and the
## final jump to orthographic is invisible. In 2D it shows only the "slice" of the world from
## DimensionSystem.FLAT_FRONT in front of Ira's plane to FLAT_BEHIND behind it - the same slice
## that is solid for her in 2D.
##
## In 3D a SpringArm3D sweeps a small ball from Ira back toward the camera. When a wall or block is
## in the way the camera jumps in front of it at once (so it never looks through paper), then slides
## back out smoothly once the way is clear. In 2D the arm is ignored: the side view needs the
## full distance, and the near-plane slice already hides what is in front.

const FOV_3D: float = 60.0
const FOV_FLAT_END: float = 4.0  ## lens at the end of the swing, right before orthographic
const PITCH_FLAT: float = -3.0

@export var target: Node3D
@export var distance: float = 6.5
@export var pitch_degrees: float = -24.0
@export var turn_speed_degrees: float = 110.0  ## arrow keys left/right
@export var tilt_speed_degrees: float = 60.0  ## arrow keys up/down
@export var follow_half_life: float = 0.1  ## seconds to close half the gap to Ira
@export var flat_view_height: float = 9.0  ## metres of world the 2D view shows top to bottom
@export var blend_seconds: float = 0.6
@export var look_height: float = 1.0  ## aim at her chest, not her feet
@export var mouse_turn: float = 0.004  ## radians per pixel of mouse movement (x sensitivity)
@export var mouse_tilt: float = 0.12  ## degrees per pixel of mouse movement up/down (x sensitivity)
@export var pitch_range: Vector2 = Vector2(-65.0, 10.0)
@export var return_half_life: float = 0.25  ## seconds to win back half the room after a wall is gone

var yaw: float = 0.0  ## 3D view direction (Q/E)
var side_yaw: float = 0.0  ## 2D view direction: `yaw` snapped to the nearest world axis
var flat_blend: float = 0.0  ## 0 = 3D view, 1 = 2D side view
## Inside a poster (Poster Walk): the 2D view shows only the poster and what is behind it.
var poster_mode: bool = false
var _slice_front: float = DimensionSystem.FLAT_FRONT
var _shake_left: float = 0.0
var _shake_time: float = 0.0
var _shake_size: float = 0.0
var arm_length: float = 0.0  ## how far behind Ira the camera may be right now (3D), smoothed
var _focus: Vector3 = Vector3.ZERO
var _first_physics_frame: int = 0

@onready var camera: Camera3D = $Camera
@onready var spring_arm: SpringArm3D = $SpringArm


func _ready() -> void:
	add_to_group("camera_rigs")
	DimensionManager.dimension_changed.connect(_on_dimension_changed)
	spring_arm.spring_length = distance
	spring_arm.collision_mask = 1 | Neighbourhood.CAMERA_ONLY_LAYER  # also trees and house walls
	arm_length = distance
	_first_physics_frame = Engine.get_physics_frames() + 2  # the arm has measured by then
	var body: CollisionObject3D = target as CollisionObject3D
	if body != null:
		spring_arm.add_excluded_object(body.get_rid())  # Ira herself is never "in the way"
	if target != null:
		_focus = _target_point()
	_apply_pose()


## The yaw that "forward" and "right" are measured from: the 3D view, or the side view in 2D.
func move_yaw() -> float:
	return side_yaw if DimensionManager.is_flat() else yaw


func _on_dimension_changed(_old_dim: DimensionSystem.Dim, new_dim: DimensionSystem.Dim) -> void:
	if new_dim == DimensionSystem.Dim.D2:
		side_yaw = snappedf(yaw, PI / 2.0)


func _unhandled_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion == null or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	mouse_look(motion.relative)


## A short shake (a hard landing): `size` metres at first, gone after `seconds`.
func shake(size: float, seconds: float) -> void:
	_shake_size = size
	_shake_time = seconds
	_shake_left = seconds


func is_shaking() -> bool:
	return _shake_left > 0.0


## The mouse moved by `pixels` (captured): sideways orbits round Ira, up/down tilts (mouse up =
## look up, unless Settings > Invert Y). Ignored in 2D: the side view stays fixed.
func mouse_look(pixels: Vector2) -> void:
	if DimensionManager.is_flat():
		return
	var speed: float = Sound.mouse_sensitivity
	yaw -= pixels.x * mouse_turn * speed
	var up_down: float = pixels.y * (-1.0 if Sound.invert_y else 1.0)
	pitch_degrees = clampf(pitch_degrees - up_down * mouse_tilt * speed, pitch_range.x, pitch_range.y)


func _process(delta: float) -> void:
	if not DimensionManager.is_flat():
		yaw += deg_to_rad(turn_speed_degrees) * Input.get_axis("camera_right", "camera_left") * delta
		pitch_degrees = clampf(pitch_degrees + tilt_speed_degrees * Input.get_axis("camera_down", "camera_up") * delta, pitch_range.x, pitch_range.y)
	var goal: float = 1.0 if DimensionManager.is_flat() else 0.0
	flat_blend = move_toward(flat_blend, goal, delta / blend_seconds)
	if target != null:
		_focus = _focus.lerp(_target_point(), 1.0 - pow(2.0, -delta / follow_half_life))
	_update_arm_length(delta)
	_slice_front = move_toward(_slice_front, 0.3 if poster_mode else DimensionSystem.FLAT_FRONT, delta * 8.0)
	_apply_pose()
	if _shake_left > 0.0:
		_shake_left = maxf(_shake_left - delta, 0.0)
		var strength: float = _shake_size * _shake_left / _shake_time
		camera.position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * strength


## Snap in when something blocks the view, ease back out when it is gone.
func _update_arm_length(delta: float) -> void:
	var room: float = distance
	if Engine.get_physics_frames() >= _first_physics_frame:
		room = minf(spring_arm.get_hit_length(), distance)
	if room < arm_length:
		arm_length = room
	else:
		arm_length = lerpf(arm_length, room, 1.0 - pow(2.0, -delta / return_half_life))


func _target_point() -> Vector3:
	return target.global_position + Vector3.UP * look_height


func _apply_pose() -> void:
	var t: float = smoothstep(0.0, 1.0, flat_blend)
	var view_yaw: float = lerp_angle(yaw, side_yaw, t)
	var pitch: float = deg_to_rad(lerpf(pitch_degrees, PITCH_FLAT, t))
	var fov: float = lerpf(FOV_3D, FOV_FLAT_END, t)
	var frame_3d: float = 2.0 * distance * tan(deg_to_rad(FOV_3D) * 0.5)  # world height on screen
	var frame_height: float = lerpf(frame_3d, flat_view_height, t)
	var dist: float = frame_height / (2.0 * tan(deg_to_rad(fov) * 0.5))
	var view_basis: Basis = Basis(Vector3.UP, view_yaw) * Basis(Vector3.RIGHT, pitch)
	global_transform = Transform3D(view_basis, _focus)  # the arm casts and the camera sits along +Z
	var cam_dist: float = lerpf(minf(arm_length, dist), dist, t)  # 2D ignores the arm
	camera.position = Vector3(0.0, 0.0, cam_dist)  # cameras look along -Z, back at Ira
	var t3: float = t * t * t
	camera.far = lerpf(cam_dist + 120.0, cam_dist + DimensionSystem.FLAT_BEHIND, t3)
	camera.near = lerpf(0.05, maxf(cam_dist - _slice_front, 0.05), t3)
	if flat_blend >= 1.0:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = flat_view_height
	else:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = fov
