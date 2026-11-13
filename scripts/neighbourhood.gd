class_name Neighbourhood
extends Node3D
## Patang Nagar (Universe 1) dressed as a pop-up paper diorama of an Indian neighbourhood at dusk.
## Built in code from simple shapes (PaperProps), around the level's gameplay blocks, which keep
## their colliders: the two floors become rooftops of lit houses over an alley, the blocks become
## crates, water tanks, a tank on a stand and a stair-room. Around them: a chai stall, a scooter,
## clothes lines, potted tulsi, a temple bell, street lamps, neem trees, kites in the sky, a paper
## sun, distant houses with warm windows, and fireflies. Kites, clothes and the bell sway gently.
## Purely visual except the chai stall counter and the scooter, which you can hop on.

const HOUSE_COLORS: Array[Color] = [PaperProps.MUSTARD, PaperProps.TERRACOTTA, PaperProps.SLATE, PaperProps.OLIVE]
const STREET_Y: float = -7.0
## Physics layer 3 (value 4): only the camera's spring arm touches it, so the camera slides in
## front of trees and house walls instead of ending up inside them. Ira never collides with it.
const CAMERA_ONLY_LAYER: int = 4

var kit: PaperProps = PaperProps.new()
var _swingers: Array[Array] = []  ## [node, axis ("x"/"z"), size, speed, phase]
var _kites: Array[Array] = []  ## [node, base position, phase]
var _time: float = 0.0
var _camera_blockers: StaticBody3D


func _ready() -> void:
	var level: Node3D = get_parent() as Node3D
	_camera_blockers = StaticBody3D.new()
	_camera_blockers.collision_layer = CAMERA_ONLY_LAYER
	_camera_blockers.collision_mask = 0
	add_child(_camera_blockers)
	_dress_blocks(level)
	for floor_info: Array in [["FloorA", 0], ["FloorB", 2]]:
		var floor_block: PaperBlock = level.get_node_or_null(str(floor_info[0])) as PaperBlock
		if floor_block != null:
			_houses_under(floor_block, int(floor_info[1]))
	_street()
	_chai_stall(Vector3(-4.6, 0, -16.3))
	_scooter(Vector3(-2.9, 0, 7.4))
	_clothes_line(Vector3(1.4, 0, 5.4), Vector3(5.7, 0, 5.4))
	_clothes_line(Vector3(-5.6, 0, -8.6), Vector3(-2.2, 0, -8.6))
	for pot: Vector3 in [Vector3(-5.5, 0, 9.4), Vector3(5.5, 0, 3.5), Vector3(-5.4, 0, -1.5), Vector3(5.4, 0, -8.1), Vector3(-5.4, 0, -18.4), Vector3(5.4, 0, -18.4), Vector3(1.0, 0, -1.6)]:
		_potted_plant(pot)
	_temple_bell(Vector3(-2.4, 0, -17.9))
	_street_lamp(Vector3(5.6, 0, 9.6), true)
	_street_lamp(Vector3(-5.6, 0, -18.6), true)
	_street_lamp(Vector3(5.6, 0, -7.9), false)
	for tree: Vector3 in [Vector3(-8.5, 0, 6), Vector3(8.6, 0, -3), Vector3(-8.6, 0, -12), Vector3(8.5, 0, -17), Vector3(-9.5, 0, 15.5)]:
		_neem_tree(tree)
	for k: int in 6:
		_kite(k)
	_skyline()
	_paper_sun()
	_fireflies()


func _process(delta: float) -> void:
	_time += delta
	for item: Array in _swingers:
		var target: Node3D = item[0]
		var angle: float = float(item[2]) * sin(_time * float(item[3]) + float(item[4]))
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


# ---- the gameplay blocks, dressed as rooftop things ----------------------------------------------

