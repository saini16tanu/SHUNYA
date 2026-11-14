class_name SurangPortals
extends Node3D
## Surang-Keeda, the MEDIUM worm (Quest 3): two linked portals. Q places portal A, E portal B, on
## glowing purple-bordered PortalPanels only (aim with the camera). With both open, whatever enters
## one comes out of the other, pushed out along its face: Ira, crates (PaperCrate) and Vismriti
## blobs (which then fall). Each thing waits a moment before it can go through again.

const SIZE: Vector2 = Vector2(1.3, 2.1)
const SHADER: Shader = preload("res://art/wormhole.gdshader")
const COLORS: Array[Array] = [[Color(0.02, 0.1, 0.25), Color(0.4, 0.85, 1.0)], [Color(0.22, 0.02, 0.2), Color(1.0, 0.5, 0.85)]]
const REACH: float = 30.0
const COOLDOWN_MS: int = 600
const OUT_SPEED: float = 3.0  ## Ira comes out walking
const CRATE_OUT_SPEED: float = 0.8  ## a crate just drops out (onto what is below the portal)

var _portals: Array[Node3D] = [null, null]
var _cooldown: Dictionary = {}  ## object instance id -> Time.get_ticks_msec() when it may go again
var _kit: PaperProps = PaperProps.new()


func is_open(slot: int) -> bool:
	return _portals[slot] != null


func portal(slot: int) -> Node3D:
	return _portals[slot]


## Aims from `from` along `direction`; if it hits a PortalPanel, opens portal `slot` (0 = A, 1 = B)
## there. False (and a "nope") when nothing portal-able is in sight.
func place(slot: int, from: Vector3, direction: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + direction.normalized() * REACH, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	var panel: PortalPanel = (hit.get("collider") as Node) as PortalPanel if not hit.is_empty() else null
	if panel == null:
		Sound.play("nope")
		return false
	return place_on(slot, panel, hit["normal"] as Vector3)


## Opens portal `slot` on the face of `panel` that `normal` points out of.
func place_on(slot: int, panel: PortalPanel, normal: Vector3) -> bool:
	var spot: Transform3D = panel.portal_spot(normal)
	var other: Node3D = _portals[1 - slot]
	if other != null and other.global_position.distance_to(spot.origin) < 0.5:
		Sound.play("nope")
		return false  # both portals on the same face: no
	if _portals[slot] == null:
		_portals[slot] = _make_portal(slot)
	_portals[slot].global_transform = spot
	Sound.play("portal", 1.0 if slot == 0 else 1.2)
	return true


## Where something leaving portal `slot` appears (its centre), and the way out.
func exit_point(slot: int) -> Vector3:
	var p: Node3D = _portals[slot]
	return p.global_position + p.global_basis.z * 0.75


func exit_normal(slot: int) -> Vector3:
	return _portals[slot].global_basis.z.normalized()


func _make_portal(slot: int) -> Node3D:
	var holder: Node3D = Node3D.new()
	holder.name = "PortalA" if slot == 0 else "PortalB"
	add_child(holder)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("deep", COLORS[slot][0])
	material.set_shader_parameter("bright", COLORS[slot][1])
	material.set_shader_parameter("spin_speed", 3.0 if slot == 0 else -3.0)
	material.set_shader_parameter("open_amount", 1.0)
	var quad: MeshInstance3D = MeshInstance3D.new()
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = SIZE
	quad.mesh = mesh
	quad.material_override = material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(quad)
	_kit.label(holder, "A" if slot == 0 else "B", Vector3(0, SIZE.y * 0.5 + 0.25, 0.02), 60, COLORS[slot][1], true)
	var area: Area3D = Area3D.new()
	area.collision_mask = 1
	area.monitorable = false
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(SIZE.x - 0.1, SIZE.y - 0.1, 0.9)
	shape.shape = box
	shape.position = Vector3(0, 0, 0.45)
	area.add_child(shape)
	holder.add_child(area)
	area.body_entered.connect(_on_entered.bind(slot))
	area.area_entered.connect(_on_entered.bind(slot))
	return holder


func _on_entered(thing: Node3D, slot: int) -> void:
	if _portals[1 - slot] == null:
		return
	carry(thing, slot)


## Sends `thing` from portal `slot` out of the other one. True when it went through.
func carry(thing: Node3D, slot: int) -> bool:
	var out: int = 1 - slot
	if _portals[out] == null or _portals[slot] == null:
		return false
	var id: int = thing.get_instance_id()
	if Time.get_ticks_msec() < int(_cooldown.get(id, 0)):
		return false
	var at: Vector3 = exit_point(out)
	var normal: Vector3 = exit_normal(out)
	if thing is Ira:
		var ira: Ira = thing as Ira
		if ira.in_poster():
			return false
		ira.global_position = at + Vector3.DOWN * 0.9
		ira.velocity = normal * OUT_SPEED
		ira.facing = Vector3(normal.x, 0.0, normal.z).normalized() if absf(normal.y) < 0.9 else ira.facing
	elif thing is PaperCrate:
		(thing as PaperCrate).teleport_to(at, normal * CRATE_OUT_SPEED)
	elif thing is VismritiBlob:
		var blob: VismritiBlob = thing as VismritiBlob
		if not blob.is_dangerous() or blob.is_falling():
			return false
		blob.portal_to(at + normal * 0.2 + Vector3.DOWN * 0.75)
	else:
		return false
	_cooldown[id] = Time.get_ticks_msec() + COOLDOWN_MS
	Sound.play("portal", 0.9)
	return true
