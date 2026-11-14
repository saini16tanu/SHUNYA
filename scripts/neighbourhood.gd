class_name Neighbourhood
extends Node3D
## Patang Nagar (Universe 1) dressed as a pop-up paper diorama of an Indian rooftop city at dusk,
## on the day of Patang Utsav (the kite festival). Built in code from simple shapes (PaperProps)
## around the level's gameplay blocks: every roof (group "roofs") gets terrace tiles and a house
## under it down to the street. Around them: a chai stall, a scooter, clothes lines, potted tulsi,
## a temple bell (T rings it), street lamps, neem trees, kites in the sky, festival bunting, a paper
## sun, distant houses with warm windows, and fireflies.
## Decorations of each quest area live under AreaKettle / AreaLamps / AreaKites, so the level can
## turn them grey (Vismriti) and give the colour back when that quest is done.
## Solid only: the chai stall counter and the scooter; trees/houses block the camera only.

const HOUSE_COLORS: Array[Color] = [PaperProps.MUSTARD, PaperProps.TERRACOTTA, PaperProps.SLATE, PaperProps.OLIVE]
const STREET_Y: float = -7.0
## Physics layer 3 (value 4): only the camera's spring arm touches it, so the camera slides in
## front of trees and house walls instead of ending up inside them. Ira never collides with it.
const CAMERA_ONLY_LAYER: int = 4
const CHAI_STALL_AT: Vector3 = Vector3(-4.5, 0, 0)

var kit: PaperProps = PaperProps.new()
var chai_stall: Node3D
var bell: Node3D
var area_kettle: Node3D
var area_lamps: Node3D
var area_kites: Node3D
var _swingers: Array[Array] = []  ## [node, axis ("x"/"z"), size, speed, phase]
var _kites: Array[Array] = []  ## [node, base position, phase]
var _time: float = 0.0
var _camera_blockers: StaticBody3D
var _bell_ring: float = 0.0


func _ready() -> void:
	var level: Node3D = get_parent() as Node3D
	_camera_blockers = StaticBody3D.new()
	_camera_blockers.collision_layer = CAMERA_ONLY_LAYER
	_camera_blockers.collision_mask = 0
	add_child(_camera_blockers)
	area_kettle = kit.node(self, Vector3.ZERO)
	area_kettle.name = "AreaKettle"
	area_lamps = kit.node(self, Vector3.ZERO)
	area_lamps.name = "AreaLamps"
	area_kites = kit.node(self, Vector3.ZERO)
	area_kites.name = "AreaKites"
	var k: int = 0
	for node: Node in level.find_children("*", "PaperBlock", true, false):
		var roof: PaperBlock = node as PaperBlock
		if roof != null and roof.is_in_group("roofs"):
			_dress_roof(roof, k)
			k += 1
	_street()
	chai_stall = _chai_stall(CHAI_STALL_AT)
	_scooter(Vector3(-5.8, 0, 8.2))
	_clothes_line(Vector3(-3.6, 0, -1.7), Vector3(-0.6, 0, -1.7), self)
	_clothes_line(Vector3(-30.6, 0, 5.0), Vector3(-30.6, 0, 10.5), area_kettle)
	for pot: Vector3 in [Vector3(-6.5, 0, 9.5), Vector3(6.5, 0, 9.5), Vector3(-6.4, 0, -1.5), Vector3(-1.5, 0, -1.5)]:
		_potted_plant(pot, self)
	for pot: Vector3 in [Vector3(-20.4, 0, -3.4), Vector3(-20.4, 0, 11.4), Vector3(-30.5, 0, -3.5)]:
		_potted_plant(pot, area_kettle)
	bell = _temple_bell(Vector3(1.5, 0, -1.4))
	_street_lamp(Vector3(-6.6, 0, 3.0), true)
	_street_lamp(Vector3(6.6, 0, 8.8), true)
	_street_lamp(Vector3(32.6, 0, 9.6), false)
	for tree: Vector3 in [Vector3(-9.5, 0, 12), Vector3(9.5, 0, 8), Vector3(-17, 0, -6), Vector3(19, 0, 13)]:
		_neem_tree(tree)
	for n: int in 6:
		_kite(n)
	_bunting(Vector3(-20.8, 0, -3.8), Vector3(-20.8, 0, 11.8), area_kettle)
	_bunting(Vector3(21.3, 0, 9.8), Vector3(32.7, 0, 9.8), area_kites)
	_bunting(Vector3(8.7, 0, -14.8), Vector3(12.8, 0, -14.8), area_lamps)
	_skyline()
	_paper_sun()
	_fireflies()


