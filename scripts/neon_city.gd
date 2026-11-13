class_name NeonCity
extends Node3D
## Chamak Nagar dressed as a neon night city of giant paper posters and billboards, built in code
## from cheap shapes: glowing (emissive) colours, Label3D text, no extra lights. Buildings under the
## rooftops with neon edges and windows, a skyline of towers with "IRA - CHAMPION" billboards,
## paper fan cutouts holding signs (with blank faces - lots of fans, nobody really there), car
## lights streaming far below, and stars. Visual only, except trees/buildings block the camera.

const NEON: Array[Color] = [Color(1.0, 0.3, 0.75), Color(0.25, 0.9, 1.0), Color(1.0, 0.8, 0.25), Color(0.6, 0.4, 1.0)]
const STREET_Y: float = -20.0
const SIGNS: Array[String] = ["IRA - CHAMPION", "#1 IRA", "GG IRA!", "LEVEL UP", "CHAMAK", "IRA 4EVER", "WORLD CHAMP"]

var kit: PaperProps = PaperProps.new()
var _cars: Array[Array] = []  ## [node, speed, length]
var _signs: Array[Node3D] = []
var _time: float = 0.0
var _camera_blockers: StaticBody3D


func _ready() -> void:
	_camera_blockers = StaticBody3D.new()
	_camera_blockers.collision_layer = Neighbourhood.CAMERA_ONLY_LAYER
	_camera_blockers.collision_mask = 0
	add_child(_camera_blockers)
	var level: Node3D = get_parent() as Node3D
	var k: int = 0
	for roof_name: String in ["Roof0", "Roof1", "Roof2", "Tower"]:
		var roof: PaperBlock = level.get_node_or_null(roof_name) as PaperBlock
		if roof != null:
			_tower_under(roof, k)
			k += 1
	_skyline()
	_fans(level)
	_cars_below()
	_stars()


func _process(delta: float) -> void:
	_time += delta
	for car: Array in _cars:
		var node: Node3D = car[0]
		node.position.x += float(car[1]) * delta
		if node.position.x > 90.0:
			node.position.x -= 130.0
		elif node.position.x < -40.0:
			node.position.x += 130.0
	for i: int in _signs.size():  # billboards flicker gently, like old neon
		_signs[i].visible = fmod(_time * (0.7 + i * 0.13), 7.0) > 0.12


## A building from the street up to a rooftop, with neon edges and rows of windows.
func _tower_under(roof: PaperBlock, index: int) -> void:
	var s: Vector3 = roof.size
	var top: float = roof.position.y - s.y * 0.5
	var h: float = top - STREET_Y
	if h <= 0.5:
		return
	var at: Vector3 = Vector3(roof.position.x, STREET_Y + h * 0.5, roof.position.z)
	var building: Node3D = kit.node(self, at)
	kit.box(building, Vector3(s.x - 0.1, h, s.z - 0.1), Vector3.ZERO, Color(0.14, 0.11, 0.2), 0.0, true)
	var neon: Color = NEON[index % NEON.size()]
	for side: float in [-1.0, 1.0]:  # neon edges
		kit.box(building, Vector3(0.12, h, 0.12), Vector3(side * s.x * 0.5, 0, s.z * 0.5), neon, 2.5, false)
	kit.box(building, Vector3(s.x, 0.15, 0.12), Vector3(0, h * 0.5 - 0.3, s.z * 0.5), neon, 2.5, false)
	for row: int in int(h / 2.5):
		for col: int in int(s.x / 2.2):
			if (row * 7 + col * 3 + index) % 4 != 0:
				var window: Vector3 = Vector3(-s.x * 0.5 + 1.1 + col * 2.2, h * 0.5 - 1.8 - row * 2.5, s.z * 0.5 + 0.03)
				kit.box(building, Vector3(1.0, 1.1, 0.05), window, NEON[(row + col) % NEON.size()].lerp(Color(1, 0.9, 0.7), 0.6), 1.3, false)
	_block_camera(at, Vector3(s.x, h, s.z))


func _skyline() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for k: int in 22:
		var x: float = -30.0 + k * 6.5 + rng.randf_range(-1.5, 1.5)
		var depth: float = rng.randf_range(-34.0, -18.0) if k % 3 != 0 else rng.randf_range(22.0, 34.0)
		var w: float = rng.randf_range(5.0, 9.0)
		var h: float = rng.randf_range(25.0, 50.0)
		var tower: Node3D = kit.node(self, Vector3(x, STREET_Y + h * 0.5, depth))
		kit.box(tower, Vector3(w, h, 5.0), Vector3.ZERO, Color(0.1, 0.08, 0.16), 0.0, false)
		var neon: Color = NEON[k % NEON.size()]
		kit.box(tower, Vector3(0.15, h, 0.15), Vector3(w * 0.5, 0, 2.55 * signf(-depth)), neon, 2.2, false)
		for row: int in int(h / 4.0):
			if rng.randf() < 0.6:
				kit.box(tower, Vector3(w * 0.7, 0.3, 0.05), Vector3(0, h * 0.5 - 2.0 - row * 4.0, 2.55 * signf(-depth)), neon.lerp(Color.WHITE, 0.3), 1.0, false)
		if k % 2 == 0:  # a giant billboard of Champion Ira on the tower
			_billboard(tower, Vector3(0, h * 0.5 - rng.randf_range(6.0, 14.0), 2.7 * signf(-depth)), SIGNS[k % SIGNS.size()], neon, signf(-depth))


