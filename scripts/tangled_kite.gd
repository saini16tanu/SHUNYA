class_name TangledKite
extends Node3D
## A festival kite tangled up by Vismriti (Quest 3): grey, wrapped in scribbled thread, stuck high
## on a bamboo pole (or hanging from a Vismriti blob). Lowered within reach (lower(true)) or dropped
## on the roof (drop_at), T frees it: it turns colourful and flies up into the sky.

signal freed(kite: TangledKite)

const HIGH: float = 6.2
const LOW: float = 1.3

@export var pole: bool = true
@export var color_index: int = 0

var is_free: bool = false
var is_low: bool = false
var interact: Interactable
var _kit: PaperProps = PaperProps.new()
var _kite: Node3D
var _tangle: Node3D
var _tween: Tween


func _ready() -> void:
	add_to_group("tangled_kites")
	if pole:
		_kit.cylinder(self, 0.05, 0.07, HIGH + 0.6, Vector3(0, (HIGH + 0.6) * 0.5, 0), PaperProps.WOOD)
	_kite = FestivalProps.kite(_kit, self, Vector3(0.3, HIGH if pole else LOW, 0), FestivalProps.KITE_COLORS[color_index % FestivalProps.KITE_COLORS.size()])
	PaperGrey.set_grey(_kite, true)
	_tangle = _kit.node(_kite, Vector3.ZERO)
	for k: int in 7:  # scribbled grey thread wrapped round it
		var loop: MeshInstance3D = _kit.cylinder(_tangle, 0.42 - k * 0.03, 0.42 - k * 0.03, 0.02, Vector3(0, 0, 0.04), Color(0.4, 0.38, 0.42), 0.0, false, 12)
		loop.rotation = Vector3(PI / 2.0 + k * 0.4, k * 0.7, k * 0.3)
	interact = Interactable.new()
	interact.prompt = "Free the kite"
	interact.radius = 1.9
	add_child(interact)
	interact.used.connect(free_kite)
	is_low = not pole and not get_parent() is VismritiBlob  # held by a blob: out of reach until it melts
	_update_interact()


func kite_position() -> Vector3:
	return _kite.global_position


## The pole's pulley: down within reach while `on` (a crate holds the switch), else back up.
func lower(on: bool) -> void:
	if is_free or not pole or is_low == on:
		return
	is_low = on
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_kite, "position:y", LOW if on else HIGH, 0.9).set_trans(Tween.TRANS_SINE)
	_update_interact()


## Dropped on the roof at `at` (the blob holding it melted away): it moves to `new_parent`.
func drop_at(at: Vector3, new_parent: Node = null) -> void:
	if new_parent != null and get_parent() != new_parent:
		reparent(new_parent)
	global_position = at
	rotation = Vector3.ZERO
	_kite.position = Vector3(0.3, LOW, 0)
	is_low = true
	_update_interact()


## T: untangled, colourful again, and up it flies.
func free_kite() -> void:
	if is_free or not is_low:
		return
	is_free = true
	interact.enabled = false
	_tangle.queue_free()
	PaperGrey.set_grey(_kite, false)
	Sound.play("yaad", 1.3, -4.0)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_kite, "position", _kite.position + Vector3(2.0, 14.0, -3.0), 3.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	freed.emit(self)


func _update_interact() -> void:
	interact.enabled = is_low and not is_free
	interact.position = Vector3(0.3, LOW, 0)


func _process(delta: float) -> void:
	if is_free:
		_kite.rotation.z = sin(Time.get_ticks_msec() * 0.003) * 0.3
	else:
		_kite.rotation.z = lerpf(_kite.rotation.z, 0.5, delta)
