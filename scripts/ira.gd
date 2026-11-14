class_name Ira
extends CharacterBody3D
## Ira, the hero. Moves relative to the camera, jumps, long-jumps, teleports (Tez-Keeda) and
## becomes a flat paper cutout in 2D (Aayam Chakra). Movement and teleport are plain functions that
## take their input as arguments, so the tests can call them without a keyboard.
##
## Keys: X (or right mouse) = Tez-Keeda; hold SHIFT while running + SPACE = long jump.
## Ledge grab: jumping up against a block whose top edge is within reach of her hands, she grabs
## the edge and hangs; SPACE or W (or pushing on toward it) climbs up, S lets go. Works in 2D too.
## Jumps are forgiving: coyote time (a jump still works just after running off an edge) and a jump
## buffer (SPACE pressed just before landing jumps on landing). A landing shadow (dark disc with a
## purple ring) shows where she will come down. Falling off the world puts her back on the last
## safe spot behind a quick paper-fade. Her look and little animations are in IraLook.
##
## 2D is "flat paper": while flat, her collider is stretched along the depth axis (from
## FLAT_FRONT in front of her plane to FLAT_BEHIND behind it - exactly what the 2D camera shows),
## so every block she can see in line counts as solid, even if it is far behind her. Back in 3D she
## lands on the block she was standing on.

signal teleported(from: Vector3, to: Vector3)
signal respawned
signal poster_changed(inside: bool)

const BURST: PackedScene = preload("res://scenes/teleport_burst.tscn")
const TELEPORT_STEP: float = 0.05  ## metres between the free-space checks of one teleport
const FLOOR_LIFT: float = 0.06  ## checks float this high, so the floor never counts as a wall
const FLAT_THICKNESS: float = 0.08  ## how thick she looks in 2D (1 = normal)
const COYOTE_SECONDS: float = 0.12  ## a jump still works this long after leaving an edge
const JUMP_BUFFER_SECONDS: float = 0.12  ## SPACE this long before landing still jumps
const SAFE_EVERY: float = 0.25  ## seconds between "last safe spot" checks
const SAFE_MARGIN: float = 0.45  ## a safe spot has ground this far round it on every side
const FALL_BELOW_SAFE: float = 6.0  ## this far under the last safe spot = fell off the world
const SHADOW_MATERIAL: Material = preload("res://art/landing_shadow.tres")
const POSTER_EXIT_OUT: float = 1.6  ## popping out of a poster puts her this far in front of it
const SAFE_SECONDS_AFTER_HIT: float = 1.4
const STEP_EVERY: float = 0.6  ## metres between footsteps
## Physics layer 5 (value 16): thin PAPER walls. They block walking, but Tez-Keeda zips through
## them (stone walls on layer 1 stop it). Ira's mask always includes it.
const PAPER_LAYER: int = 16
const LADDER_SPEED: float = 3.0  ## climbing an ink ladder in 2D (W up, S down)
const LEDGE_MIN: float = 0.45  ## a ledge top at least this far above her feet can be grabbed...
const LEDGE_REACH: float = 1.35  ## ...and at most this far (her hands, just above her head)
const LEDGE_PROBE: float = 0.45  ## how far ahead she feels for the ledge
const LEDGE_CLIMB_SECONDS: float = 0.28
const LEDGE_AUTO_CLIMB: float = 0.15  ## pushing on toward the wall this long climbs too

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
@export var long_jump_speed: float = 11.0  ## forward speed of a long jump (normal running is 5)
@export var long_jump_velocity: float = 6.6  ## up speed of a long jump (normal jump is 8): flatter
@export var long_jump_min_speed: float = 3.0  ## she must already be running
@export var long_jump_steer: float = 8.0  ## how much she can steer a long jump in the air

## True during story scenes: she stands still (gravity still works) and ignores the keys.
var controls_locked: bool = false
## Carrying something over her head (a kettle, a crate): no ledge grab with full hands.
var hands_full: bool = false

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
var _step_distance: float = 0.0
var _was_on_floor: bool = true
var _coyote_left: float = 0.0
var _jump_buffer_left: float = 0.0
var _buffered_long: bool = false
var _safe_position: Vector3 = Vector3.ZERO
var _safe_timer: float = 0.0
var _shadow: MeshInstance3D
var _poster: Poster
var _mask_outside_poster: int = 1
var _invulnerable_left: float = 0.0
var _hanging: bool = false
var _climbing: bool = false
var _climb_from: Vector3 = Vector3.ZERO
var _climb_to: Vector3 = Vector3.ZERO
var _climb_t: float = 0.0
var _hang_push: float = 0.0
var _ledge_cooldown: float = 0.0
var _on_ladder: bool = false

