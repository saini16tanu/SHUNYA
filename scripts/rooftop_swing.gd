class_name RooftopSwing
extends Node3D
## A wooden jhoola on a rooftop frame. T: Ira sits on it and swings a few times (just for fun).

const RIDE_SECONDS: float = 3.0

var interact: Interactable
var _kit: PaperProps = PaperProps.new()
var _seat: Node3D
var _ride_left: float = 0.0
var _rider: Ira


func _ready() -> void:
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.5, 0.5]:
			var leg: MeshInstance3D = _kit.cylinder(self, 0.05, 0.06, 2.6, Vector3(x, 1.3, z * 0.6), PaperProps.WOOD)
			leg.rotation.x = z * 0.4
	_kit.cylinder(self, 0.06, 0.06, 2.0, Vector3(0, 2.55, 0), PaperProps.DARK_BROWN).rotation.z = PI / 2.0
	_seat = _kit.node(self, Vector3(0, 2.55, 0))
	for x: float in [-0.4, 0.4]:
		_kit.rod(_seat, Vector3(x, 0, 0), Vector3(x, -2.0, 0), 0.015, PaperProps.CREAM)
	_kit.box(_seat, Vector3(1.0, 0.08, 0.4), Vector3(0, -2.0, 0), PaperProps.RED)
	interact = Interactable.new()
	interact.prompt = "Ride the swing"
	interact.position = Vector3(0, 0.8, 0)
	add_child(interact)


func is_riding() -> bool:
	return _ride_left > 0.0


## Ira sits on the swing and rides it for RIDE_SECONDS (her controls wait meanwhile).
func ride(ira: Ira) -> void:
	if is_riding():
		return
	_rider = ira
	_ride_left = RIDE_SECONDS
	ira.controls_locked = true
	Sound.play("jump", 0.8, -6.0)


func _process(delta: float) -> void:
	if _ride_left <= 0.0:
		_seat.rotation.x = lerpf(_seat.rotation.x, 0.0, 1.0 - exp(-delta * 3.0))
		return
	_ride_left = maxf(_ride_left - delta, 0.0)
	var t: float = RIDE_SECONDS - _ride_left
	_seat.rotation.x = sin(t * 3.2) * 0.6 * minf(1.0, _ride_left)
	if is_instance_valid(_rider):
		_rider.global_position = _seat.global_transform * Vector3(0, -1.98, 0)
		_rider.velocity = Vector3.ZERO
		if _ride_left <= 0.0:
			_rider.global_position = global_transform * Vector3(0, 0.05, 0.9)
			_rider.controls_locked = false
			_rider = null