func _process(delta: float) -> void:
	_time += delta
	_bell_ring = maxf(_bell_ring - delta, 0.0)
	for item: Array in _swingers:
		var target: Node3D = item[0]
		var size: float = float(item[2]) * (1.0 + (3.0 * _bell_ring if target == bell else 0.0))
		var angle: float = size * sin(_time * float(item[3]) * (2.5 if target == bell and _bell_ring > 0.0 else 1.0) + float(item[4]))
		if item[1] == "x":
			target.rotation.x = angle
		else:
			target.rotation.z = angle
	for kite: Array in _kites:
		var node: Node3D = kite[0]
		var phase: float = float(kite[2])
		node.position = (kite[1] as Vector3) + Vector3(sin(_time * 0.4 + phase) * 0.8, sin(_time * 0.9 + phase) * 0.5, 0)
		node.rotation.z = sin(_time * 0.7 + phase) * 0.25


func swing_count() -> int:
	return _swingers.size() + _kites.size()


## T at the temple bell: it rings and swings hard for a moment.
func ring_bell() -> void:
	_bell_ring = 1.2
	Sound.play("bell")


func is_bell_ringing() -> bool:
	return _bell_ring > 0.0


## Which decoration area a roof belongs to (its parent node in the level: Kettle, Lamps, Kites).
func _area_for(roof: Node) -> Node3D:
	match str(roof.get_parent().name):
		"Kettle":
			return area_kettle
		"Lamps":
			return area_lamps
		"Kites":
			return area_kites
	return self


# ---- the roofs, dressed as terraces on houses ------------------------------------------------------

func _dress_roof(roof: PaperBlock, index: int) -> void:
	var s: Vector3 = roof.size
	var top: float = roof.position.y + s.y * 0.5
	if s.x * s.z >= 20.0:
		for k: int in int(s.x / 1.5):  # painted terrace tile lines
			var x: float = -s.x * 0.5 + (k + 1) * s.x / (int(s.x / 1.5) + 1)
			kit.box(roof, Vector3(0.025, 0.01, s.z - 0.4), Vector3(x, s.y * 0.5 + 0.005, 0), Color(0.82, 0.7, 0.58), 0.0, false)
	var bottom: float = roof.global_position.y - s.y * 0.5
	var h: float = bottom - STREET_Y
	if h <= 0.5:
		return
	var area: Node3D = _area_for(roof)
	var at: Vector3 = Vector3(roof.global_position.x, STREET_Y + h * 0.5, roof.global_position.z)
	var house: Node3D = kit.node(area, at)
	var w: Vector3 = Vector3(s.x - 0.1, h, s.z - 0.1)
	var color: Color = HOUSE_COLORS[index % HOUSE_COLORS.size()]
	kit.box(house, w, Vector3.ZERO, color, 0.0, true, true)
	if bool(roof.get_meta("windows", false)) or top > 1.0:
		for face: float in [-1.0, 1.0]:
			for row: int in 2:
				for col: int in maxi(int(w.x / 2.4), 1):
					var spot: Vector3 = Vector3(-w.x * 0.5 + 1.2 + col * 2.4, h * 0.5 - 1.4 - row * 2.2, (w.z * 0.5 + 0.03) * face)
					var lit: bool = (row + col + index) % 3 != 0
					kit.box(house, Vector3(0.75, 0.95, 0.05), spot, PaperProps.WINDOW_GLOW if lit else Color(0.3, 0.25, 0.35), 1.1 if lit else 0.0, false)
	if top > 1.0:  # a tall block is a tower itself: windows up its sides too
		for row: int in int(s.y / 2.0):
			kit.box(roof, Vector3(0.6, 0.8, 0.05), Vector3(0, s.y * 0.5 - 1.2 - row * 2.0, s.z * 0.5 + 0.03), PaperProps.WINDOW_GLOW, 1.0, false)
			kit.box(roof, Vector3(0.05, 0.8, 0.6), Vector3(s.x * 0.5 + 0.03, s.y * 0.5 - 1.2 - row * 2.0, 0), PaperProps.WINDOW_GLOW, 1.0, false)


