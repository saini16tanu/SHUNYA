class_name FestivalProps
extends RefCounted
## Small builders shared by the Patang Utsav props (lamps, kites, neighbours, swing, kettle).

const KITE_COLORS: Array[Color] = [Color(0.92, 0.25, 0.3), Color(0.98, 0.72, 0.2), Color(0.3, 0.6, 0.95), Color(0.55, 0.3, 0.8)]


## A diamond paper kite with a tail, its centre at `at` under `parent`.
static func kite(kit: PaperProps, parent: Node3D, at: Vector3, color: Color) -> Node3D:
	var holder: Node3D = kit.node(parent, at)
	var body: MeshInstance3D = kit.box(holder, Vector3(0.9, 0.9, 0.04), Vector3.ZERO, color)
	body.rotation.z = PI / 4.0
	kit.rod(holder, Vector3(0, -0.64, 0), Vector3(0, 0.64, 0), 0.015, PaperProps.CREAM)
	for t: int in 3:
		kit.box(holder, Vector3(0.16, 0.07, 0.02), Vector3(sin(t) * 0.1, -0.8 - t * 0.24, 0), PaperProps.MUSTARD, 0.0, false)
	return holder