@onready var _shape: CollisionShape3D = $Shape
@onready var _flattener: Node3D = $Flattener
@onready var _visual: Node3D = $Flattener/Visual
@onready var _look: IraLook = $Flattener/Visual as IraLook


func _ready() -> void:
	collision_mask |= PAPER_LAYER
	spawn_point = global_position
	_safe_position = global_position
	_shape_3d = _shape.shape
	_shape_3d_position = _shape.position
	DimensionManager.dimension_changed.connect(_on_dimension_changed)
	_shadow = MeshInstance3D.new()
	var disc: PlaneMesh = PlaneMesh.new()
	disc.size = Vector2(0.75, 0.75)
	_shadow.mesh = disc
	_shadow.material_override = SHADOW_MATERIAL
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	_shadow.visible = false
	add_child(_shadow)


func _physics_process(delta: float) -> void:
	tick_timers(delta)
	if controls_locked:
		move_with_input(Vector2.ZERO, false, delta)
	else:
		var input: Vector2 = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
		move_with_input(input, Input.is_action_just_pressed("jump"), delta, Input.is_action_pressed("long_jump"))
		if Input.is_action_just_pressed("teleport"):
			try_teleport()
	update_safe_spot(delta)
	if has_fallen():
		respawn()
	_footsteps(delta)
	_update_shadow()
	_turn_visual(delta)


func tick_timers(delta: float) -> void:
	teleport_cooldown_left = maxf(teleport_cooldown_left - delta, 0.0)
	if _invulnerable_left > 0.0:
		_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
		_visual.visible = _invulnerable_left <= 0.0 or fmod(_invulnerable_left, 0.2) > 0.08  # blink


# ---- Poster Walk (Chamak Nagar) ------------------------------------------------------------------

func in_poster() -> bool:
	return _poster != null


func current_poster() -> Poster:
	return _poster


## In 2D, facing the poster: step INTO it. She becomes part of the poster's surface and only its
## painted ledges are solid for her (Poster.POSTER_LAYER). False when that is not possible.
func enter_poster(poster: Poster) -> bool:
	if _poster != null or poster == null or not DimensionManager.is_flat():
		return false
	if absf(_depth_axis.dot(poster.normal())) < 0.9:
		return false  # the side view must look straight at the poster
	_poster = poster
	_mask_outside_poster = collision_mask
	collision_mask = Poster.POSTER_LAYER
	var here: Vector3 = global_position
	here.z = poster.surface_z()
	global_position = here
	_depth_value = global_position.dot(_depth_axis)
	velocity = Vector3.ZERO
	Sound.play("fold", 1.4)
	if camera_rig != null:
		camera_rig.poster_mode = true
	poster_changed.emit(true)
	return true


## Pop OUT of the poster, back in front of it (the level then unfolds the world to 3D).
func exit_poster() -> void:
	if _poster == null:
		return
	var out: Vector3 = _poster.normal() * POSTER_EXIT_OUT
	_poster = null
	collision_mask = _mask_outside_poster
	global_position += out
	if _depth_axis != Vector3.ZERO:
		_depth_value = global_position.dot(_depth_axis)
	Sound.play("fold", 1.1)
	if camera_rig != null:
		camera_rig.poster_mode = false
	poster_changed.emit(false)


## A Vismriti blob hit her: thrown back and up, then safe from hits for a moment (she blinks).
func knockback(from: Vector3) -> void:
	var away: Vector3 = global_position - from
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else -facing
	velocity = away * 7.0 + Vector3.UP * 5.5
	_long_jumping = false
	_invulnerable_left = SAFE_SECONDS_AFTER_HIT
	Sound.play("nope", 0.8)
	if camera_rig != null:
		camera_rig.shake(0.15, 0.3)


func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0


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


