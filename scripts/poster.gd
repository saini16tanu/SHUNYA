class_name Poster
extends Node3D
## A giant neon paper poster in Chamak Nagar that Ira can step INTO (Poster Walk).
## The poster faces +Z; its origin is the middle of its bottom edge. Painted ledges on it are solid
## only on POSTER_LAYER, so they exist just for Ira while she walks inside the poster as a flat
## paper cutout (see Ira.enter_poster). In 2D, standing in front of it, W / Up steps in; C pops
## out. Ledges in fade group 0 or 1 blink in and out (Vismriti stains): wait for your moment.
## Vismriti blobs nearby make the poster's colours fade (visual only).

const POSTER_LAYER: int = 8  ## physics layer 4
const LEDGE_THICK: float = 0.25

@export var size: Vector2 = Vector2(12, 8)
## Painted ledges in the poster's own coordinates: (left x, top y, width, fade group or -1).
@export var ledges: Array[Vector4] = []
@export var title: String = "IRA - CHAMPION"
@export var art_color: Color = Color(0.85, 0.25, 0.6)
@export var fade_period: float = 2.4  ## seconds for one blink cycle of fading ledges

var _kit: PaperProps = PaperProps.new()
var _door: Area3D
var _backing: MeshInstance3D
var _backing_material: StandardMaterial3D
var _fade_ledges: Array[Array] = []  ## [StaticBody3D, MeshInstance3D, group]
var _time: float = 0.0
var _stain: float = 0.0  ## 0 = bright, 1 = faded grey by Vismriti


func _ready() -> void:
	_backing_material = StandardMaterial3D.new()
	_backing_material.albedo_color = art_color.darkened(0.55)
	_backing_material.emission_enabled = true
	_backing_material.emission = art_color.darkened(0.3)
	_backing_material.emission_energy_multiplier = 0.6
	_backing = MeshInstance3D.new()
	var board: BoxMesh = BoxMesh.new()
	board.size = Vector3(size.x, size.y, 0.12)
	_backing.mesh = board
	_backing.material_override = _backing_material
	_backing.position = Vector3(0, size.y * 0.5, -0.06)
	_backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_backing)
	_frame()
	_art()
	for ledge: Vector4 in ledges:
		_add_ledge(ledge)
	_door = Area3D.new()
	_door.collision_mask = 1
	_door.monitorable = false
	var zone: CollisionShape3D = CollisionShape3D.new()
	var zone_box: BoxShape3D = BoxShape3D.new()
	zone_box.size = Vector3(size.x, size.y + 1.0, 9.0)
	zone.shape = zone_box
	zone.position = Vector3(0, size.y * 0.5, 4.5)
	_door.add_child(zone)
	add_child(_door)


## Is Ira standing in front of this poster (so W can take her in)?
func has_body(body: Node3D) -> bool:
	return _door.overlaps_body(body)


## The direction the poster faces (out of the picture).
func normal() -> Vector3:
	return global_basis.z.normalized()


## Surface point: z of the painted surface, a hair in front of it.
func surface_z() -> float:
	return global_position.z + 0.06


## A Vismriti blob is near: the colours fade a little (they come back slowly).
func stain(amount: float) -> void:
	_stain = clampf(_stain + amount, 0.0, 1.0)


func stain_amount() -> float:
	return _stain


## Is fading ledge number `index` (in the order of `ledges`) solid right now?
func ledge_solid(index: int) -> bool:
	for item: Array in _fade_ledges:
		if int((item[0] as Node).get_meta("index", -1)) == index:
			return not (item[0] as StaticBody3D).get_child(0).get("disabled")
	return true


func _process(delta: float) -> void:
	_time += delta
	_stain = maxf(_stain - delta * 0.15, 0.0)
	var grey: Color = Color(0.45, 0.44, 0.47)
	_backing_material.albedo_color = art_color.darkened(0.55).lerp(grey, _stain)
	_backing_material.emission = art_color.darkened(0.3).lerp(grey.darkened(0.5), _stain)
	for item: Array in _fade_ledges:
		var on: bool = ledge_on(int(item[2]), _time)
		((item[0] as StaticBody3D).get_child(0) as CollisionShape3D).disabled = not on
		(item[1] as MeshInstance3D).transparency = 0.0 if on else 0.75


## Fading ledge timing: group 0 is solid for the first 65% of each cycle, group 1 from 50% on,
## so there is always a short moment when both are solid.
func ledge_on(group: int, time: float) -> bool:
	if group < 0:
		return true
	var phase: float = fmod(time, fade_period) / fade_period
	return phase < 0.65 if group == 0 else phase >= 0.5 or phase < 0.15


func _add_ledge(ledge: Vector4) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = POSTER_LAYER
	body.collision_mask = 0
	body.position = Vector3(ledge.x - size.x * 0.5 + ledge.z * 0.5, ledge.y - LEDGE_THICK * 0.5, 0.0)
	body.set_meta("index", ledges.find(ledge))
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(ledge.z, LEDGE_THICK, 0.8)
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	var fading: bool = ledge.w >= 0.0
	var color: Color = Color(0.98, 0.93, 0.8) if not fading else Color(0.75, 0.9, 1.0)
	var strip: MeshInstance3D = _kit.box(body, Vector3(ledge.z, LEDGE_THICK, 0.06), Vector3(0, 0, 0.02), color, 0.8)
	_kit.box(body, Vector3(ledge.z, 0.05, 0.07), Vector3(0, -LEDGE_THICK * 0.5, 0.02), art_color, 1.5, false)  # neon under-line
	if fading:
		_fade_ledges.append([body, strip, int(ledge.w)])


func _frame() -> void:
	var glow: Color = art_color.lightened(0.3)
	for side: float in [-1.0, 1.0]:
		_kit.box(self, Vector3(0.18, size.y + 0.18, 0.15), Vector3(side * size.x * 0.5, size.y * 0.5, 0), glow, 2.2, false)
		_kit.box(self, Vector3(size.x + 0.18, 0.18, 0.15), Vector3(0, size.y * 0.5 + side * size.y * 0.5, 0), glow, 2.2, false)


## Big poster art: the title in neon letters, stars and a sweep of light (cheap shapes only).
func _art() -> void:
	var words: Label3D = _kit.label(self, title, Vector3(0, size.y - 1.0, 0.03), int(clampf(size.x * 16.0, 96.0, 300.0)), Color(1.0, 0.92, 0.6), true)
	words.pixel_size = 0.01
	words.outline_size = 18
	for k: int in 6:
		var spot: Vector3 = Vector3(-size.x * 0.42 + k * size.x * 0.17, size.y * (0.35 + 0.3 * float(k % 2)), 0.02)
		var star: MeshInstance3D = _kit.box(self, Vector3(0.35, 0.35, 0.02), spot, art_color.lightened(0.45), 1.8, false)
		star.rotation.z = PI / 4.0
	var sweep: MeshInstance3D = _kit.box(self, Vector3(size.x * 0.9, 0.25, 0.02), Vector3(0, size.y * 0.55, 0.015), art_color.lightened(0.2), 1.0, false)
	sweep.rotation.z = 0.12
