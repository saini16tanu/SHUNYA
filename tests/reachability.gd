class_name Reachability
extends RefCounted
## Can Ira reach every goal of a level with the tools she has at that moment? An analytic check
## against the real level geometry (no keyboard, fast enough for every test run).
##
## Every box collider on the world layer (and the painted ledges of posters) becomes a SURFACE:
## the top face of the box. Edges between surfaces use Ira's real numbers (scripts/ira.gd):
##   walk     - touching, same height
##   jump     - her jump arc (8 m/s up, 20 m/s^2 gravity, 5 m/s run): where the arc comes back
##              down to the other top, and the top no higher than her jump
##   long     - the long-jump arc (11 m/s forward, 6.6 m/s up)
##   grab     - ledge grab: a top within LEDGE_REACH of her feet while she is at the wall
##   teleport - Tez-Keeda: up to teleport_distance sideways (also from the top of a jump), never
##              through a wall that blocks teleports (a physics ray checks the line)
##   2D       - Aayam Chakra: for each of the 4 side views, a block inside the 2D slice of the one
##              she stands on counts as if it were next to her; jumps use the side-on distance
##   poster   - Poster Walk: from a roof in front of a poster, into it (dropping onto a painted
##              ledge), ledge to ledge, and out again (popping 1.6 m out in front, falling)
## A GOAL point is reachable when it is within her body + jump (+ pickup radius) above a reachable
## surface (or up to 1 m past its edge: touched mid-jump), in 3D or inside a 2D slice. Optimistic on purpose in small ways (it does not check
## every block that might be in the way of a jump); the playthrough test covers the real thing.

const SPEED: float = 5.0
const JUMP_UP: float = 8.0
const GRAVITY: float = 20.0
const LONG_SPEED: float = 11.0
const LONG_UP: float = 6.6
const RADIUS: float = 0.25
const BODY: float = 1.3
const TELEPORT: float = 3.0

var abilities: Dictionary = {"jump": true, "long": false, "grab": true, "teleport": false, "flat": false, "poster": false}
var teleport_block_mask: int = 1
var surfaces: Array[Dictionary] = []  ## {x0, x1, z0, z1, top, poster (Poster or null), name}
var reached: Dictionary = {}  ## surface index -> how it was reached ("start", "jump from 3", ...)

var _space: PhysicsDirectSpaceState3D


func _init(level: Node3D, with: Dictionary = {}) -> void:
	for key: String in with:
		abilities[key] = with[key]
	_space = level.get_world_3d().direct_space_state
	_collect(level)


static func apex(up: float) -> float:
	return up * up / (2.0 * GRAVITY)


## Horizontal distance flown (at `speed`, starting `up`) until the arc comes down to height `dh`
## (relative to the take-off). -1 when the arc never gets that high.
static func reach_at(dh: float, speed: float, up: float) -> float:
	var disc: float = up * up - 2.0 * GRAVITY * dh
	if disc < 0.0:
		return -1.0
	return speed * (up + sqrt(disc)) / GRAVITY


func _collect(node: Node) -> void:
	var body: CollisionObject3D = node as CollisionObject3D
	if body != null and not body is Area3D and not body is CharacterBody3D and body.collision_layer & (1 | Poster.POSTER_LAYER):
		var poster: Poster = null
		if body.collision_layer & Poster.POSTER_LAYER and not body.collision_layer & 1:
			var up: Node = body.get_parent()
			while up != null and not up is Poster:
				up = up.get_parent()
			poster = up as Poster
		for child: Node in body.get_children():
			var holder: CollisionShape3D = child as CollisionShape3D
			if holder == null or holder.disabled or not holder.shape is BoxShape3D:
				continue
			var half: Vector3 = (holder.shape as BoxShape3D).size * 0.5
			var xf: Transform3D = holder.global_transform
			var lo: Vector3 = Vector3.INF
			var hi: Vector3 = -Vector3.INF
			for corner: int in 8:
				var c: Vector3 = Vector3(half.x * (1 if corner & 1 else -1), half.y * (1 if corner & 2 else -1), half.z * (1 if corner & 4 else -1))
				var p: Vector3 = xf * c
				lo = lo.min(p)
				hi = hi.max(p)
			surfaces.append({"x0": lo.x, "x1": hi.x, "z0": lo.z, "z1": hi.z, "top": hi.y, "bottom": lo.y, "poster": poster, "name": str(body.name)})
	for child: Node in node.get_children():
		_collect(child)


