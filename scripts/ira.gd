class_name Ira
extends CharacterBody3D
## Ira, the hero. Moves relative to the camera, jumps, teleports (Tez-Keeda) and becomes a flat
## paper cutout in 2D (Aayam Chakra). Movement and teleport are plain functions that take their
## input as arguments, so the tests can call them without a keyboard.

signal teleported(from: Vector3, to: Vector3)

const BURST: PackedScene = preload("res://scenes/teleport_burst.tscn")
const TELEPORT_STEP: float = 0.05  ## metres between the free-space checks of one teleport
const FLOOR_LIFT: float = 0.06  ## checks float this high, so the floor never counts as a wall
const FLAT_THICKNESS: float = 0.08  ## how thick she looks in 2D (1 = normal)

@export var camera_rig: CameraRig  ## gives "forward" for movement; empty in tests (= looking along -Z)
@export var speed: float = 5.0
@export var acceleration: float = 30.0
@export var jump_velocity: float = 8.0
@export var gravity: float = 20.0
@export var teleport_distance: float = 3.0
@export var teleport_cooldown: float = 1.0
@export var fall_limit_y: float = -15.0
## Tez-Keeda is Chhotu's gift. Off in her room until he joins; on everywhere after.
@export var teleport_unlocked: bool = true

## True during story scenes: she stands still (gravity still works) and ignores the keys.
var controls_locked: bool = false

## The way she looks and teleports: the last direction she moved in (always horizontal).
var facing: Vector3 = Vector3.FORWARD
var teleport_cooldown_left: float = 0.0
var spawn_point: Vector3 = Vector3.ZERO
# 2D: the locked depth axis (world X or Z) and her position along it. Zero axis = 3D.
var _depth_axis: Vector3 = Vector3.ZERO
var _depth_value: float = 0.0
var _flatten_tween: Tween

@onready var _shape: CollisionShape3D = $Shape
@onready var _flattener: Node3D = $Flattener
@onready var _visual: Node3D = $Flattener/Visual


func _ready() -> void:
	spawn_point = global_position
	DimensionManager.dimension_changed.connect(_on_dimension_changed)


func _physics_process(delta: float) -> void:
	tick_timers(delta)
	if controls_locked:
		move_with_input(Vector2.ZERO, false, delta)
	else:
		var input: Vector2 = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
		move_with_input(input, Input.is_action_just_pressed("jump"), delta)
		if Input.is_action_just_pressed("teleport"):
			try_teleport()
	if global_position.y < fall_limit_y:
		respawn()
	_turn_visual(delta)


func tick_timers(delta: float) -> void:
	teleport_cooldown_left = maxf(teleport_cooldown_left - delta, 0.0)


# ---- movement ---------------------------------------------------------------------------------

## The camera's yaw in 3D, or the side view's yaw in 2D.
func view_yaw() -> float:
	if camera_rig == null:
		return 0.0
	return camera_rig.move_yaw()


## Input (x = right, y = forward) as a world direction. In 2D only left/right counts.
func wish_direction(input: Vector2) -> Vector3:
	var yaw: float = view_yaw()
	var right: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	if DimensionManager.is_flat():
		return right * clampf(input.x, -1.0, 1.0)
	var forward: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	return (right * input.x + forward * input.y).limit_length(1.0)


func move_with_input(input: Vector2, jump: bool, delta: float) -> void:
	var wish: Vector3 = wish_direction(input)
	var target: Vector3 = wish * speed
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)
	if is_on_floor():
		if jump:
			velocity.y = jump_velocity
	else:
		velocity.y -= gravity * delta
	if wish.length_squared() > 0.01:
		facing = Vector3(wish.x, 0.0, wish.z).normalized()
	if _depth_axis != Vector3.ZERO:
		velocity -= _depth_axis * velocity.dot(_depth_axis)  # no speed along the locked axis
	move_and_slide()
	_hold_depth()


func respawn() -> void:
	global_position = spawn_point
	velocity = Vector3.ZERO


# ---- Tez-Keeda (teleport) ---------------------------------------------------------------------

func is_teleport_ready() -> bool:
	return teleport_unlocked and teleport_cooldown_left <= 0.0


