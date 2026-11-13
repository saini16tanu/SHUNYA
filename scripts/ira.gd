class_name Ira
extends CharacterBody3D
## Ira, the hero. Moves relative to the camera, jumps, long-jumps, teleports (Tez-Keeda) and
## becomes a flat paper cutout in 2D (Aayam Chakra). Movement and teleport are plain functions that
## take their input as arguments, so the tests can call them without a keyboard.
##
## Keys: tap SHIFT (or X) = Tez-Keeda; hold SHIFT while running + SPACE = long jump.
##
## 2D is "flat paper": while flat, her collider is stretched along the depth axis (from
## FLAT_FRONT in front of her plane to FLAT_BEHIND behind it - exactly what the 2D camera shows),
## so every block she can see in line counts as solid, even if it is far behind her. Back in 3D she
## lands on the block she was standing on.

signal teleported(from: Vector3, to: Vector3)

const BURST: PackedScene = preload("res://scenes/teleport_burst.tscn")
const TELEPORT_STEP: float = 0.05  ## metres between the free-space checks of one teleport
const FLOOR_LIFT: float = 0.06  ## checks float this high, so the floor never counts as a wall
const FLAT_THICKNESS: float = 0.08  ## how thick she looks in 2D (1 = normal)
const DASH_TAP_SECONDS: float = 0.3  ## SHIFT let go faster than this (and no long jump) = teleport
const STEP_EVERY: float = 0.6  ## metres between footsteps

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
@export var long_jump_speed: float = 10.0  ## forward speed of a long jump (normal running is 5)
@export var long_jump_velocity: float = 6.5  ## up speed of a long jump (normal jump is 8): flatter
@export var long_jump_min_speed: float = 3.0  ## she must already be running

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
var _shape_3d: Shape3D
var _shape_3d_position: Vector3 = Vector3.ZERO
var _long_jumping: bool = false
var _dash_held: float = -1.0  ## seconds SHIFT has been held; -1 = not held
var _dash_used: bool = false  ## this SHIFT press already made a long jump
var _step_distance: float = 0.0
var _was_on_floor: bool = true

@onready var _shape: CollisionShape3D = $Shape
@onready var _flattener: Node3D = $Flattener
@onready var _visual: Node3D = $Flattener/Visual


func _ready() -> void:
	spawn_point = global_position
	_shape_3d = _shape.shape
	_shape_3d_position = _shape.position
	DimensionManager.dimension_changed.connect(_on_dimension_changed)


func _physics_process(delta: float) -> void:
	tick_timers(delta)
	if controls_locked:
		_dash_held = -1.0
		move_with_input(Vector2.ZERO, false, delta)
	else:
		var input: Vector2 = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
		if Input.is_action_just_pressed("dash"):
			_dash_held = 0.0
			_dash_used = false
		var dash_down: bool = Input.is_action_pressed("dash")
		if dash_down and _dash_held >= 0.0:
			_dash_held += delta
		var jump: bool = Input.is_action_just_pressed("jump")
		if move_with_input(input, jump, delta, dash_down) == "long":
			_dash_used = true
		if Input.is_action_just_released("dash"):
			if not _dash_used and _dash_held >= 0.0 and _dash_held < DASH_TAP_SECONDS:
				try_teleport()
			_dash_held = -1.0
		if Input.is_action_just_pressed("teleport"):
			try_teleport()
	if global_position.y < fall_limit_y:
		respawn()
	_footsteps(delta)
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


## One movement step. `long_jump` = SHIFT is held: a jump while running becomes a long jump.
## Returns "jump", "long" or "" (what kind of jump started this step).
func move_with_input(input: Vector2, jump: bool, delta: float, long_jump: bool = false) -> String:
	var wish: Vector3 = wish_direction(input)
	var target: Vector3 = wish * speed
	var started: String = ""
	if not _long_jumping:  # a long jump keeps its speed in the air
		velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
		velocity.z = move_toward(velocity.z, target.z, acceleration * delta)
	var falling_speed: float = -velocity.y
	if is_on_floor():
		if jump:
			var ground_speed: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
			if long_jump and ground_speed.length() >= long_jump_min_speed:
				var forward: Vector3 = ground_speed.normalized()
				velocity = forward * long_jump_speed + Vector3.UP * long_jump_velocity
				_long_jumping = true
				started = "long"
				Sound.play("long_jump", randf_range(0.95, 1.05))
			else:
				velocity.y = jump_velocity
				started = "jump"
				Sound.play("jump", randf_range(0.95, 1.08), -3.0)
	else:
		velocity.y -= gravity * delta
	if wish.length_squared() > 0.01:
		facing = Vector3(wish.x, 0.0, wish.z).normalized()
	if _depth_axis != Vector3.ZERO:
		velocity -= _depth_axis * velocity.dot(_depth_axis)  # no speed along the locked axis
	move_and_slide()
	_hold_depth()
	var on_floor: bool = is_on_floor()
	if on_floor and not _was_on_floor and started.is_empty():
		_long_jumping = false
		if falling_speed > 4.0:
			Sound.play("land", randf_range(0.9, 1.1), linear_to_db(clampf(falling_speed / 12.0, 0.3, 1.0)))
	_was_on_floor = on_floor
	return started