## Festival bunting: little triangle flags on a string between two posts.
func _bunting(a: Vector3, b: Vector3, parent: Node3D) -> void:
	var top: float = 2.6
	for end: Vector3 in [a, b]:
		kit.cylinder(parent, 0.04, 0.05, top + 0.1, end + Vector3(0, (top + 0.1) * 0.5, 0), PaperProps.DARK_BROWN)
	kit.rod(parent, a + Vector3.UP * top, b + Vector3.UP * top, 0.01, PaperProps.CREAM)
	var count: int = int(a.distance_to(b) / 0.6)
	var colors: Array[Color] = [PaperProps.RED, PaperProps.MUSTARD, Color(0.3, 0.6, 0.95), Color(0.55, 0.3, 0.8), PaperProps.OLIVE]
	for k: int in count:
		var at: Vector3 = a.lerp(b, (k + 0.5) / count) + Vector3.UP * (top - 0.18 - 0.15 * sin(PI * (k + 0.5) / count))
		var flag: MeshInstance3D = kit.prism(parent, Vector3(0.3, 0.3, 0.02), at, colors[k % colors.size()], 0.0, false)
		flag.rotation = Vector3(0, atan2(b.x - a.x, b.z - a.z) + PI / 2.0, PI)


# ---- houses, street, skyline -------------------------------------------------------------------

func _street() -> void:
	kit.box(self, Vector3(110, 0.2, 90), Vector3(0, STREET_Y - 0.1, -12), Color(0.32, 0.27, 0.33), 0.0, false, true)
	kit.box(self, Vector3(1.2, 0.05, 20.0), Vector3(15, STREET_Y + 0.01, 4), Color(0.85, 0.82, 0.7), 0.0, false)  # alley stripe
	var lamp: Node3D = kit.node(self, Vector3(15, STREET_Y, 0))  # a street lamp down in the alley
	kit.cylinder(lamp, 0.06, 0.08, 5.0, Vector3(0, 2.5, 0), PaperProps.DARK_BROWN)
	kit.sphere(lamp, 0.25, Vector3(0, 5.1, 0), PaperProps.WINDOW_GLOW, 2.5, false)


## Rows of paper houses far away, with warm windows: the city around the diorama.
func _skyline() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for k: int in 16:
		var angle: float = -PI * 0.15 + k * PI * 1.3 / 16.0
		var distance: float = rng.randf_range(32.0, 40.0)
		var w: float = rng.randf_range(5.0, 9.0)
		var h: float = rng.randf_range(6.0, 14.0)
		var at: Vector3 = Vector3(sin(angle) * distance, STREET_Y + h * 0.5, -5.0 - cos(angle) * distance)
		var house: Node3D = kit.node(self, at, angle)
		kit.box(house, Vector3(w, h, 3.0), Vector3.ZERO, HOUSE_COLORS[k % 4].darkened(0.35), 0.0, false)
		for row: int in int(h / 3.0):
			for col: int in 2:
				if rng.randf() < 0.55:
					kit.box(house, Vector3(0.9, 1.0, 0.1), Vector3(-w * 0.22 + col * w * 0.44, h * 0.5 - 1.6 - row * 3.0, 1.55), PaperProps.WINDOW_GLOW, 1.4, false)
		if rng.randf() < 0.5:  # a water tank on top
			kit.cylinder(house, 0.8, 0.8, 1.4, Vector3(w * 0.2, h * 0.5 + 0.7, 0), Color(0.12, 0.11, 0.14), 0.0, false)


## A big flat paper sun sinking behind the houses, and two paper clouds.
func _paper_sun() -> void:
	var sun: MeshInstance3D = kit.cylinder(self, 9.0, 9.0, 0.2, Vector3(-28, 4, -60), Color(1.0, 0.62, 0.35), 1.6, false, 40)
	sun.rotation.x = PI / 2.0
	sun.rotation.y = 0.45
	for cloud: Array in [[Vector3(18, 16, -50), 1.0], [Vector3(-10, 20, -55), 0.8]]:
		var c: Node3D = kit.node(self, cloud[0])
		for k: int in 4:
			var puff: MeshInstance3D = kit.sphere(c, 2.4 * float(cloud[1]), Vector3(k * 2.6 - 4.0, (k % 2) * 0.8, 0), Color(1.0, 0.86, 0.8), 0.3, false)
			puff.scale = Vector3(1.0, 0.6, 0.4)