## Chhotu gives her the Tez-Keeda power: a purple puff, and teleport works from now on.
func unlock_teleport() -> void:
	if teleport_unlocked:
		return
	teleport_unlocked = true
	teleport_cooldown_left = 0.0
	if is_inside_tree():
		_burst(global_position)


## 0 just after a teleport, 1 when ready again. Chhotu's glow and the HUD read it.
func teleport_ready_ratio() -> float:
	return 1.0 - clampf(teleport_cooldown_left / teleport_cooldown, 0.0, 1.0)


## Teleports up to teleport_distance along `facing`. Returns false (and spends no cooldown) when
## teleport is still locked, the cooldown is running or a wall is right in front of her.
func try_teleport() -> bool:
	if not is_teleport_ready():
		return false
	var from: Vector3 = global_position
	var to: Vector3 = teleport_target(from, facing, teleport_distance)
	if Vector2(to.x - from.x, to.z - from.z).length() < TELEPORT_STEP * 1.5:
		return false
	global_position = to
	teleport_cooldown_left = teleport_cooldown
	_burst(from)
	_burst(to)
	teleported.emit(from, to)
	return true


## Walks a copy of her collision shape forward in small steps and returns the last spot where it
## touches nothing, so she can never end inside (or pass through) a wall.
func teleport_target(from: Vector3, direction: Vector3, distance: float) -> Vector3:
	var flat_direction: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat_direction.length_squared() < 0.0001:
		return from
	flat_direction = flat_direction.normalized()
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _shape.shape
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var last_free: Vector3 = from
	var steps: int = ceili(distance / TELEPORT_STEP)
	for i: int in range(1, steps + 1):
		var feet: Vector3 = from + flat_direction * minf(i * TELEPORT_STEP, distance) + Vector3.UP * FLOOR_LIFT
		query.transform = Transform3D(_shape.basis, feet + _shape.position)  # Ira never rotates
		if not space.intersect_shape(query, 1).is_empty():
			break  # a wall: stop at the last free spot
		last_free = feet
	return last_free


func _burst(at: Vector3) -> void:
	var burst: Node3D = BURST.instantiate() as Node3D
	get_parent().add_child(burst)
	burst.global_position = at + Vector3.UP * 0.7


# ---- Aayam Chakra (2D) --------------------------------------------------------------------------

func _on_dimension_changed(_old_dim: DimensionSystem.Dim, new_dim: DimensionSystem.Dim) -> void:
	if new_dim == DimensionSystem.Dim.D2:
		# The side view looks along the world axis nearest to the camera's view; that axis is locked.
		var yaw_3d: float = camera_rig.yaw if camera_rig != null else 0.0
		var side_yaw: float = snappedf(yaw_3d, PI / 2.0)
		var right: Vector3 = Vector3(cos(side_yaw), 0.0, -sin(side_yaw)).round()
		_depth_axis = Vector3(-sin(side_yaw), 0.0, -cos(side_yaw)).round()
		_depth_value = global_position.dot(_depth_axis)
		velocity -= _depth_axis * velocity.dot(_depth_axis)
		facing = right if facing.dot(right) >= 0.0 else -right  # in 2D she faces left or right
		_set_flat_look(true)
	else:
		_depth_axis = Vector3.ZERO
		_set_flat_look(false)


func _hold_depth() -> void:
	if _depth_axis == Vector3.ZERO:
		return
	global_position += _depth_axis * (_depth_value - global_position.dot(_depth_axis))


## Squash (or unsquash) her along the depth axis: a paper doll folding flat, then springing back.
func _set_flat_look(flat: bool) -> void:
	var target: Vector3 = Vector3.ONE
	if flat:
		target = Vector3.ONE - _depth_axis.abs() * (1.0 - FLAT_THICKNESS)
	if _flatten_tween != null:
		_flatten_tween.kill()
	_flatten_tween = create_tween()
	var step: PropertyTweener = _flatten_tween.tween_property(_flattener, "scale", target, 0.35)
	if flat:
		step.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		step.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)  # pops up with a little overshoot


func _turn_visual(delta: float) -> void:
	var goal: float = atan2(facing.x, facing.z)  # her face is on the doll's +Z side
	_visual.rotation.y = lerp_angle(_visual.rotation.y, goal, 1.0 - pow(2.0, -delta / 0.05))