## The surface Ira stands on at `feet` (highest top under her), or -1.
func surface_under(feet: Vector3) -> int:
	var best: int = -1
	for i: int in surfaces.size():
		var s: Dictionary = surfaces[i]
		if s["poster"] != null:
			continue
		if feet.x >= s["x0"] - 0.05 and feet.x <= s["x1"] + 0.05 and feet.z >= s["z0"] - 0.05 and feet.z <= s["z1"] + 0.05 and feet.y >= s["top"] - 0.3:
			if best < 0 or s["top"] > surfaces[best]["top"]:
				best = i
	return best


## Flood-fills every surface reachable from the one under `start`. Returns how many.
func explore(start: Vector3) -> int:
	reached.clear()
	var first: int = surface_under(start)
	if first < 0:
		return 0
	reached[first] = "start"
	var queue: Array[int] = [first]
	while not queue.is_empty():
		var a: int = queue.pop_front()
		for b: int in surfaces.size():
			if reached.has(b):
				continue
			var how: String = _edge(a, b)
			if not how.is_empty():
				reached[b] = "%s from %s" % [how, surfaces[a]["name"]]
				queue.append(b)
	return reached.size()


func is_reached(name: String) -> bool:
	for i: int in reached:
		if surfaces[i]["name"] == name:
			return true
	return false


## Can she touch `point` (a pickup or goal with this radius) from some reached surface?
func can_reach_point(point: Vector3, radius: float = 0.5) -> bool:
	var high: float = apex(JUMP_UP) + BODY + radius - 0.15
	for i: int in reached:
		var s: Dictionary = surfaces[i]
		var dy: float = point.y - float(s["top"])
		if dy < -radius - 0.5 or dy > high:
			continue
		var m: float = RADIUS + radius + (1.0 if dy > 0.0 else 0.0)  # touched mid-jump, past the edge
		var in_x: bool = point.x >= float(s["x0"]) - m and point.x <= float(s["x1"]) + m
		var in_z: bool = point.z >= float(s["z0"]) - m and point.z <= float(s["z1"]) + m
		if in_x and in_z:
			return true
		if abilities["flat"] and s["poster"] == null:  # in 2D her body fills the whole slice
			if in_x and _slice_has(s, "z", point.z, point.z):
				return true
			if in_z and _slice_has(s, "x", point.x, point.x):
				return true
	return false


## A readable line about what was reached (for a failing test).
func summary() -> String:
	var names: Array[String] = []
	for i: int in reached:
		names.append("%s(%.1f)" % [surfaces[i]["name"], surfaces[i]["top"]])
	return ", ".join(names)


# ---- edges ------------------------------------------------------------------------------------

func _edge(a: int, b: int) -> String:
	var sa: Dictionary = surfaces[a]
	var sb: Dictionary = surfaces[b]
	var pa: Poster = sa["poster"]
	var pb: Poster = sb["poster"]
	var dh: float = float(sb["top"]) - float(sa["top"])
	if pa == null and pb == null:
		var gap: float = _gap(sa, sb)
		if gap <= 0.05 and absf(dh) <= 0.05:
			return "walk"
		var arc: String = _arc(gap, dh)
		if not arc.is_empty():
			return arc
		if abilities["teleport"] and _teleport_ok(sa, sb, gap, dh):
			return "teleport"
		if abilities["flat"]:
			for axis: String in ["x", "z"]:  # depth axis of the side view
				var lateral: String = "z" if axis == "x" else "x"
				if _slice_has(sa, axis, float(sb[axis + "0"]), float(sb[axis + "1"])):
					var side_gap: float = maxf(0.0, maxf(float(sa[lateral + "0"]), float(sb[lateral + "0"])) - minf(float(sa[lateral + "1"]), float(sb[lateral + "1"])))
					if (side_gap <= 0.05 and absf(dh) <= 0.05) or not _arc(side_gap, dh).is_empty():
						return "2D(%s)" % axis
		return ""
	if not abilities["poster"]:
		return ""
	if pa == null and pb != null:  # step into the poster in front of her, drop onto a ledge
		if not _in_front_of(sa, pb) or dh > 0.05:
			return ""
		var drop: float = SPEED * sqrt(2.0 * maxf(-dh, 0.0) / GRAVITY) + 0.3
		var lateral_gap: float = maxf(0.0, maxf(float(sa["x0"]), float(sb["x0"])) - minf(float(sa["x1"]), float(sb["x1"])))
		return "poster in" if lateral_gap <= drop else ""
	if pa != null and pb == pa:  # ledge to ledge inside the poster (side-on)
		var side: float = maxf(0.0, maxf(float(sa["x0"]), float(sb["x0"])) - minf(float(sa["x1"]), float(sb["x1"])))
		return "poster " + _arc(side, dh) if not _arc(side, dh).is_empty() or (side <= 0.05 and absf(dh) <= 0.05) else ""
	if pa != null and pb == null:  # pop out in front and fall
		var out_z: float = pa.surface_z() + Ira.POSTER_EXIT_OUT
		var overlap_x: bool = float(sb["x1"]) >= float(sa["x0"]) - 0.2 and float(sb["x0"]) <= float(sa["x1"]) + 0.2
		if overlap_x and out_z >= float(sb["z0"]) - 0.2 and out_z <= float(sb["z1"]) + 0.2 and dh <= 0.05:
			return "poster out"
	return ""