## A big glowing billboard: a paper portrait of Champion Ira (gold crown, black hair) and a slogan.
func _billboard(parent: Node3D, at: Vector3, text: String, neon: Color, facing: float) -> void:
	var board: Node3D = kit.node(parent, at, 0.0 if facing > 0.0 else PI)
	kit.box(board, Vector3(8.0, 4.5, 0.15), Vector3.ZERO, Color(0.08, 0.06, 0.12), 0.0, false)
	for side: float in [-1.0, 1.0]:
		kit.box(board, Vector3(8.2, 0.15, 0.2), Vector3(0, side * 2.3, 0), neon, 2.5, false)
	var face: MeshInstance3D = kit.cylinder(board, 1.2, 1.2, 0.05, Vector3(-2.4, -0.2, 0.1), Color(0.98, 0.86, 0.78), 0.8, false, 24)
	face.rotation.x = PI / 2.0
	var hair: MeshInstance3D = kit.cylinder(board, 1.35, 1.35, 0.04, Vector3(-2.4, 0.1, 0.08), Color(0.08, 0.06, 0.07), 0.2, false, 24)
	hair.rotation.x = PI / 2.0
	for side: float in [-1.0, 1.0]:  # her two space buns
		kit.cylinder(board, 0.55, 0.55, 0.04, Vector3(-2.4 + 1.0 * side, 1.25, 0.08), Color(0.08, 0.06, 0.07), 0.2, false, 16).rotation.x = PI / 2.0
	for k: int in 3:  # gold crown points
		var point: MeshInstance3D = kit.prism(board, Vector3(0.5, 0.6, 0.05), Vector3(-3.0 + k * 0.6, 1.5, 0.12), Color(1.0, 0.8, 0.3), 1.8, false)
		point.rotation.z = 0.0
	var words: Label3D = kit.label(board, text, Vector3(1.4, 0.0, 0.12), 150, neon.lerp(Color.WHITE, 0.4), true)
	words.pixel_size = 0.012
	words.outline_size = 16
	_signs.append(words)


## Paper fan cutouts holding signs for Ira, with blank faces: so many fans, nobody really there.
func _fans(level: Node3D) -> void:
	var spots: Array[Vector3] = [Vector3(-4, 0, 5), Vector3(-1.5, 0, 5.4), Vector3(8.5, 0, 4.8), Vector3(27, 0, 5.2), Vector3(34.5, 0, 5.2), Vector3(45, 8, 5.2), Vector3(52.5, 8, 5.4)]
	var texts: Array[String] = ["IRA!!", "<3 IRA", "#1", "GG", "IRA!", "CHAMP", "<3"]
	for k: int in spots.size():
		var fan: Node3D = kit.node(self, spots[k], PI)
		var color: Color = Color(0.55, 0.5, 0.62).lerp(NEON[k % NEON.size()], 0.25)
		kit.box(fan, Vector3(0.5, 0.8, 0.04), Vector3(0, 0.55, 0), color)  # flat paper body
		kit.cylinder(fan, 0.2, 0.2, 0.04, Vector3(0, 1.15, 0), Color(0.82, 0.8, 0.85)).rotation.x = PI / 2.0  # blank face
		kit.box(fan, Vector3(0.08, 0.6, 0.04), Vector3(0.35, 1.1, 0), color)  # raised arm
		var sign_board: MeshInstance3D = kit.box(fan, Vector3(0.7, 0.4, 0.03), Vector3(0.35, 1.55, -0.02), Color(0.98, 0.95, 0.85))
		kit.label(sign_board, texts[k], Vector3(0, 0, -0.03), 40, NEON[k % NEON.size()]).rotation.y = PI
	if level == null:
		return


## Car lights far below, streaming along the street in both directions.
func _cars_below() -> void:
	for k: int in 14:
		var lane: float = -8.0 + (k % 4) * 5.0
		var car: Node3D = kit.node(self, Vector3(-40.0 + k * 9.3, STREET_Y + 0.4, lane))
		var going_right: bool = k % 4 < 2
		var color: Color = Color(1.0, 0.9, 0.6) if going_right else Color(1.0, 0.25, 0.3)
		kit.box(car, Vector3(1.6, 0.25, 0.3), Vector3.ZERO, color, 3.0, false)
		_cars.append([car, 9.0 if going_right else -9.0, 1.6])
	kit.box(self, Vector3(160, 0.2, 60), Vector3(20, STREET_Y - 0.1, 0), Color(0.08, 0.06, 0.12), 0.0, false)


func _stars() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for k: int in 60:
		var spot: Vector3 = Vector3(rng.randf_range(-40, 100), rng.randf_range(30, 60), rng.randf_range(-60, -40))
		kit.box(self, Vector3(0.25, 0.25, 0.25), spot, Color(1, 0.95, 0.85), 2.0, false)


func _block_camera(at: Vector3, size: Vector3) -> void:
	var holder: CollisionShape3D = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = size
	holder.shape = box_shape
	holder.position = at
	_camera_blockers.add_child(holder)
