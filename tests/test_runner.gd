extends Node3D
## SHUNYA's headless tests (no addons):
##     godot --headless --path . res://tests/test_runner.tscn
## Each test builds the little world it needs. The exit code is the number of failed checks.

const IRA_SCENE: PackedScene = preload("res://scenes/ira.tscn")
const CAMERA_SCENE: PackedScene = preload("res://scenes/camera_rig.tscn")
const CHHOTU_SCENE: PackedScene = preload("res://scenes/chhotu.tscn")
const HUD_SCENE: PackedScene = preload("res://scenes/hud.tscn")

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_teleport_stops_before_wall()
	await _test_teleport_cooldown()
	await _test_dimension_switch()
	await _test_camera_spring_arm()
	await _test_chhotu_spread()
	await _test_fps_toggle()
	print("%d checks, %d failed" % [_checks, _failures])
	print("ALL TESTS PASSED" if _failures == 0 else "TESTS FAILED")
	get_tree().quit(_failures)


# ---- tests ------------------------------------------------------------------------------------

func _test_teleport_stops_before_wall() -> void:
	print("- teleport never ends inside a wall")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))  # floor, top at y = 0
	_add_block(world, Vector3(6, 3, 1), Vector3(0, 1.5, -2))  # wall: z from -2.5 to -1.5
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	await _settle()
	ira.facing = Vector3.FORWARD  # toward the wall, 3 m teleport but the wall is 1.5 m away
	check(ira.try_teleport(), "she still moves, up to the wall")
	var z: float = ira.global_position.z
	check(z >= -1.5 + 0.25 - 0.001, "she stops before the wall face (z = %.3f)" % z)
	check(z <= -1.0, "she gets close to it (z = %.3f)" % z)
	check(not _overlaps_anything(ira), "her body touches nothing")
	ira.teleport_cooldown_left = 0.0
	ira.global_position = Vector3(0, 0, -1.22)  # nose to the wall
	await _settle()
	check(not ira.try_teleport(), "touching the wall: teleport does nothing")
	check(ira.is_teleport_ready(), "...and spends no cooldown")
	await _free(world)


func _test_teleport_cooldown() -> void:
	print("- cooldown blocks a second teleport")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var ira: Ira = _add_ira(world, Vector3(0, 0, 4))
	await _settle()
	check(ira.try_teleport(), "first teleport works")
	check(is_equal_approx(ira.global_position.z, 1.0), "...and goes 3 m forward (z = %.3f)" % ira.global_position.z)
	var after_first: Vector3 = ira.global_position
	check(not ira.try_teleport(), "a second teleport right away is blocked")
	check(ira.global_position.is_equal_approx(after_first), "...and she does not move")
	ira.tick_timers(0.5)
	check(not ira.try_teleport(), "still blocked after 0.5 s")
	ira.tick_timers(0.51)
	check(ira.try_teleport(), "works again after 1 s")
	await _free(world)


