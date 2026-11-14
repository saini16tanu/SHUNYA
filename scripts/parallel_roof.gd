class_name ParallelRoof
extends Node3D
## The finale's stitched seam (Maa Maha-Keeda, the BIG worm, holds the universes together like
## thread): two versions of the tallest roof, children "WorldA" and "WorldB". Only one is real at a
## time. R (shift) swaps them with a stitch of thread: in A the bridge is broken but the gate is
## open; in B the bridge is whole but the gate is closed. A shift that would put a wall where Ira
## stands is refused, so she can never end up inside one.

signal shifted(world_b: bool)

var world_b: bool = false

@onready var _a: Node3D = $WorldA
@onready var _b: Node3D = $WorldB


func _ready() -> void:
	_apply()


## R: into the other version of the roof. False (nothing changes) when Ira would be inside a wall.
func shift(ira: Ira) -> bool:
	if ira != null and blocks(not world_b, ira):
		Sound.play("nope")
		return false
	world_b = not world_b
	_apply()
	Sound.play("seam")
	ScreenFX.paper_fade(0.25)
	shifted.emit(world_b)
	return true


## Would version `b` (true = WorldB) have a solid box where Ira's body is?
func blocks(b: bool, ira: Ira) -> bool:
	var body: AABB = AABB(ira.global_position + Vector3(-0.3, 0.05, -0.3), Vector3(0.6, 1.25, 0.6))
	for node: Node in (_b if b else _a).find_children("*", "CollisionShape3D", true, false):
		var holder: CollisionShape3D = node as CollisionShape3D
		var box: BoxShape3D = holder.shape as BoxShape3D
		if box == null:
			continue
		var at: Vector3 = holder.global_position
		if AABB(at - box.size * 0.5, box.size).intersects(body):
			return true
	return false


func _apply() -> void:
	for pair: Array in [[_a, not world_b], [_b, world_b]]:
		var world: Node3D = pair[0]
		var real: bool = pair[1]
		world.visible = real
		for node: Node in world.find_children("*", "", true, false):
			var body: CollisionObject3D = node as CollisionObject3D
			if body != null:
				if not body.has_meta("real_layer"):
					body.set_meta("real_layer", body.collision_layer)
				body.collision_layer = int(body.get_meta("real_layer")) if real else 0
