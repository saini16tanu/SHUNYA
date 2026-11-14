class_name Interactable
extends Node3D
## Something Ira can use with T when she is near it: the level shows a small paper prompt
## ("[T] Ring the bell") for the nearest one and calls use(). Put it as a child of the thing; on use
## the parent wobbles and puffs a little dust. `enabled` = false hides it (e.g. a lamp already lit).

signal used

@export var prompt: String = "Look"
@export var radius: float = 1.8
@export var enabled: bool = true

var _wobble: Tween


func _ready() -> void:
	add_to_group("interactables")


func use() -> void:
	if not enabled:
		return
	wobble()
	used.emit()


## A little wobble and a puff, so things feel touched.
func wobble() -> void:
	var target: Node3D = get_parent() as Node3D
	if target == null:
		return
	if _wobble != null and _wobble.is_valid():
		_wobble.kill()
	var base: Vector3 = target.scale
	_wobble = target.create_tween()
	_wobble.tween_property(target, "scale", base * Vector3(1.08, 0.92, 1.08), 0.07)
	_wobble.tween_property(target, "scale", base * Vector3(0.96, 1.05, 0.96), 0.08)
	_wobble.tween_property(target, "scale", base, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if target.is_inside_tree() and target.get_parent() != null:
		DustPuff.spawn(target.get_parent(), global_position, 0.35)


## The nearest enabled interactable within its radius of `at`, or null.
static func nearest(tree: SceneTree, at: Vector3) -> Interactable:
	var best: Interactable = null
	var best_d: float = INF
	for node: Node in tree.get_nodes_in_group("interactables"):
		var it: Interactable = node as Interactable
		if it == null or not it.enabled or not it.is_visible_in_tree():
			continue
		var d: float = it.global_position.distance_to(at)
		if d <= it.radius and d < best_d:
			best = it
			best_d = d
	return best