func _test_dimension_switch() -> void:
	print("- dimension switch 3D -> 2D -> 3D")
	DimensionManager.reset()
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	await _settle()
	check(DimensionManager.current == DimensionSystem.Dim.D3, "starts in 3D")
	check(DimensionManager.toggle_flat(), "C switches...")
	check(DimensionManager.current == DimensionSystem.Dim.D2, "...to 2D")
	check(DimensionManager.current_name() == "2D", "HUD name is 2D")
	check(ira.wish_direction(Vector2(0, 1)).is_zero_approx(), "in 2D forward/back does nothing")
	check(ira.wish_direction(Vector2(1, 0)).is_equal_approx(Vector3.RIGHT), "in 2D left/right still works")
	ira.velocity = Vector3(0, 0, -5)  # even a push along the locked axis is ignored
	for i: int in 20:
		ira.move_with_input(Vector2(0.7, 1.0), false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(absf(ira.global_position.z) < 0.001, "depth stays locked (z = %.4f)" % ira.global_position.z)
	check(ira.global_position.x > 0.05, "she moved sideways (x = %.3f)" % ira.global_position.x)
	check(not DimensionManager.set_dimension(DimensionSystem.Dim.D1), "1D is not playable yet")
	check(DimensionManager.toggle_flat(), "C again switches...")
	check(DimensionManager.current == DimensionSystem.Dim.D3, "...back to 3D")
	check(ira.wish_direction(Vector2(0, 1)).is_equal_approx(Vector3.FORWARD), "in 3D forward works again")
	await _free(world)


func _test_camera_spring_arm() -> void:
	print("- camera slides in front of a block behind Ira, then back out")
	DimensionManager.reset()
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var wall: PaperBlock = _add_block(world, Vector3(6, 4, 0.6), Vector3(0, 2, 3))  # front face z = 2.7
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	var rig: CameraRig = CAMERA_SCENE.instantiate() as CameraRig
	rig.target = ira
	world.add_child(rig)
	await _frames(10)
	var cam_z: float = rig.camera.global_position.z
	check(rig.arm_length < 2.7, "the arm gets short (%.2f m)" % rig.arm_length)
	check(cam_z < 2.7 - 0.1, "the camera stays in front of the block (z = %.2f)" % cam_z)
	wall.free()
	await _frames(5)
	check(rig.arm_length < rig.distance - 0.5, "it does not jump straight back (%.2f m)" % rig.arm_length)
	await _frames(150)
	check(rig.arm_length > rig.distance - 0.05, "...but glides back to full distance (%.2f m)" % rig.arm_length)
	await _free(world)


func _test_chhotu_spread() -> void:
	print("- Chhotu's spheres don't hide each other, from behind or from the side")
	var world: Node3D = _new_world()
	_add_block(world, Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var ira: Ira = _add_ira(world, Vector3.ZERO)
	ira.facing = Vector3.FORWARD
	var chhotu: Chhotu = CHHOTU_SCENE.instantiate() as Chhotu
	chhotu.ira = ira
	world.add_child(chhotu)
	var worst_back: float = INF
	var worst_side: float = INF
	for frame: int in 120:  # watch a couple of wiggles
		await get_tree().process_frame
		if frame < 40:
			continue  # let him settle into place first
		var spheres: Array[Vector4] = chhotu.segment_spheres()
		for i: int in range(1, spheres.size()):
			var a: Vector4 = spheres[i - 1]
			var b: Vector4 = spheres[i]
			var gap: Vector3 = Vector3(b.x - a.x, b.y - a.y, b.z - a.z)
			var bigger: float = maxf(a.w, b.w)
			# Distance on screen, in units of the bigger sphere's radius. Above 1 = both centres show.
			worst_back = minf(worst_back, Vector2(gap.x, gap.y).length() / bigger)  # looking along -Z
			worst_side = minf(worst_side, Vector2(gap.z, gap.y).length() / bigger)  # looking along X
	check(worst_back > 1.0, "from behind every sphere shows (worst %.2f)" % worst_back)
	check(worst_side > 1.0, "from the side every sphere shows (worst %.2f)" % worst_side)
	await _free(world)


func _test_fps_toggle() -> void:
	print("- F3 toggles the FPS counter")
	var hud: Hud = HUD_SCENE.instantiate() as Hud
	add_child(hud)
	check(not hud.is_fps_visible(), "hidden at start")
	var press: InputEventAction = InputEventAction.new()
	press.action = "toggle_fps"
	press.pressed = true
	hud._unhandled_input(press)
	check(hud.is_fps_visible(), "shown after F3")
	hud.toggle_fps()
	check(not hud.is_fps_visible(), "hidden again")
	hud.queue_free()
	await _settle()


# ---- helpers ----------------------------------------------------------------------------------

func check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("    ok    ", what)
	else:
		_failures += 1
		print("    FAIL  ", what)


func _new_world() -> Node3D:
	var world: Node3D = Node3D.new()
	add_child(world)
	return world


func _add_block(world: Node3D, size: Vector3, at: Vector3) -> PaperBlock:
	var block: PaperBlock = PaperBlock.new()
	block.size = size
	block.position = at
	world.add_child(block)
	return block


## Ira with her own physics turned off: the tests move her by calling her functions.
func _add_ira(world: Node3D, at: Vector3) -> Ira:
	var ira: Ira = IRA_SCENE.instantiate() as Ira
	ira.position = at
	world.add_child(ira)
	ira.set_physics_process(false)
	return ira


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
		await get_tree().process_frame


## New bodies join the physics world on the next physics step.
func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _free(world: Node3D) -> void:
	world.queue_free()
	await _settle()


func _overlaps_anything(ira: Ira) -> bool:
	var shape_node: CollisionShape3D = ira.get_node("Shape") as CollisionShape3D
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape_node.shape
	query.transform = shape_node.global_transform
	query.exclude = [ira.get_rid()]
	return not ira.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
