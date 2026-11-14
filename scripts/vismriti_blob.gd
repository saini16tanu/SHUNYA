class_name VismritiBlob
extends Area3D
## A Vismriti blob: a drifting lump of grey, faded paper with a hollow face. It floats back and
## forth along its patrol, makes nearby posters fade, and if it touches Ira (not while she is
## inside a poster: it cannot follow her there) it emits `touched_ira` - the level knocks her
## back (in Chamak Nagar she also drops a Yaad).
##
## Patang Nagar tricks:
##   squash()  - F: flattened into ONE dimension, a long thin ink-thread plank that Ira can walk on
##               for SQUASH_SECONDS (it blinks in the last second), then it pops back.
##   portal_to - Surang-Keeda portals carry it: out of the far portal it FALLS. Into a water tank
##               (group "water_tanks") it dissolves for good (`dissolved`); on a roof it patrols on.
##   carries   - a tangled kite can hang from it (`carried_kite`); it drops when the blob dissolves.

signal touched_ira(blob: VismritiBlob)
signal dissolved(blob: VismritiBlob)

const SQUASH_SECONDS: float = 5.0
const PLANK_LENGTH: float = 9.0
const PLANK_WIDTH: float = 1.3
const FALL_GRAVITY: float = 18.0

@export var patrol: PackedVector3Array = PackedVector3Array()  ## points relative to the start
@export var speed: float = 1.3
@export var carried_kite: NodePath

var _start: Vector3 = Vector3.ZERO
var _target: int = 0
var _time: float = 0.0
var _body: Node3D
var _kit: PaperProps = PaperProps.new()
var _squash_left: float = 0.0
var _plank: StaticBody3D
var _plank_look: Node3D
var _ring: MeshInstance3D
var _falling: bool = false
var _fall_speed: float = 0.0
var _gone: bool = false
var _heading: Vector3 = Vector3.RIGHT