## Jump, long jump or ledge grab across a horizontal gap to a top dh higher.
func _arc(gap: float, dh: float) -> String:
	var land: float = reach_at(dh, SPEED, JUMP_UP)
	if dh <= apex(JUMP_UP) - 0.1 and land >= gap + RADIUS:
		return "jump"
	if abilities["long"]:
		var far: float = reach_at(dh, LONG_SPEED, LONG_UP)
		if dh <= apex(LONG_UP) - 0.1 and far >= gap + RADIUS:
			return "long jump"
	if abilities["grab"] and dh <= apex(JUMP_UP) + Ira.LEDGE_REACH - 0.05:
		var at_wall: float = reach_at(dh - Ira.LEDGE_REACH, SPEED, JUMP_UP)
		if at_wall >= gap - RADIUS - 0.15:
			return "ledge grab"
	return ""


func _gap(sa: Dictionary, sb: Dictionary) -> float:
	var dx: float = maxf(0.0, maxf(float(sa["x0"]), float(sb["x0"])) - minf(float(sa["x1"]), float(sb["x1"])))
	var dz: float = maxf(0.0, maxf(float(sa["z0"]), float(sb["z0"])) - minf(float(sa["z1"]), float(sb["z1"])))
	return sqrt(dx * dx + dz * dz)


## Tez-Keeda from the ground (to a top no higher) or from the top of a jump, with a clear line.
func _teleport_ok(sa: Dictionary, sb: Dictionary, gap: float, dh: float) -> bool:
	var from_ground: bool = dh <= 0.05 and gap <= TELEPORT - RADIUS
	var from_jump: bool = dh <= apex(JUMP_UP) - 0.2 and gap <= TELEPORT + 1.0
	if not from_ground and not from_jump:
		return false
	var a: Vector3 = _nearest(sa, sb)
	var b: Vector3 = _nearest(sb, sa)
	var height: float = maxf(float(sa["top"]), float(sb["top"])) + (0.8 if from_ground else 1.4)
	a.y = height
	b.y = height
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, b, teleport_block_mask)
	return _space.intersect_ray(ray).is_empty()


func _nearest(s: Dictionary, other: Dictionary) -> Vector3:
	var cx: float = (float(other["x0"]) + float(other["x1"])) * 0.5
	var cz: float = (float(other["z0"]) + float(other["z1"])) * 0.5
	return Vector3(clampf(cx, float(s["x0"]), float(s["x1"])), float(s["top"]), clampf(cz, float(s["z0"]), float(s["z1"])))


## Does the 2D slice of a side view (depth along `axis`), with Ira standing anywhere on `s`, reach
## the depth range lo..hi? Looking either way along the axis.
func _slice_has(s: Dictionary, axis: String, lo: float, hi: float) -> bool:
	var a0: float = float(s[axis + "0"])
	var a1: float = float(s[axis + "1"])
	var near: float = DimensionSystem.FLAT_FRONT
	var far: float = DimensionSystem.FLAT_BEHIND
	var reach: float = maxf(near, far)
	return hi >= a0 - reach and lo <= a1 + reach


func _in_front_of(s: Dictionary, poster: Poster) -> bool:
	var half: float = poster.size.x * 0.5
	var px: float = poster.global_position.x
	var pz: float = poster.surface_z()
	var py: float = poster.global_position.y
	var x_ok: bool = float(s["x1"]) >= px - half and float(s["x0"]) <= px + half
	var z_ok: bool = float(s["z1"]) >= pz and float(s["z0"]) <= pz + 9.0
	var y_ok: bool = float(s["top"]) >= py - 0.5 and float(s["top"]) <= py + poster.size.y + 1.0
	return x_ok and z_ok and y_ok
