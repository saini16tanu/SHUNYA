class_name DimensionSystem
extends Node
## Autoload "DimensionManager": which dimension the world is in (the Aayam Chakra dial).
##
## Only 3D and 2D are playable today. To add one later (1D thread, 4D time, 0D sound only):
##   1. add it to PLAYABLE,
##   2. handle it in every dimension_changed listener (CameraRig, Ira, Hud, ...),
##   3. give the player a way to pick it (a key, or a dial step) that calls set_dimension().

enum Dim { D0, D1, D2, D3, D4 }

## Emitted after `current` changes. Listeners set themselves up for new_dim.
signal dimension_changed(old_dim: Dim, new_dim: Dim)

const NAMES: Dictionary = {Dim.D0: "0D", Dim.D1: "1D", Dim.D2: "2D", Dim.D3: "3D", Dim.D4: "4D"}
const PLAYABLE: Array[int] = [Dim.D3, Dim.D2]
## The 2D "slice": what the side camera shows and what counts as solid for Ira in 2D, in metres
## in front of (toward the camera) and behind her plane.
const FLAT_FRONT: float = 3.0
const FLAT_BEHIND: float = 10.0

var current: Dim = Dim.D3


func can_enter(dim: Dim) -> bool:
	return dim in PLAYABLE


## Returns false (and changes nothing) for the current dimension or one that isn't playable yet.
func set_dimension(dim: Dim) -> bool:
	if dim == current or not can_enter(dim):
		return false
	var old_dim: Dim = current
	current = dim
	dimension_changed.emit(old_dim, dim)
	return true


## The C key: 3D -> 2D, anything else -> 3D.
func toggle_flat() -> bool:
	return set_dimension(Dim.D2 if current == Dim.D3 else Dim.D3)


func is_flat() -> bool:
	return current == Dim.D2


func current_name() -> String:
	return str(NAMES[current])


## Back to 3D without telling listeners. For a fresh level or a test, before anything listens.
func reset() -> void:
	current = Dim.D3
