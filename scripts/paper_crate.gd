class_name PaperCrate
extends RigidBody3D
## A light paper crate (Quest 3): T picks it up (Ira carries it over her head), T again tosses it a
## little forward. It falls, slides, rests on pressure switches and goes through portals.

const SIZE: float = 0.7

var _kit: PaperProps = PaperProps.new()
var _pending: bool = false
var _pending_at: Vector3 = Vector3.ZERO
var _pending_velocity: Vector3 = Vector3.ZERO
var carried: bool = false
var interact: Interactable


func _ready() -> void:
	add_to_group("crates")
	mass = 1.0
	collision_layer = 1
	collision_mask = 1 | Ira.PAPER_LAYER
	continuous_cd = true
	var holder: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3.ONE * SIZE
	holder.shape = box
	add_child(holder)
	_kit.box(self, Vector3.ONE * SIZE, Vector3.ZERO, PaperProps.WOOD)
	for side: float in [-1.0, 1.0]:
		for k: int in 2:
			_kit.box(self, Vector3(SIZE, 0.04, 0.02), Vector3(0, -SIZE * 0.25 + k * SIZE * 0.5, (SIZE * 0.5 + 0.01) * side), PaperProps.DARK_BROWN, 0.0, false)
	interact = Interactable.new()
	interact.prompt = "Pick up the crate"
	interact.radius = 1.5
	add_child(interact)


## Carried over Ira's head: no physics until it is put down.
func pick_up() -> void:
	carried = true
	freeze = true
	collision_layer = 0
	interact.enabled = false


## Put down: a little toss forward from `from`.
func toss(from: Vector3, velocity: Vector3) -> void:
	carried = false
	global_position = from
	collision_layer = 1
	freeze = false
	linear_velocity = velocity
	angular_velocity = Vector3.ZERO
	interact.enabled = true


## A portal moves it (safely, inside the physics step).
func teleport_to(at: Vector3, velocity: Vector3) -> void:
	_pending = true
	_pending_at = at
	_pending_velocity = velocity


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not _pending:
		return
	_pending = false
	state.transform = Transform3D(state.transform.basis, _pending_at)
	state.linear_velocity = _pending_velocity
	state.angular_velocity = Vector3.ZERO