# ---- small things --------------------------------------------------------------------------------

## An invisible shape on the camera-only layer at `at` (`size` for boxes).
func _block_camera(shape: Shape3D, at: Vector3, size: Vector3) -> void:
	var box_shape: BoxShape3D = shape as BoxShape3D
	if box_shape != null:
		box_shape.size = size
	var holder: CollisionShape3D = CollisionShape3D.new()
	holder.shape = shape
	holder.position = at
	_camera_blockers.add_child(holder)


func _chai_stall(at: Vector3) -> Node3D:
	var counter: PaperBlock = PaperBlock.new()  # solid: you can jump on the counter
	counter.size = Vector3(1.9, 0.9, 0.8)
	counter.paper_color = PaperProps.TERRACOTTA
	counter.position = at + Vector3(0, 0.45, 0)
	add_child(counter)
	var stall: Node3D = kit.node(self, at)
	kit.box(stall, Vector3(1.95, 0.08, 0.85), Vector3(0, 0.94, 0), PaperProps.WOOD)
	for x: float in [-0.9, 0.9]:
		kit.box(stall, Vector3(0.07, 2.2, 0.07), Vector3(x, 1.1, -0.35), PaperProps.DARK_BROWN)
	for k: int in 5:  # striped awning
		var stripe: MeshInstance3D = kit.box(stall, Vector3(0.42, 0.05, 1.1), Vector3(-0.84 + k * 0.42, 2.15, 0.1), PaperProps.RED if k % 2 == 0 else PaperProps.CREAM)
		stripe.rotation.x = -0.25
	var stove: MeshInstance3D = kit.box(stall, Vector3(0.4, 0.1, 0.3), Vector3(-0.5, 1.03, 0), Color(0.25, 0.22, 0.25))  # the stove (its kettle is lost)
	stove.name = "Stove"
	for k: int in 3:  # little chai glasses
		kit.cylinder(stall, 0.045, 0.035, 0.1, Vector3(0.1 + k * 0.16, 1.03, 0.1), Color(0.85, 0.6, 0.35))
	kit.label(stall, "CHAI", Vector3(0, 2.45, 0.6), 64, PaperProps.MUSTARD)
	for x: float in [-0.5, 0.5]:  # stools
		kit.cylinder(stall, 0.18, 0.18, 0.4, Vector3(x, 0.2, 0.75), PaperProps.SLATE)
	return stall


