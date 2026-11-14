class_name MahaKeeda
extends Node3D
## Maa Maha-Keeda, the BIG worm, as a giant glowing silhouette across the dusk sky (the finale).
## Unshaded, emissive spheres only (no lights). Hidden until appear(); then she drifts and breathes.

const SEGMENTS: int = 16

var _kit: PaperProps = PaperProps.new()
var _parts: Array[MeshInstance3D] = []
var _time: float = 0.0
var _shown: float = 0.0


func _ready() -> void:
	visible = false
	for k: int in SEGMENTS:
		var radius: float = 4.2 - absf(k - 4.0) * 0.18
		var part: MeshInstance3D = _kit.sphere(self, maxf(radius, 1.6), Vector3.ZERO, Color(0.55, 0.3, 0.95), 1.6, false)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parts.append(part)
	for side: float in [-1.0, 1.0]:  # big gentle eyes on the head
		var eye: MeshInstance3D = _kit.sphere(_parts[0], 0.9, Vector3(side * 1.6, 1.0, 3.4), Color(1.0, 0.95, 1.0), 2.5, false)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place()


func appear() -> void:
	visible = true


func is_shown() -> bool:
	return visible


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_shown = minf(_shown + delta * 0.5, 1.0)
	scale = Vector3.ONE * lerpf(0.2, 1.0, smoothstep(0.0, 1.0, _shown))
	_place()


func _place() -> void:
	for k: int in _parts.size():
		var t: float = k * 0.42
		_parts[k].position = Vector3(-k * 5.2, sin(_time * 0.6 - t) * 3.0 + k * 0.4, cos(_time * 0.4 - t) * 2.0)