func _ready() -> void:
	add_to_group("vismriti_blobs")
	_start = position
	collision_mask = 1
	monitorable = true  # portals notice it
	var shape: CollisionShape3D = CollisionShape3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.6
	shape.shape = ball
	shape.position = Vector3(0, 0.75, 0)
	add_child(shape)
	_body = _kit.node(self, Vector3(0, 0.75, 0))
	var grey: Color = Color(0.66, 0.64, 0.68)
	var lump: MeshInstance3D = _kit.sphere(_body, 0.6, Vector3.ZERO, grey)
	lump.scale = Vector3(1.0, 1.15, 0.75)
	(lump.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	(lump.material_override as StandardMaterial3D).albedo_color.a = 0.85
	for k: int in 5:  # torn, ragged bottom edge
		var a: float = k * TAU / 5.0
		var shred: MeshInstance3D = _kit.prism(_body, Vector3(0.25, 0.35, 0.08), Vector3(cos(a) * 0.38, -0.72, sin(a) * 0.28), grey.darkened(0.1))
		shred.rotation = Vector3(0, -a, PI)
	var hollow: Color = Color(0.12, 0.1, 0.14)
	for side: float in [-1.0, 1.0]:  # hollow face: empty eyes and an open mouth
		var eye: MeshInstance3D = _kit.sphere(_body, 0.11, Vector3(0.18 * side, 0.18, 0.4), hollow, 0.0, false)
		eye.scale = Vector3(0.8, 1.3, 0.4)
	var mouth: MeshInstance3D = _kit.sphere(_body, 0.1, Vector3(0, -0.12, 0.42), hollow, 0.0, false)
	mouth.scale = Vector3(1.3, 0.7, 0.4)
	_ring = _kit.cylinder(self, 0.85, 0.85, 0.03, Vector3(0, 0.05, 0), Color(0.66, 0.4, 1.0), 2.0, false, 24)  # "aimed at" ring
	_ring.visible = false
	_build_plank()
	body_entered.connect(_on_body_entered)


## The flat 1D form: a thin ink-thread plank, solid only while squashed.
func _build_plank() -> void:
	_plank = StaticBody3D.new()
	_plank.collision_layer = 0
	_plank.collision_mask = 0
	var holder: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(PLANK_LENGTH, 0.2, PLANK_WIDTH)
	holder.shape = box
	holder.position = Vector3(0, -0.1, 0)
	_plank.add_child(holder)
	add_child(_plank)
	_plank_look = _kit.node(_plank, Vector3(0, -0.1, 0))
	_kit.box(_plank_look, Vector3(PLANK_LENGTH, 0.18, PLANK_WIDTH), Vector3.ZERO, Color(0.62, 0.6, 0.66))
	for side: float in [-1.0, 1.0]:  # glowing ink-thread edges: it is a 1D thread now
		_kit.box(_plank_look, Vector3(PLANK_LENGTH, 0.06, 0.06), Vector3(0, 0.1, side * PLANK_WIDTH * 0.5), Color(0.66, 0.4, 1.0), 2.0, false)
	_plank_look.visible = false


func _process(delta: float) -> void:
	if _gone:
		return
	_time += delta
	if _squash_left > 0.0:
		_squash_left = maxf(_squash_left - delta, 0.0)
		_plank_look.visible = _squash_left > 1.0 or fmod(_squash_left, 0.25) > 0.1  # blinks before popping back
		if _squash_left <= 0.0:
			_unsquash()
		return
	if _falling:
		_fall(delta)
		return
	_body.position.y = 0.75 + 0.12 * sin(_time * 2.2)
	_body.rotation.z = 0.12 * sin(_time * 1.7)
	if patrol.size() > 0:
		var goal: Vector3 = _start + patrol[_target]
		var to_goal: Vector3 = goal - position
		if to_goal.length() < 0.1:
			_target = (_target + 1) % patrol.size()
		else:
			_heading = Vector3(to_goal.x, 0.0, to_goal.z).normalized() if Vector2(to_goal.x, to_goal.z).length() > 0.01 else _heading
			position += to_goal.normalized() * minf(speed * delta, to_goal.length())
			_body.rotation.y = atan2(to_goal.x, to_goal.z)
	for poster: Node in get_tree().get_nodes_in_group("posters"):
		var p: Poster = poster as Poster
		if p != null and absf(p.global_position.x - global_position.x) < p.size.x * 0.5 + 3.0 and absf(p.global_position.z - global_position.z) < 6.0:
			p.stain(delta * 0.5)


func _on_body_entered(body: Node3D) -> void:
	if _squash_left > 0.0 or _gone:
		return
	var ira: Ira = body as Ira
	if ira != null and not ira.in_poster() and not ira.is_invulnerable():
		touched_ira.emit(self)


# ---- squash to 1D ---------------------------------------------------------------------------

## The purple ring under it: "F will squash this one".
func set_targeted(on: bool) -> void:
	_ring.visible = on and not is_squashed() and not _gone


func is_squashed() -> bool:
	return _squash_left > 0.0


func is_dangerous() -> bool:
	return not is_squashed() and not _gone


## F: flatten into a walkable plank along its patrol direction (or `along`) for SQUASH_SECONDS.
func squash(along: Vector3 = Vector3.ZERO) -> bool:
	if _gone or _falling or is_squashed():
		return false
	var dir: Vector3 = _heading if patrol.size() > 1 or along == Vector3.ZERO else Vector3(along.x, 0.0, along.z).normalized()
	_squash_left = SQUASH_SECONDS
	_body.visible = false
	_ring.visible = false
	_plank.rotation = Vector3(0, atan2(-dir.z, dir.x), 0)
	_plank.collision_layer = 1
	_plank_look.visible = true
	Sound.play("squash")
	return true


func plank() -> StaticBody3D:
	return _plank


func _unsquash() -> void:
	_plank.collision_layer = 0
	_plank_look.visible = false
	_body.visible = true
	Sound.play("fold", 0.8, -6.0)


# ---- portals, falling, dissolving -----------------------------------------------------------------

## A Surang-Keeda portal carries it to `to` (world): from there it falls.
func portal_to(to: Vector3) -> void:
	if _gone or is_squashed():
		return
	global_position = to
	_falling = true
	_fall_speed = 0.0


func is_falling() -> bool:
	return _falling


func is_gone() -> bool:
	return _gone


func _fall(delta: float) -> void:
	_fall_speed += FALL_GRAVITY * delta
	var step: float = _fall_speed * delta
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * (step + 0.05), 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		global_position += Vector3.DOWN * step
		if global_position.y < -30.0:
			dissolve()
		return
	global_position = hit["position"] as Vector3
	_falling = false
	var collider: Node = hit["collider"] as Node
	if collider != null and collider.is_in_group("water_tanks"):
		Sound.play("splash")
		dissolve()
	else:
		_start = position  # landed on a roof: patrols on from here
		patrol = PackedVector3Array()


## Melts away for good (into a water tank); a kite it was holding drops free.
func dissolve() -> void:
	if _gone:
		return
	_gone = true
	_body.visible = false
	_ring.visible = false
	set_deferred("monitoring", false)
	if is_inside_tree():
		DustPuff.spawn(get_parent(), global_position, 0.8)
	dissolved.emit(self)
