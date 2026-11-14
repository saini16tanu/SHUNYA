class_name PortalPanel
extends PaperBlock
## A wall panel with a glowing purple border: the only surfaces where Surang-Keeda can open a
## portal (Q = portal A, E = portal B). A portal always opens in the middle of the face you aimed
## at, so it is easy to place. Faces are the panel's thin sides (local +Z and -Z).

var _kit: PaperProps = PaperProps.new()


func _ready() -> void:
	super._ready()
	add_to_group("portal_surfaces")
	paper_color = Color(0.86, 0.8, 0.95)
	var glow: Color = Color(0.66, 0.4, 1.0)
	for face: float in [-1.0, 1.0]:
		var z: float = (size.z * 0.5 + 0.02) * face
		for side: float in [-1.0, 1.0]:
			_kit.box(self, Vector3(0.1, size.y, 0.03), Vector3(side * (size.x * 0.5 - 0.05), 0, z), glow, 2.2, false)
			_kit.box(self, Vector3(size.x, 0.1, 0.03), Vector3(0, side * (size.y * 0.5 - 0.05), z), glow, 2.2, false)


## Where a portal opens on the face that `normal` points out of: its centre, facing out.
func portal_spot(normal: Vector3) -> Transform3D:
	var out: Vector3 = global_basis.z.normalized()
	if out.dot(normal) < 0.0:
		out = -out
	var up: Vector3 = Vector3.UP
	var right: Vector3 = up.cross(out).normalized()
	var at: Vector3 = global_position + out * (size.z * 0.5 + 0.04)
	return Transform3D(Basis(right, up, out), at)
