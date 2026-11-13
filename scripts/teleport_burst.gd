extends CPUParticles3D
## One purple puff at the start or end of a teleport. Frees itself when it is done.


func _ready() -> void:
	emitting = true
	get_tree().create_timer(lifetime + 0.3).timeout.connect(queue_free)
