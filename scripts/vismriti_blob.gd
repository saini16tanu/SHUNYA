class_name VismritiBlob
extends Area3D
## A Vismriti blob: a drifting lump of grey, faded paper with a hollow face. It floats back and
## forth along its patrol, makes nearby posters fade, and if it touches Ira (not while she is
## inside a poster: it cannot follow her there) it emits `touched_ira` - the level knocks her
## back and she drops a Yaad.

signal touched_ira(blob: VismritiBlob)

@export var patrol: PackedVector3Array = PackedVector3Array()  ## points relative to the start
@export var speed: float = 1.3

var _start: Vector3 = Vector3.ZERO
var _target: int = 0
var _time: float = 0.0
var _body: Node3D
var _kit: PaperProps = PaperProps.new()


func _ready() -> void:
	_start = position
	collision_mask = 1
	monitorable = false
	var shape: CollisionShape3D = CollisionShape3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.6
	shape.shape = ball
	shape.position = Vector3(0, 0.75, 0)
	add_child(shape)
	_body = _kit.node(self, Vector3(0, 0.75, 0))
	var grey: Color = Color(0.66, 0.64, 0.68)
	var lump: MeshInstance3D = _kit.sphere(_body, 0.6, Vector3.ZERO, grey)
	lump.scale = Vector3(1.0, 1.15, 0.75)
	(lump.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	(lump.material_override as StandardMaterial3D).albedo_color.a = 0.85
	for k: int in 5:  # torn, ragged bottom edge
		var a: float = k * TAU / 5.0
		var shred: MeshInstance3D = _kit.prism(_body, Vector3(0.25, 0.35, 0.08), Vector3(cos(a) * 0.38, -0.72, sin(a) * 0.28), grey.darkened(0.1))
		shred.rotation = Vector3(0, -a, PI)
	var hollow: Color = Color(0.12, 0.1, 0.14)
	for side: float in [-1.0, 1.0]:  # hollow face: empty eyes and an open mouth
		var eye: MeshInstance3D = _kit.sphere(_body, 0.11, Vector3(0.18 * side, 0.18, 0.4), hollow, 0.0, false)
		eye.scale = Vector3(0.8, 1.3, 0.4)
	var mouth: MeshInstance3D = _kit.sphere(_body, 0.1, Vector3(0, -0.12, 0.42), hollow, 0.0, false)
	mouth.scale = Vector3(1.3, 0.7, 0.4)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	_body.position.y = 0.75 + 0.12 * sin(_time * 2.2)
	_body.rotation.z = 0.12 * sin(_time * 1.7)
	if patrol.size() > 0:
		var goal: Vector3 = _start + patrol[_target]
		var to_goal: Vector3 = goal - position
		if to_goal.length() < 0.1:
			_target = (_target + 1) % patrol.size()
		else:
			position += to_goal.normalized() * minf(speed * delta, to_goal.length())
			_body.rotation.y = atan2(to_goal.x, to_goal.z)
	for poster: Node in get_tree().get_nodes_in_group("posters"):
		var p: Poster = poster as Poster
		if p != null and absf(p.global_position.x - global_position.x) < p.size.x * 0.5 + 3.0 and absf(p.global_position.z - global_position.z) < 6.0:
			p.stain(delta * 0.5)


func _on_body_entered(body: Node3D) -> void:
	var ira: Ira = body as Ira
	if ira != null and not ira.in_poster() and not ira.is_invulnerable():
		touched_ira.emit(self)
