class_name RoomDecor
extends Node3D
## Ira's home universe: a cozy WESTERN bedroom at night, built in code from paper shapes (no
## downloads): twinkling fairy lights along the walls (emission only, no extra lights), posters,
## a bean bag, a laptop and a game controller on the desk, a potted plant, a bookshelf and a
## round rug. The bean bag and the bookshelf are solid; the rest is dressing.

const FAIRY: Array[Color] = [Color(1.0, 0.85, 0.5), Color(1.0, 0.65, 0.75), Color(0.75, 0.6, 1.0), Color(0.6, 0.9, 1.0)]

var kit: PaperProps = PaperProps.new()
var _bulbs: Array[MeshInstance3D] = []
var _time: float = 0.0
var _solid: StaticBody3D


func _ready() -> void:
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	add_child(_solid)
	_fairy_lights(Vector3(-4.95, 2.95, -3.95), Vector3(4.95, 2.95, -3.95), 26)
	_fairy_lights(Vector3(-4.95, 2.95, -3.95), Vector3(-4.95, 2.95, 3.8), 20)
	_poster(Vector3(3.6, 2.05, -3.97), 0.0, Vector2(1.2, 0.85), Color(0.2, 0.22, 0.4), "GAME ON", Color(0.75, 0.6, 1.0))
	_poster(Vector3(-3.0, 2.15, -3.97), 0.0, Vector2(0.8, 1.0), Color(0.98, 0.86, 0.6), "SPACE", Color(0.3, 0.35, 0.6))
	_poster(Vector3(-4.97, 1.9, -1.9), PI / 2.0, Vector2(1.0, 0.75), Color(0.6, 0.82, 0.78), "LEVEL 99", Color(0.95, 0.95, 0.9))
	_bean_bag(Vector3(4.0, 0, -1.2))
	_laptop(Vector3(3.55, 0.8, -3.35))
	_controller(Vector3(4.25, 0.81, -3.1))
	_plant(Vector3(-0.15, 0, -3.65))
	_bookshelf(Vector3(-4.75, 0, 3.0))
	_rug(Vector3(0.6, 0.012, -1.9))
	name = "RoomDecor"


func _process(delta: float) -> void:
	_time += delta
	for i: int in _bulbs.size():  # a slow, soft twinkle
		var shine: float = 0.75 + 0.25 * sin(_time * 1.6 + i * 1.7)
		_bulbs[i].scale = Vector3.ONE * shine


## A string of glowing bulbs sagging between two points.
func _fairy_lights(a: Vector3, b: Vector3, count: int) -> void:
	var points: Array[Vector3] = []
	for k: int in count + 1:
		var t: float = float(k) / count
		var sag: float = 0.18 * sin(fmod(t * 4.0, 1.0) * PI)
		points.append(a.lerp(b, t) + Vector3.DOWN * sag)
	for k: int in count:
		kit.rod(self, points[k], points[k + 1], 0.008, Color(0.25, 0.3, 0.25))
		var bulb: MeshInstance3D = kit.sphere(self, 0.045, points[k] + Vector3.DOWN * 0.05, FAIRY[k % FAIRY.size()], 3.0, false)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bulbs.append(bulb)


func _poster(at: Vector3, yaw: float, size: Vector2, paper: Color, text: String, ink: Color) -> void:
	var holder: Node3D = kit.node(self, at, yaw)
	kit.box(holder, Vector3(size.x, size.y, 0.02), Vector3.ZERO, paper)
	kit.label(holder, text, Vector3(0, -size.y * 0.3, 0.02), 34, ink)
	match text:
		"GAME ON":  # a big pixel heart
			for p: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(-2, 0), Vector2(-1, 0), Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(0, -2)]:
				kit.box(holder, Vector3(0.08, 0.08, 0.02), Vector3(p.x * 0.085, 0.12 + p.y * 0.085, 0.015), Color(1.0, 0.45, 0.6), 0.5, false)
		"SPACE":  # a planet with a ring
			kit.sphere(holder, 0.17, Vector3(0, 0.12, 0.02), Color(0.9, 0.55, 0.45))
			kit.box(holder, Vector3(0.55, 0.03, 0.02), Vector3(0, 0.12, 0.05), Color(0.4, 0.4, 0.6), 0.0, false).rotation.z = 0.25
		_:  # three stars
			for k: int in 3:
				kit.prism(holder, Vector3(0.12, 0.12, 0.02), Vector3(-0.25 + k * 0.25, 0.12, 0.015), Color(1.0, 0.85, 0.4), 0.5, false)
	for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1)]:  # tape
		var tape: MeshInstance3D = kit.box(holder, Vector3(0.14, 0.05, 0.01), Vector3(corner.x * size.x * 0.45, corner.y * size.y * 0.47, 0.016), Color(1, 1, 0.9, 1), 0.0, false)
		tape.rotation.z = 0.6 * corner.x