## One movement step. `jump` = SPACE was just pressed (it is remembered for JUMP_BUFFER_SECONDS);
## `long_jump` = SHIFT is held: a jump while running becomes a long jump.
## Returns "jump", "long" or "" (what kind of jump started this step).
func move_with_input(input: Vector2, jump: bool, delta: float, long_jump: bool = false) -> String:
	_ledge_cooldown = maxf(_ledge_cooldown - delta, 0.0)
	if _hanging or _climbing:
		_hang_step(input, jump, delta)
		return ""
	var wish: Vector3 = wish_direction(input)
	var target: Vector3 = wish * speed
	var started: String = ""
	if not _long_jumping:
		velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
		velocity.z = move_toward(velocity.z, target.z, acceleration * delta)
	elif wish.length_squared() > 0.01:  # a long jump keeps its speed, but can be steered a little
		var steer: Vector3 = wish * long_jump_speed
		velocity.x = move_toward(velocity.x, steer.x, long_jump_steer * delta)
		velocity.z = move_toward(velocity.z, steer.z, long_jump_steer * delta)
	var falling_speed: float = -velocity.y
	var on_floor_now: bool = is_on_floor()
	_coyote_left = COYOTE_SECONDS if on_floor_now else maxf(_coyote_left - delta, 0.0)
	if jump:
		_jump_buffer_left = JUMP_BUFFER_SECONDS
		_buffered_long = long_jump
	if _jump_buffer_left > 0.0 and (on_floor_now or _coyote_left > 0.0) and velocity.y <= 0.1:
		started = _start_jump(long_jump or _buffered_long)
	_jump_buffer_left = maxf(_jump_buffer_left - delta, 0.0)
	var ladder: InkLadder = ladder_here() if started.is_empty() else null
	if ladder != null and (_on_ladder or absf(input.y) > 0.3):
		_on_ladder = true
		velocity.y = clampf(input.y, -1.0, 1.0) * LADDER_SPEED
		if global_position.y >= ladder.top_y() and velocity.y > 0.0:
			velocity.y = 0.0
	else:
		_on_ladder = false
		if not on_floor_now:
			velocity.y -= gravity * delta
	if wish.length_squared() > 0.01:
		facing = Vector3(wish.x, 0.0, wish.z).normalized()
	if _depth_axis != Vector3.ZERO:
		velocity -= _depth_axis * velocity.dot(_depth_axis)  # no speed along the locked axis
	move_and_slide()
	_hold_depth()
	if not is_on_floor() and velocity.y < 2.5 and _ledge_cooldown <= 0.0:
		try_ledge_grab()
	var on_floor: bool = is_on_floor()
	if on_floor and not _was_on_floor and started.is_empty():
		var landed_from_long: bool = _long_jumping
		_long_jumping = false
		if falling_speed > 4.0:
			Sound.play("land", randf_range(0.9, 1.1), linear_to_db(clampf(falling_speed / 12.0, 0.3, 1.0)))
		if _look != null:
			_look.on_land(clampf(falling_speed / 12.0, 0.2, 1.0))
		if falling_speed > 3.0 and is_inside_tree():
			DustPuff.spawn(get_parent(), global_position, clampf(falling_speed / 12.0, 0.2, 1.0))
		if landed_from_long and camera_rig != null:
			camera_rig.shake(0.12, 0.25)  # a long jump lands with a little thump
	_was_on_floor = on_floor
	if _look != null:
		_look.set_motion(Vector2(velocity.x, velocity.z).length(), on_floor, velocity.y)
	return started


func _start_jump(long: bool) -> String:
	_jump_buffer_left = 0.0
	_coyote_left = 0.0
	var ground_speed: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var kind: String = "jump"
	if long and ground_speed.length() >= long_jump_min_speed:
		velocity = ground_speed.normalized() * long_jump_speed + Vector3.UP * long_jump_velocity
		_long_jumping = true
		kind = "long"
		Sound.play("long_jump", randf_range(0.95, 1.05))
	else:
		velocity.y = jump_velocity
		Sound.play("jump", randf_range(0.95, 1.08), -3.0)
	if _look != null:
		_look.on_jump(kind == "long")
	return kind


## A happy little pose (picking up a Yaad).
func celebrate() -> void:
	if _look != null:
		_look.happy()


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


## Remembers where she stands every SAFE_EVERY seconds, if there is ground all round her (not on
## an edge) - that is where a fall puts her back.
func update_safe_spot(delta: float) -> void:
	_safe_timer += delta
	if _safe_timer < SAFE_EVERY or not is_on_floor() or _long_jumping or not is_inside_tree():
		return
	_safe_timer = 0.0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var start: Vector3 = global_position + offset * SAFE_MARGIN + Vector3.UP * 0.3
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start, start + Vector3.DOWN * 0.7, collision_mask, [get_rid()])
		if space.intersect_ray(ray).is_empty():
			return
	_safe_position = global_position


