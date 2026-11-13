extends Node
## Autoload "GameInput": registers SHUNYA's keyboard controls when the game starts.
## Kept in code (not in project.godot) so the whole key map is readable in one place.
## It is the first autoload, so the actions exist before any scene reads input.

const KEYS: Dictionary = {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE],
	"teleport": [KEY_X],  # Tez-Keeda, at once
	"dash": [KEY_SHIFT],  # left Shift: tap = Tez-Keeda, hold while running + SPACE = long jump
	"dimension": [KEY_C],  # Aayam Chakra: 3D <-> 2D
	"camera_left": [KEY_Q],
	"camera_right": [KEY_E],
	"advance": [KEY_ENTER, KEY_KP_ENTER],  # next dialogue line; hold to skip a scene
	"toggle_fps": [KEY_F3],  # small FPS counter in the top-right corner
	"pause": [KEY_ESCAPE],  # pause menu
	"mute": [KEY_M],  # mute all sound
}


func _enter_tree() -> void:
	for action: String in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in KEYS[action]:
			var event: InputEventKey = InputEventKey.new()
			event.physical_keycode = key
			if key == KEY_SHIFT:
				event.location = KEY_LOCATION_LEFT
			InputMap.action_add_event(action, event)