func _scooter(at: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = at
	body.rotation.y = PI / 2.0
	add_child(body)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(0.55, 0.9, 1.5)
	shape.shape = box_shape
	shape.position = Vector3(0, 0.45, 0)
	body.add_child(shape)
	for z: float in [-0.55, 0.55]:
		var wheel: MeshInstance3D = kit.cylinder(body, 0.22, 0.22, 0.12, Vector3(0, 0.22, z), Color(0.12, 0.11, 0.13))
		wheel.rotation.z = PI / 2.0
	kit.box(body, Vector3(0.45, 0.35, 1.1), Vector3(0, 0.45, 0.05), PaperProps.RED)  # body
	kit.box(body, Vector3(0.4, 0.12, 0.7), Vector3(0, 0.7, -0.15), PaperProps.DARK_BROWN)  # seat
	kit.box(body, Vector3(0.4, 0.6, 0.15), Vector3(0, 0.75, 0.6), PaperProps.RED)  # front shield
	kit.box(body, Vector3(0.6, 0.05, 0.05), Vector3(0, 1.08, 0.62), Color(0.2, 0.2, 0.22))  # handlebar
	kit.sphere(body, 0.07, Vector3(0, 0.95, 0.7), PaperProps.WINDOW_GLOW, 1.5, false)  # headlight


func _clothes_line(a: Vector3, b: Vector3, parent: Node3D) -> void:
	var top: float = 2.25
	for end: Vector3 in [a, b]:
		kit.cylinder(parent, 0.04, 0.05, top + 0.1, end + Vector3(0, (top + 0.1) * 0.5, 0), PaperProps.DARK_BROWN)
	kit.rod(parent, a + Vector3.UP * top, b + Vector3.UP * top, 0.012, Color(0.9, 0.88, 0.8))
	var colors: Array[Color] = [PaperProps.RED, PaperProps.MUSTARD, PaperProps.SLATE, PaperProps.TERRACOTTA, PaperProps.OLIVE]
	var count: int = 5
	for k: int in count:
		var hook: Vector3 = a.lerp(b, (k + 0.6) / (count + 0.2)) + Vector3.UP * (top - 0.02)
		var cloth: Node3D = kit.node(parent, hook)
		var long: bool = k % 3 == 1  # a dupatta / saree strip, or a shirt
		var size: Vector3 = Vector3(0.35, 0.9, 0.025) if long else Vector3(0.45, 0.5, 0.03)
		kit.box(cloth, size, Vector3(0, -size.y * 0.5, 0), colors[k % colors.size()])
		if not long:
			kit.box(cloth, Vector3(0.7, 0.14, 0.03), Vector3(0, -0.07, 0), colors[k % colors.size()])  # sleeves
		_swingers.append([cloth, "x", 0.12, 1.3 + k * 0.17, k * 1.3])


func _potted_plant(at: Vector3, parent: Node3D) -> void:
	var pot: Node3D = kit.node(parent, at)
	kit.cylinder(pot, 0.25, 0.18, 0.36, Vector3(0, 0.18, 0), PaperProps.TERRACOTTA)
	kit.cylinder(pot, 0.27, 0.27, 0.05, Vector3(0, 0.37, 0), PaperProps.TERRACOTTA.darkened(0.1), 0.0, false)
	for k: int in 4:  # tulsi leaves
		var a: float = k * TAU / 4.0
		kit.sphere(pot, 0.14, Vector3(cos(a) * 0.1, 0.55 + (k % 2) * 0.1, sin(a) * 0.1), PaperProps.LEAF if k % 2 == 0 else PaperProps.LEAF_DARK)


func _temple_bell(at: Vector3) -> Node3D:
	var arch: Node3D = kit.node(self, at)
	for x: float in [-0.55, 0.55]:
		kit.box(arch, Vector3(0.12, 2.3, 0.12), Vector3(x, 1.15, 0), PaperProps.TERRACOTTA)
	kit.box(arch, Vector3(1.4, 0.16, 0.2), Vector3(0, 2.35, 0), PaperProps.MUSTARD)
	for k: int in 9:  # marigold garland
		var t: float = k / 8.0
		kit.sphere(arch, 0.055, Vector3(-0.5 + t, 2.2 - sin(t * PI) * 0.18, 0.11), Color(1.0, 0.55, 0.1) if k % 2 == 0 else PaperProps.MUSTARD, 0.0, false)
	var swinging: Node3D = kit.node(arch, Vector3(0, 2.27, 0))
	kit.rod(swinging, Vector3.ZERO, Vector3(0, -0.45, 0), 0.015, PaperProps.DARK_BROWN)
	kit.cylinder(swinging, 0.05, 0.2, 0.3, Vector3(0, -0.6, 0), Color(0.95, 0.72, 0.28), 0.3)
	kit.sphere(swinging, 0.05, Vector3(0, -0.78, 0), Color(0.6, 0.45, 0.2))
	bell = swinging
	_swingers.append([bell, "z", 0.18, 1.6, 0.0])
	var ring: Interactable = Interactable.new()
	ring.prompt = "Ring the temple bell"
	ring.position = Vector3(0, -1.6, 0)
	ring.radius = 2.0
	bell.add_child(ring)
	ring.used.connect(ring_bell)
	return swinging


func _street_lamp(at: Vector3, with_light: bool) -> void:
	var lamp: Node3D = kit.node(self, at)
	kit.cylinder(lamp, 0.05, 0.07, 2.8, Vector3(0, 1.4, 0), PaperProps.DARK_BROWN)
	kit.box(lamp, Vector3(0.5, 0.05, 0.05), Vector3(-0.2 * signf(at.x), 2.8, 0), PaperProps.DARK_BROWN)
	kit.prism(lamp, Vector3(0.35, 0.2, 0.35), Vector3(-0.42 * signf(at.x), 2.75, 0), PaperProps.DARK_BROWN)
	kit.sphere(lamp, 0.12, Vector3(-0.42 * signf(at.x), 2.6, 0), PaperProps.WINDOW_GLOW, 3.0, false)
	if with_light:  # only two real lights in the whole level (cheap)
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = Color(1.0, 0.75, 0.45)
		light.light_energy = 1.2
		light.omni_range = 6.0
		light.position = Vector3(-0.42 * signf(at.x), 2.4, 0)
		lamp.add_child(light)


func _neem_tree(at: Vector3) -> void:
	var tree: Node3D = kit.node(self, at)
	kit.cylinder(tree, 0.25, 0.4, 9.0, Vector3(0, STREET_Y + 4.5, 0), PaperProps.DARK_BROWN)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(at.x * 10.0 + at.z)
	for k: int in 7:
		var spot: Vector3 = Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(1.6, 4.0), rng.randf_range(-1.6, 1.6))
		var radius: float = rng.randf_range(1.0, 1.6)
		var leaves: MeshInstance3D = kit.sphere(tree, radius, spot, PaperProps.LEAF if k % 2 == 0 else PaperProps.LEAF_DARK)
		leaves.scale = Vector3(1.0, 0.75, 1.0)
		var ball: SphereShape3D = SphereShape3D.new()
		ball.radius = radius * 1.1
		_block_camera(ball, at + spot, Vector3.ZERO)
	var trunk: CylinderShape3D = CylinderShape3D.new()
	trunk.radius = 0.5
	trunk.height = 9.0
	_block_camera(trunk, at + Vector3(0, STREET_Y + 4.5, 0), Vector3.ZERO)


