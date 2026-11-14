class_name PaperGrey
extends RefCounted
## Vismriti's forgetting, as colour: set_grey(area, true) turns every paper prop under `area` into
## faded grey paper; set_grey(area, false) gives the colours back (a quest done brings colour back
## to its part of Patang Nagar). Grey materials are shared and cached, so it stays cheap.

static var _grey_of: Dictionary = {}  ## original material instance id -> its grey copy


static func set_grey(root: Node, grey: bool) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if grey:
			var original: StandardMaterial3D = mesh.material_override as StandardMaterial3D
			if original == null or mesh.has_meta("colour_material"):
				continue
			mesh.set_meta("colour_material", original)
			mesh.material_override = grey_material(original)
		elif mesh.has_meta("colour_material"):
			var original: StandardMaterial3D = mesh.get_meta("colour_material") as StandardMaterial3D
			if mesh.material_override == grey_material(original):  # (it may have changed since, e.g. a lamp lit)
				mesh.material_override = original
			mesh.remove_meta("colour_material")


static func is_grey(root: Node) -> bool:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		if node.has_meta("colour_material"):
			return true
	return false


static func grey_material(original: StandardMaterial3D) -> StandardMaterial3D:
	var id: int = original.get_instance_id()
	if _grey_of.has(id):
		return _grey_of[id]
	var made: StandardMaterial3D = original.duplicate() as StandardMaterial3D
	var c: Color = original.albedo_color
	var v: float = c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	made.albedo_color = Color(v, v, v * 1.04, c.a).lerp(Color(0.72, 0.71, 0.74, c.a), 0.35)
	if made.emission_enabled:
		made.emission = Color(v, v, v) * 0.15
		made.emission_energy_multiplier = 0.2
	_grey_of[id] = made
	return made