func _dress_blocks(level: Node3D) -> void:
	var a: PaperBlock = level.get_node_or_null("FloorA") as PaperBlock
	var b: PaperBlock = level.get_node_or_null("FloorB") as PaperBlock
	for roof: PaperBlock in [a, b]:
		if roof == null:
			continue
		roof.paper_color = Color(0.93, 0.84, 0.72) if roof == a else Color(0.9, 0.8, 0.7)
		for k: int in 8:  # painted terrace tile lines
			var x: float = -roof.size.x * 0.5 + (k + 1) * roof.size.x / 9.0
			kit.box(roof, Vector3(0.025, 0.01, roof.size.z - 0.4), Vector3(x, 0.505, 0), Color(0.82, 0.7, 0.58), 0.0, false)
	_water_tank(level.get_node_or_null("StepHigh") as PaperBlock, Color(0.16, 0.15, 0.18))
	_water_tank(level.get_node_or_null("TowerHigh") as PaperBlock, PaperProps.SLATE)
	for crate_name: String in ["StepLow", "TowerLow", "AayamTutorial/Seedhi"]:
		_crates(level.get_node_or_null(crate_name) as PaperBlock)
	_tank_on_stand(level.get_node_or_null("AayamTutorial/UnchiShelf") as PaperBlock)
	_stair_room(level.get_node_or_null("Wall") as PaperBlock)


## A round black (or blue) plastic tank: the box collider is hidden, a cylinder shows instead.
func _water_tank(block: PaperBlock, color: Color) -> void:
	if block == null:
		return
	block.show_box = false
	var h: float = block.size.y
	var r: float = minf(block.size.x, block.size.z) * 0.5
	kit.cylinder(block, r, r * 0.96, h - 0.05, Vector3(0, -0.025, 0), color, 0.0, true, 20)
	for k: int in 3:  # ribs
		kit.cylinder(block, r + 0.03, r + 0.03, 0.06, Vector3(0, -h * 0.5 + h * (k + 1) / 4.0, 0), color.lightened(0.15), 0.0, false, 20)
	kit.cylinder(block, r * 0.4, r * 0.42, 0.1, Vector3(0, h * 0.5 - 0.02, 0), color.lightened(0.2), 0.0, true, 16)  # lid


## Wooden crates: the box stays, with dark plank lines and corner posts.
func _crates(block: PaperBlock) -> void:
	if block == null:
		return
	block.paper_color = PaperProps.WOOD
	var s: Vector3 = block.size
	for side: float in [-1.0, 1.0]:
		for k: int in 3:
			kit.box(block, Vector3(s.x * 0.98, 0.03, 0.02), Vector3(0, -s.y * 0.5 + s.y * (k + 1) / 4.0, (s.z * 0.5 + 0.01) * side), PaperProps.DARK_BROWN, 0.0, false)
		kit.box(block, Vector3(0.02, s.y * 0.98, s.z * 0.98), Vector3((s.x * 0.5 + 0.01) * side, 0, 0), PaperProps.WOOD.darkened(0.15), 0.0, false)


## The tall shelf of the 2D tutorial: a water tank on an iron stand. Flat top for landing.
func _tank_on_stand(block: PaperBlock) -> void:
	if block == null:
		return
	block.show_box = false
	var s: Vector3 = block.size
	var stand_top: float = 0.0
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.box(block, Vector3(0.08, s.y * 0.5, 0.08), Vector3(x * s.x * 0.42, -s.y * 0.25, z * s.z * 0.42), PaperProps.DARK_BROWN)
	kit.box(block, Vector3(s.x, 0.08, s.z), Vector3(0, stand_top, 0), PaperProps.DARK_BROWN)
	kit.rod(block, Vector3(-s.x * 0.42, -s.y * 0.5, -s.z * 0.42), Vector3(s.x * 0.42, 0, -s.z * 0.42), 0.025, PaperProps.DARK_BROWN)
	var r: float = s.x * 0.48
	kit.cylinder(block, r, r, s.y * 0.5 - 0.06, Vector3(0, s.y * 0.25 + 0.01, 0), PaperProps.TERRACOTTA.darkened(0.1), 0.0, true, 18)
	kit.cylinder(block, r * 0.4, r * 0.42, 0.08, Vector3(0, s.y * 0.5 - 0.02, 0), PaperProps.CREAM, 0.0, true, 14)


## A rooftop stair-room ("mumty"): the wall gets a door, a lit window and a little roof.
func _stair_room(block: PaperBlock) -> void:
	if block == null:
		return
	block.paper_color = PaperProps.TERRACOTTA
	var s: Vector3 = block.size
	for side: float in [-1.0, 1.0]:
		kit.box(block, Vector3(0.9, 1.9, 0.04), Vector3(1.3, -s.y * 0.5 + 0.95, (s.z * 0.5 + 0.02) * side), PaperProps.DARK_BROWN)
		kit.box(block, Vector3(0.8, 0.6, 0.04), Vector3(-1.2, 0.35, (s.z * 0.5 + 0.02) * side), PaperProps.WINDOW_GLOW, 1.2)
	kit.box(block, Vector3(s.x + 0.4, 0.14, s.z + 0.5), Vector3(0, s.y * 0.5 + 0.07, 0), PaperProps.CREAM)