func _kite(k: int) -> void:
	var spots: Array[Vector3] = [Vector3(-12, 12, -5), Vector3(14, 14, -18), Vector3(-6, 16, -25), Vector3(22, 11, 14), Vector3(30, 18, -10), Vector3(-15, 13, 16)]
	var colors: Array[Color] = [PaperProps.RED, PaperProps.MUSTARD, PaperProps.SLATE, PaperProps.TERRACOTTA, Color(0.55, 0.3, 0.8), PaperProps.OLIVE]
	var kite: Node3D = kit.node(area_kites, spots[k], randf_range(-0.6, 0.6))
	var body: MeshInstance3D = kit.box(kite, Vector3(1.1, 1.1, 0.04), Vector3.ZERO, colors[k])
	body.rotation.z = PI / 4.0
	kit.rod(kite, Vector3(0, -0.78, 0), Vector3(0, 0.78, 0), 0.015, PaperProps.CREAM)
	for t: int in 3:  # little tail bows
		kit.box(kite, Vector3(0.18, 0.08, 0.02), Vector3(sin(t) * 0.12, -0.95 - t * 0.28, 0), colors[(k + 2) % colors.size()], 0.0, false)
	_kites.append([kite, spots[k], k * 1.7])


func _fireflies() -> void:
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	glow.albedo_color = Color(1.0, 0.95, 0.55)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.vertex_color_use_as_albedo = true
	var dot: QuadMesh = QuadMesh.new()
	dot.size = Vector2(0.08, 0.08)
	dot.material = glow
	var blink: Gradient = Gradient.new()
	blink.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 0.8, 1.0])
	blink.colors = PackedColorArray([Color(1, 1, 0.6, 0), Color(1, 1, 0.6, 1), Color(1, 1, 0.6, 0.3), Color(1, 1, 0.6, 1), Color(1, 1, 0.6, 0)])
	var flies: CPUParticles3D = CPUParticles3D.new()
	flies.mesh = dot
	flies.amount = 45
	flies.lifetime = 6.0
	flies.preprocess = 6.0
	flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flies.emission_box_extents = Vector3(10, 1.6, 8)
	flies.position = Vector3(0, 1.8, 4)
	flies.direction = Vector3(0, 1, 0)
	flies.spread = 180.0
	flies.gravity = Vector3.ZERO
	flies.initial_velocity_min = 0.1
	flies.initial_velocity_max = 0.35
	flies.color_ramp = blink
	add_child(flies)
