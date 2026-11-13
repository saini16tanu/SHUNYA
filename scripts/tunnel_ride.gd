extends Node3D
## The ride through the Gehra-Keeda: the camera rushes down a tunnel of glowing purple ink
## threads (rings and spiralling stitches) for RIDE_SECONDS, then a card "Chapter 2 - Chamak Nagar"
## and the new level. Any key (or ENTER) skips straight to the card.

const NEXT_LEVEL: String = "res://scenes/levels/chamak_nagar.tscn"
const RIDE_SECONDS: float = 4.0
const CARD_SECONDS: float = 2.2
const LENGTH: float = 120.0

## Loads a level by path. Tests swap it for one that only records the path.
var change_scene: Callable = _change_scene
var _time: float = 0.0
var _carded: bool = false
var _left: bool = false
var _rings: Array[Node3D] = []

@onready var _camera: Camera3D = $Camera
@onready var _card: TitleCard = $TitleCard


func _ready() -> void:
	Sound.play_music("", 1.0)
	Sound.play("teleport", 0.5)
	var kit: PaperProps = PaperProps.new()
	var colors: Array[Color] = [Color(0.7, 0.45, 1.0), Color(0.55, 0.3, 0.9), Color(0.9, 0.7, 1.0)]
	for k: int in 48:
		var ring: Node3D = kit.node(self, Vector3(0, 0, -k * LENGTH / 48.0))
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 2.6
		torus.outer_radius = 2.75
		torus.rings = 24
		torus.ring_segments = 4
		var band: MeshInstance3D = kit.mesh(ring, torus, Vector3.ZERO, colors[k % 3], 2.0, false)
		band.rotation.x = PI / 2.0
		for s: int in 6:  # stitches across each ring
			var a: float = s * TAU / 6.0 + k * 0.4
			kit.rod(ring, Vector3(cos(a), sin(a), 0) * 2.7, Vector3(cos(a + 0.5), sin(a + 0.5), -1.2) * 2.7, 0.03, colors[(k + s) % 3])
		_rings.append(ring)


func _process(delta: float) -> void:
	_time += delta
	if not _carded:
		var t: float = clampf(_time / RIDE_SECONDS, 0.0, 1.0)
		_camera.position.z = -LENGTH * 0.85 * (t * t * (3.0 - 2.0 * t))  # ease in and out
		_camera.rotation.z = t * TAU * 0.5  # a slow corkscrew
		for i: int in _rings.size():
			_rings[i].rotation.z += delta * (0.6 if i % 2 == 0 else -0.6)
		if _time >= RIDE_SECONDS:
			skip()
	elif _time >= CARD_SECONDS and not _left:
		_left = true
		change_scene.call(NEXT_LEVEL)


## End the ride now and show the chapter card.
func skip() -> void:
	if _carded:
		return
	_carded = true
	_time = 0.0
	_card.show_card("Chapter 2", "Chamak Nagar", 0.0, true)
	Sound.play("chapter_end")


func is_riding() -> bool:
	return not _carded


func _unhandled_input(event: InputEvent) -> void:
	if not _carded and TitleScreen.is_start_event(event):
		skip()


func _change_scene(path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(path)