# ---- houses, street, skyline -------------------------------------------------------------------

## Two houses under a rooftop floor, from the street up, with warm lit windows.
func _houses_under(floor_block: PaperBlock, colour_index: int) -> void:
	var s: Vector3 = floor_block.size
	var top: float = floor_block.position.y - s.y * 0.5
	var h: float = top - STREET_Y
	for k: int in 2:
		var house: Node3D = kit.node(self, Vector3(floor_block.position.x - s.x * 0.25 + k * s.x * 0.5, STREET_Y + h * 0.5, floor_block.position.z))
		var w: Vector3 = Vector3(s.x * 0.5 - 0.05, h, s.z - 0.1)
		var color: Color = HOUSE_COLORS[(colour_index + k) % HOUSE_COLORS.size()]
		kit.box(house, w, Vector3.ZERO, color, 0.0, true, true)
		_block_camera(BoxShape3D.new(), house.position, w)
		for face: float in [-1.0, 1.0]:  # windows on both long faces (the alley and the far side)
			for row: int in 2:
				for col: int in 3:
					var at: Vector3 = Vector3(-w.x * 0.33 + col * w.x * 0.33, h * 0.5 - 1.4 - row * 2.2, (w.z * 0.5 + 0.03) * face)
					var lit: bool = (row + col + k) % 3 != 0
					kit.box(house, Vector3(0.75, 0.95, 0.05), at, PaperProps.WINDOW_GLOW if lit else Color(0.3, 0.25, 0.35), 1.1 if lit else 0.0, false)
					kit.box(house, Vector3(0.95, 0.08, 0.15), at + Vector3(0, -0.55, 0.05 * face), PaperProps.CREAM, 0.0, false)  # sill
		var outer: float = -1.0 if k == 0 else 1.0  # windows on the outer side wall too
		for row: int in 2:
			for col: int in 4:
				var side_at: Vector3 = Vector3((w.x * 0.5 + 0.03) * outer, h * 0.5 - 1.4 - row * 2.2, -w.z * 0.36 + col * w.z * 0.24)
				var on: bool = (row + col) % 2 == 0
				kit.box(house, Vector3(0.05, 0.95, 0.75), side_at, PaperProps.WINDOW_GLOW if on else Color(0.3, 0.25, 0.35), 1.1 if on else 0.0, false)


func _street() -> void:
	kit.box(self, Vector3(60, 0.2, 70), Vector3(0, STREET_Y - 0.1, -5), Color(0.32, 0.27, 0.33), 0.0, false, true)
	kit.box(self, Vector3(1.2, 0.05, 5.0), Vector3(0, STREET_Y + 0.01, -4.75), Color(0.85, 0.82, 0.7), 0.0, false)  # alley stripe
	var lamp: Node3D = kit.node(self, Vector3(-1.5, STREET_Y, -4.75))  # a street lamp down in the alley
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


func _chai_stall(at: Vector3) -> void:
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
	kit.cylinder(stall, 0.12, 0.16, 0.25, Vector3(-0.5, 1.1, 0), Color(0.75, 0.75, 0.78))  # kettle
	kit.cylinder(stall, 0.03, 0.03, 0.18, Vector3(-0.33, 1.15, 0), Color(0.75, 0.75, 0.78)).rotation.z = -0.9
	for k: int in 3:  # little chai glasses
		kit.cylinder(stall, 0.045, 0.035, 0.1, Vector3(0.1 + k * 0.16, 1.03, 0.1), Color(0.85, 0.6, 0.35))
	kit.label(stall, "CHAI", Vector3(0, 2.45, 0.6), 64, PaperProps.MUSTARD)
	for x: float in [-0.5, 0.5]:  # stools
		kit.cylinder(stall, 0.18, 0.18, 0.4, Vector3(x, 0.2, 0.75), PaperProps.SLATE)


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