## Is there ground right under `feet`? (A safe spot can vanish: the parallel roof shifted.)
func _has_ground(feet: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.3, feet + Vector3.DOWN * 1.0, collision_mask, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Where she comes back after a fall when the last safe spot is gone (a checkpoint).
func set_checkpoint(at: Vector3) -> void:
	spawn_point = at


func safe_spot() -> Vector3:
	return _safe_position


func has_fallen() -> bool:
	return global_position.y < fall_limit_y or global_position.y < _safe_position.y - FALL_BELOW_SAFE


## Back on the last safe spot, still, behind a quick paper-fade. No other penalty.
func respawn() -> void:
	if _poster != null:  # fell off a poster: out of it first
		_poster = null
		collision_mask = _mask_outside_poster
		if camera_rig != null:
			camera_rig.poster_mode = false
		poster_changed.emit(false)
	global_position = _safe_position if _has_ground(_safe_position) else spawn_point
	velocity = Vector3.ZERO
	_long_jumping = false
	if _depth_axis != Vector3.ZERO:
		_depth_value = global_position.dot(_depth_axis)
	ScreenFX.paper_fade()
	Sound.play("fold", 1.3, -4.0)
	respawned.emit()


## A dark disc with a purple ring on the ground right under her while she is in the air.
func _update_shadow() -> void:
	if is_on_floor() or not is_inside_tree():
		_shadow.visible = false
		return
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * 30.0, collision_mask, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		_shadow.visible = false
		return
	var ground: Vector3 = hit["position"]
	var height: float = global_position.y - ground.y
	_shadow.visible = true
	_shadow.global_position = ground + Vector3.UP * 0.02
	_shadow.scale = Vector3.ONE * clampf(1.0 - height * 0.08, 0.55, 1.0)


func landing_shadow() -> MeshInstance3D:
	return _shadow


# ---- ink ladders (2D only) ------------------------------------------------------------------------

## The ink ladder she is in front of (only in 2D, where ink drawings are real), or null.
func ladder_here() -> InkLadder:
	if _depth_axis == Vector3.ZERO or not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group("ink_ladders"):
		var ladder: InkLadder = node as InkLadder
		if ladder != null and ladder.holds(global_position, _depth_axis):
			return ladder
	return null


func is_on_ladder() -> bool:
	return _on_ladder


# ---- ledge grab -----------------------------------------------------------------------------

func is_hanging() -> bool:
	return _hanging


func is_climbing() -> bool:
	return _climbing


## In the air against a block: if its top edge is within reach (LEDGE_MIN..LEDGE_REACH above her
## feet) and there is room to stand on it, she grabs the edge and hangs. True when she grabbed.
func try_ledge_grab() -> bool:
	if _hanging or _climbing or hands_full or not is_inside_tree():
		return false
	var ahead: Vector3 = Vector3(facing.x, 0.0, facing.z).normalized()
	if ahead.length_squared() < 0.5:
		return false
	var here: Vector3 = global_position
	if _free_at(here + ahead * 0.15):
		return false  # nothing in front of her
	var top: Vector3 = ledge_top(here, ahead)
	if top == Vector3.INF:
		return false
	_hanging = true
	_hang_push = 0.0
	_climb_to = top
	velocity = Vector3.ZERO
	_long_jumping = false
	Sound.play("land", 1.4, -8.0)
	if _look != null:
		_look.set_hanging(true)
	return true


## Where she would stand after climbing the ledge in front of `from` (looking along `ahead`), or
## Vector3.INF when there is no ledge in reach or no room up there.
func ledge_top(from: Vector3, ahead: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _shape.shape
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	var high: Vector3 = from + ahead * LEDGE_PROBE + Vector3.UP * (LEDGE_REACH + 0.05)
	query.transform = Transform3D(_shape.basis, high + _shape.position)
	if not space.intersect_shape(query, 1).is_empty():
		return Vector3.INF  # no room on top (a wall too tall, or a ceiling)
	query.motion = Vector3.DOWN * (LEDGE_REACH + 0.05 - LEDGE_MIN)
	var fractions: PackedFloat32Array = space.cast_motion(query)
	if fractions.is_empty() or fractions[0] >= 1.0:
		return Vector3.INF  # nothing to stand on up there: too high a wall, or no wall
	var stand: Vector3 = high + query.motion * fractions[0] + Vector3.UP * 0.02
	query.motion = Vector3.ZERO
	query.transform = Transform3D(_shape.basis, from + Vector3.UP * (stand.y - from.y + 0.02) + _shape.position)
	if not space.intersect_shape(query, 1).is_empty():
		return Vector3.INF  # no room to pull herself straight up
	return stand


func _free_at(feet: Vector3) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _shape.shape
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	query.transform = Transform3D(_shape.basis, feet + Vector3.UP * FLOOR_LIFT + _shape.position)
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Hanging: SPACE or W climbs (or pushing toward the wall a moment), S lets go. Climbing: up, then over.
func _hang_step(input: Vector2, jump: bool, delta: float) -> void:
	velocity = Vector3.ZERO
	if _climbing:
		_climb_t = minf(_climb_t + delta / LEDGE_CLIMB_SECONDS, 1.0)
		var up: float = smoothstep(0.0, 0.6, _climb_t)
		var over: float = smoothstep(0.4, 1.0, _climb_t)
		var at: Vector3 = _climb_from.lerp(_climb_to, over)
		at.y = lerpf(_climb_from.y, _climb_to.y, up)
		global_position = at
		_hold_depth()
		if _climb_t >= 1.0:
			_climbing = false
			_was_on_floor = true
			_safe_timer = SAFE_EVERY
			if _look != null:
				_look.set_hanging(false)
				_look.on_land(0.4)
		return
	var toward: float = wish_direction(input).dot(Vector3(facing.x, 0.0, facing.z).normalized())
	_hang_push = _hang_push + delta if toward > 0.5 else 0.0
	if jump or input.y > 0.5 or _hang_push >= LEDGE_AUTO_CLIMB:
		_hanging = false
		_climbing = true
		_climb_t = 0.0
		_climb_from = global_position
		_hold_depth()
		Sound.play("jump", 1.2, -6.0)
	elif input.y < -0.5:
		_hanging = false
		_ledge_cooldown = 0.4
		if _look != null:
			_look.set_hanging(false)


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
	if not is_teleport_ready() or _hanging or _climbing:
		return false
	var from: Vector3 = global_position
	var to: Vector3 = teleport_target(from, facing, teleport_distance)
	if Vector2(to.x - from.x, to.z - from.z).length() < TELEPORT_STEP * 1.5:
		return false
	global_position = to
	teleport_cooldown_left = teleport_cooldown
	Sound.play("teleport", randf_range(0.95, 1.05))
	InkThread.spawn(get_parent(), from, to)
	teleported.emit(from, to)
	return true


## Walks a copy of her collision shape forward in small steps and returns the last spot where it
## touches nothing, so she can never end inside (or pass through) a wall.
## Thin PAPER walls (PAPER_LAYER) do not stop it: she zips through and lands on the far side, on a
## spot that touches nothing at all. Stone (everything else) stops it.
func teleport_target(from: Vector3, direction: Vector3, distance: float) -> Vector3:
	var flat_direction: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat_direction.length_squared() < 0.0001:
		return from
	flat_direction = flat_direction.normalized()
	var stone: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	stone.shape = _shape.shape
	stone.collision_mask = collision_mask & ~PAPER_LAYER
	stone.exclude = [get_rid()]
	var anything: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	anything.shape = _shape.shape
	anything.collision_mask = collision_mask
	anything.exclude = [get_rid()]
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var last_free: Vector3 = from
	var steps: int = ceili(distance / TELEPORT_STEP)
	for i: int in range(1, steps + 1):
		var feet: Vector3 = from + flat_direction * minf(i * TELEPORT_STEP, distance) + Vector3.UP * FLOOR_LIFT
		stone.transform = Transform3D(_shape.basis, feet + _shape.position)  # Ira never rotates
		if not space.intersect_shape(stone, 1).is_empty():
			break  # stone: stop at the last free spot
		anything.transform = stone.transform
		if space.intersect_shape(anything, 1).is_empty():
			last_free = feet  # inside a paper wall is not a place to stop: keep going through it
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
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	var size: Vector3 = (query.shape as BoxShape3D).size
	var body: AABB = AABB(global_position + _flat_shape_position(depth) + Vector3.UP * FLOOR_LIFT - size * 0.5, size)
	for node: Node in get_tree().get_nodes_in_group("ink_objects"):
		var ink: InkCrate = node as InkCrate
		if ink != null and ink.box().intersects(body):
			return false  # an ink crate becomes solid in 2D: never fold into it
	return true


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