func _bean_bag(at: Vector3) -> void:
	var bag: Node3D = kit.node(self, at, -0.5)
	var seat: MeshInstance3D = kit.sphere(bag, 0.6, Vector3(0, 0.35, 0), Color(0.95, 0.6, 0.55))
	seat.scale = Vector3(1.0, 0.6, 1.0)
	var back: MeshInstance3D = kit.sphere(bag, 0.45, Vector3(0, 0.6, -0.35), Color(0.92, 0.55, 0.5))
	back.scale = Vector3(1.2, 0.9, 0.6)
	_solid_box(at + Vector3(0, 0.3, 0), Vector3(1.1, 0.6, 1.1))


func _laptop(at: Vector3) -> void:
	var laptop: Node3D = kit.node(self, at, 0.15)
	kit.box(laptop, Vector3(0.6, 0.03, 0.4), Vector3(0, 0.015, 0), Color(0.75, 0.76, 0.8))
	var lid: Node3D = kit.node(laptop, Vector3(0, 0.03, -0.2))
	lid.rotation.x = -0.25
	kit.box(lid, Vector3(0.6, 0.4, 0.025), Vector3(0, 0.2, 0), Color(0.75, 0.76, 0.8))
	kit.box(lid, Vector3(0.52, 0.32, 0.01), Vector3(0, 0.2, 0.016), Color(0.45, 0.4, 0.85), 1.4, false)  # glowing screen
	kit.label(lid, "PLAY", Vector3(0, 0.2, 0.025), 22, Color(1, 1, 1))


func _controller(at: Vector3) -> void:
	var pad: Node3D = kit.node(self, at, -0.4)
	kit.box(pad, Vector3(0.22, 0.04, 0.1), Vector3(0, 0.02, 0), Color(0.25, 0.25, 0.3))
	for side: float in [-1.0, 1.0]:
		kit.sphere(pad, 0.055, Vector3(0.1 * side, 0.02, 0.03), Color(0.25, 0.25, 0.3))
	for k: int in 4:
		kit.sphere(pad, 0.013, Vector3(0.07 + (k % 2) * 0.025, 0.045, -0.01 + floori(k / 2.0) * 0.025), FAIRY[k], 1.0, false)


func _plant(at: Vector3) -> void:
	var pot: Node3D = kit.node(self, at)
	kit.cylinder(pot, 0.22, 0.17, 0.4, Vector3(0, 0.2, 0), Color(0.95, 0.94, 0.9))
	for k: int in 7:
		var a: float = k * TAU / 7.0
		var leaf: MeshInstance3D = kit.sphere(pot, 1.0, Vector3(cos(a) * 0.15, 0.55 + (k % 3) * 0.1, sin(a) * 0.15), PaperProps.LEAF if k % 2 == 0 else PaperProps.LEAF_DARK)
		leaf.scale = Vector3(0.09, 0.25, 0.05)
		leaf.rotation = Vector3(sin(a) * 0.6, -a, cos(a) * 0.6)
	_solid_box(at + Vector3(0, 0.3, 0), Vector3(0.45, 0.6, 0.45))


func _bookshelf(at: Vector3) -> void:
	var shelf: Node3D = kit.node(self, at, PI / 2.0)
	var wood: Color = Color(0.92, 0.88, 0.8)
	kit.box(shelf, Vector3(1.4, 1.6, 0.04), Vector3(0, 0.8, -0.18), wood)  # back
	for side: float in [-1.0, 1.0]:
		kit.box(shelf, Vector3(0.05, 1.6, 0.4), Vector3(0.68 * side, 0.8, 0), wood)
	var colors: Array[Color] = [Color(0.85, 0.4, 0.4), Color(0.4, 0.55, 0.85), Color(0.95, 0.8, 0.4), Color(0.55, 0.75, 0.55), Color(0.7, 0.55, 0.9)]
	for row: int in 4:
		kit.box(shelf, Vector3(1.36, 0.04, 0.38), Vector3(0, 0.02 + row * 0.5, 0), wood)
		if row == 3:
			break
		for k: int in 6:  # books
			var h: float = 0.3 + 0.08 * ((k + row) % 3)
			kit.box(shelf, Vector3(0.12, h, 0.28), Vector3(-0.5 + k * 0.17, 0.04 + row * 0.5 + h * 0.5, 0), colors[(k + row * 2) % colors.size()])
	_solid_box(at + Vector3(0, 0.8, 0), Vector3(0.4, 1.6, 1.4))


func _rug(at: Vector3) -> void:
	for k: int in 3:
		var ring: MeshInstance3D = kit.cylinder(self, 1.3 - k * 0.35, 1.3 - k * 0.35, 0.01, at + Vector3.UP * k * 0.002, [Color(0.8, 0.72, 0.92), Color(0.98, 0.9, 0.8), Color(0.92, 0.7, 0.75)][k], 0.0, false, 32)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _solid_box(at: Vector3, size: Vector3) -> void:
	var holder: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	holder.shape = shape
	holder.position = at
	_solid.add_child(holder)