func is_long_jumping() -> bool:
	return _long_jumping


func _footsteps(delta: float) -> void:
	var ground_speed: float = Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or ground_speed < 0.8:
		_step_distance = STEP_EVERY * 0.6  # the first step comes soon after starting to walk
		return
	_step_distance += ground_speed * delta
	if _step_distance >= STEP_EVERY:
		_step_distance = 0.0
		Sound.play_step()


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
	Sound.play("teleport", randf_range(0.95, 1.05))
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
		_shape.shape = _flat_shape(_depth_axis)
		_shape.position = _flat_shape_position(_depth_axis)
		_set_flat_look(true)
	else:
		if _depth_axis != Vector3.ZERO:
			_step_onto_flat_floor()
		_depth_axis = Vector3.ZERO
		_shape.shape = _shape_3d
		_shape.position = _shape_3d_position
		_set_flat_look(false)


## Can she fold flat right here? False when the stretched 2D body would start inside a block
## (a wall in line with her), so the level can refuse the switch instead of trapping her.
func can_go_flat() -> bool:
	if not is_inside_tree():
		return true
	var depth: Vector3 = flat_depth_axis()
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _flat_shape(depth)
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	query.transform = Transform3D(Basis.IDENTITY, global_position + _flat_shape_position(depth) + Vector3.UP * FLOOR_LIFT)
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## The world axis the 2D camera would look along (away from the camera), from the 3D camera yaw.
func flat_depth_axis() -> Vector3:
	var yaw_3d: float = camera_rig.yaw if camera_rig != null else 0.0
	var side_yaw: float = snappedf(yaw_3d, PI / 2.0)
	return Vector3(-sin(side_yaw), 0.0, -cos(side_yaw)).round()


## Her 3D body as a box, stretched along `depth` over the whole 2D slice.
func _flat_shape(depth: Vector3) -> BoxShape3D:
	var radius: float = 0.25
	var height: float = 1.3
	var capsule: CapsuleShape3D = _shape_3d as CapsuleShape3D
	if capsule != null:
		radius = capsule.radius
		height = capsule.height
	var long: float = DimensionSystem.FLAT_FRONT + DimensionSystem.FLAT_BEHIND
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(radius * 2.0, height, radius * 2.0) + depth.abs() * (long - radius * 2.0)
	return box


func _flat_shape_position(depth: Vector3) -> Vector3:
	return _shape_3d_position + depth * (DimensionSystem.FLAT_BEHIND - DimensionSystem.FLAT_FRONT) * 0.5


## Leaving 2D: if she stands on a block that is not under her own depth, move her (along the depth
## axis only) onto that block, so she doesn't drop through the air the moment the world unfolds.
func _step_onto_flat_floor() -> void:
	if not is_on_floor() or not is_inside_tree():
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.3, collision_mask, [get_rid()])
	if not space.intersect_ray(ray).is_empty():
		return  # there is floor under her own depth: stay
	for i: int in get_slide_collision_count():
		var hit: KinematicCollision3D = get_slide_collision(i)
		var block: PaperBlock = hit.get_collider() as PaperBlock
		if block == null or hit.get_normal().y < 0.7:
			continue
		var center: float = block.global_position.dot(_depth_axis)
		var half: float = absf(block.size.dot(_depth_axis.abs())) * 0.5
		var margin: float = minf(0.3, half)
		var here: float = global_position.dot(_depth_axis)
		var wanted: float = clampf(here, center - half + margin, center + half - margin)
		global_position += _depth_axis * (wanted - here)
		return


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
