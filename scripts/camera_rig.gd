class_name CameraRig
extends Node3D
## Third-person camera behind and above Ira; Q/E turn it round her.
##
## In 2D (Aayam Chakra) it swings to a side view and becomes orthographic. The swing is a "dolly
## zoom": the camera backs away while its lens narrows, so Ira keeps the same size on screen and the
## final jump to orthographic is invisible. In 2D it also hides everything more than SLICE_DEPTH
## in front of Ira's plane, so the side view shows a clean slice of the world.

const FOV_3D: float = 60.0
const FOV_FLAT_END: float = 4.0  ## lens at the end of the swing, right before orthographic
const PITCH_FLAT: float = -3.0
const SLICE_DEPTH: float = 3.0

@export var target: Node3D
@export var distance: float = 6.5
@export var pitch_degrees: float = -24.0
@export var turn_speed_degrees: float = 110.0
@export var follow_half_life: float = 0.1  ## seconds to close half the gap to Ira
@export var flat_view_height: float = 9.0  ## metres of world the 2D view shows top to bottom
@export var blend_seconds: float = 0.6
@export var look_height: float = 1.0  ## aim at her chest, not her feet

var yaw: float = 0.0  ## 3D view direction (Q/E)
var side_yaw: float = 0.0  ## 2D view direction: `yaw` snapped to the nearest world axis
var flat_blend: float = 0.0  ## 0 = 3D view, 1 = 2D side view
var _focus: Vector3 = Vector3.ZERO

@onready var camera: Camera3D = $Camera


func _ready() -> void:
	DimensionManager.dimension_changed.connect(_on_dimension_changed)
	if target != null:
		_focus = _target_point()
	_apply_pose()


## The yaw that "forward" and "right" are measured from: the 3D view, or the side view in 2D.
func move_yaw() -> float:
	return side_yaw if DimensionManager.is_flat() else yaw


func _on_dimension_changed(_old_dim: DimensionSystem.Dim, new_dim: DimensionSystem.Dim) -> void:
	if new_dim == DimensionSystem.Dim.D2:
		side_yaw = snappedf(yaw, PI / 2.0)


func _process(delta: float) -> void:
	if not DimensionManager.is_flat():
		yaw += deg_to_rad(turn_speed_degrees) * Input.get_axis("camera_right", "camera_left") * delta
	var goal: float = 1.0 if DimensionManager.is_flat() else 0.0
	flat_blend = move_toward(flat_blend, goal, delta / blend_seconds)
	if target != null:
		_focus = _focus.lerp(_target_point(), 1.0 - pow(2.0, -delta / follow_half_life))
	_apply_pose()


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
	global_transform = Transform3D(view_basis, _focus + view_basis.z * dist)  # cameras look along -Z
	camera.far = dist + 120.0
	camera.near = lerpf(0.05, maxf(dist - SLICE_DEPTH, 0.05), t * t * t)
	if flat_blend >= 1.0:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = flat_view_height
	else:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = fov