func _clothes_line(a: Vector3, b: Vector3) -> void:
	var top: float = 2.25
	for end: Vector3 in [a, b]:
		kit.cylinder(self, 0.04, 0.05, top + 0.1, end + Vector3(0, (top + 0.1) * 0.5, 0), PaperProps.DARK_BROWN)
	kit.rod(self, a + Vector3.UP * top, b + Vector3.UP * top, 0.012, Color(0.9, 0.88, 0.8))
	var colors: Array[Color] = [PaperProps.RED, PaperProps.MUSTARD, PaperProps.SLATE, PaperProps.TERRACOTTA, PaperProps.OLIVE]
	var count: int = 5
	for k: int in count:
		var hook: Vector3 = a.lerp(b, (k + 0.6) / (count + 0.2)) + Vector3.UP * (top - 0.02)
		var cloth: Node3D = kit.node(self, hook)
		var long: bool = k % 3 == 1  # a dupatta / saree strip, or a shirt
		var size: Vector3 = Vector3(0.35, 0.9, 0.025) if long else Vector3(0.45, 0.5, 0.03)
		kit.box(cloth, size, Vector3(0, -size.y * 0.5, 0), colors[k % colors.size()])
		if not long:
			kit.box(cloth, Vector3(0.7, 0.14, 0.03), Vector3(0, -0.07, 0), colors[k % colors.size()])  # sleeves
		_swingers.append([cloth, "x", 0.12, 1.3 + k * 0.17, k * 1.3])


func _potted_plant(at: Vector3) -> void:
	var pot: Node3D = kit.node(self, at)
	kit.cylinder(pot, 0.25, 0.18, 0.36, Vector3(0, 0.18, 0), PaperProps.TERRACOTTA)
	kit.cylinder(pot, 0.27, 0.27, 0.05, Vector3(0, 0.37, 0), PaperProps.TERRACOTTA.darkened(0.1), 0.0, false)
	for k: int in 4:  # tulsi leaves
		var a: float = k * TAU / 4.0
		kit.sphere(pot, 0.14, Vector3(cos(a) * 0.1, 0.55 + (k % 2) * 0.1, sin(a) * 0.1), PaperProps.LEAF if k % 2 == 0 else PaperProps.LEAF_DARK)


func _temple_bell(at: Vector3) -> void:
	var arch: Node3D = kit.node(self, at)
	for x: float in [-0.55, 0.55]:
		kit.box(arch, Vector3(0.12, 2.3, 0.12), Vector3(x, 1.15, 0), PaperProps.TERRACOTTA)
	kit.box(arch, Vector3(1.4, 0.16, 0.2), Vector3(0, 2.35, 0), PaperProps.MUSTARD)
	for k: int in 9:  # marigold garland
		var t: float = k / 8.0
		kit.sphere(arch, 0.055, Vector3(-0.5 + t, 2.2 - sin(t * PI) * 0.18, 0.11), Color(1.0, 0.55, 0.1) if k % 2 == 0 else PaperProps.MUSTARD, 0.0, false)
	var bell: Node3D = kit.node(arch, Vector3(0, 2.27, 0))
	kit.rod(bell, Vector3.ZERO, Vector3(0, -0.45, 0), 0.015, PaperProps.DARK_BROWN)
	kit.cylinder(bell, 0.05, 0.2, 0.3, Vector3(0, -0.6, 0), Color(0.95, 0.72, 0.28), 0.3)
	kit.sphere(bell, 0.05, Vector3(0, -0.78, 0), Color(0.6, 0.45, 0.2))
	_swingers.append([bell, "z", 0.18, 1.6, 0.0])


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
	var spots: Array[Vector3] = [Vector3(-12, 12, -5), Vector3(10, 14, -15), Vector3(-6, 16, -25), Vector3(15, 11, 5), Vector3(2, 18, -34), Vector3(-15, 13, 10)]
	var colors: Array[Color] = [PaperProps.RED, PaperProps.MUSTARD, PaperProps.SLATE, PaperProps.TERRACOTTA, Color(0.55, 0.3, 0.8), PaperProps.OLIVE]
	var kite: Node3D = kit.node(self, spots[k], randf_range(-0.6, 0.6))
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
	flies.emission_box_extents = Vector3(9, 1.6, 16)
	flies.position = Vector3(0, 1.8, -4)
	flies.direction = Vector3(0, 1, 0)
	flies.spread = 180.0
	flies.gravity = Vector3.ZERO
	flies.initial_velocity_min = 0.1
	flies.initial_velocity_max = 0.35
	flies.color_ramp = blink
	add_child(flies)
