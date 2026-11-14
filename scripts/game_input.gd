extends Node
## Autoload "GameInput": registers SHUNYA's controls when the game starts.
## Kept in code (not in project.godot) so the whole key map is readable in one place.
## It is the first autoload, so the actions exist before any scene reads input.
## The Controls page (pause menu) and the Diary both list CONTROLS from here.
##
## Mouse look: during gameplay (a CameraRig in the scene and the game not paused) the mouse is
## captured, so moving it orbits the camera round Ira with no button. ESC, the Diary, Settings or
## any menu pauses the game, and that releases the mouse; closing them captures it again.

const KEYS: Dictionary = {
	"move_forward": [KEY_W],
	"move_back": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"jump": [KEY_SPACE],
	"long_jump": [KEY_SHIFT],  # hold while running, then SPACE. Left Shift only (see below)
	"teleport": [KEY_X],  # Tez-Keeda (also the right mouse button, see MOUSE)
	"dimension": [KEY_C],  # Aayam Chakra: 3D <-> 2D
	"squash": [KEY_F],  # squash a Vismriti blob into 1D (a plank for 5 s)
	"portal_a": [KEY_Q],  # Surang-Keeda: portal A on a purple-bordered panel
	"portal_b": [KEY_E],  # Surang-Keeda: portal B
	"seam": [KEY_R],  # Maha-Keeda's seam: shift to the parallel roof
	"interact": [KEY_T],  # use / talk / pick up / put down
	"camera_left": [KEY_LEFT],  # arrow keys turn and tilt the camera (the mouse does too)
	"camera_right": [KEY_RIGHT],
	"camera_up": [KEY_UP],
	"camera_down": [KEY_DOWN],
	"advance": [KEY_ENTER, KEY_KP_ENTER],  # next dialogue line; hold to skip a scene
	"dialogue_back": [KEY_BACKSPACE],  # previous dialogue line
	"diary": [KEY_TAB],  # Yaadon ki Diary
	"pause": [KEY_ESCAPE],  # pause menu
	"mute": [KEY_M],  # mute all sound
	"toggle_fps": [KEY_F3],  # small FPS counter in the top-right corner
}
const MOUSE: Dictionary = {
	"teleport": [MOUSE_BUTTON_RIGHT],
}

## What each control does, in the order the Controls pages list them.
const CONTROLS: Array[Array] = [
	["move_forward", "Walk forward"], ["move_back", "Walk back"], ["move_left", "Walk left"],
	["move_right", "Walk right"], ["jump", "Jump"], ["long_jump", "Hold while running + SPACE: long jump"],
	["teleport", "Tez-Keeda teleport"], ["dimension", "Aayam Chakra (3D / 2D)"],
	["interact", "Use, talk, pick up / put down"], ["squash", "Squash a blob into 1D"],
	["portal_a", "Surang-Keeda portal A"], ["portal_b", "Surang-Keeda portal B"], ["seam", "Shift to the parallel roof"],
	["camera_mouse", "Look around"], ["camera_left", "Turn camera left"], ["camera_right", "Turn camera right"],
	["camera_up", "Tilt camera up"], ["camera_down", "Tilt camera down"], ["advance", "Next line (hold: skip)"], ["dialogue_back", "Previous line"], ["diary", "Yaadon ki Diary"],
	["pause", "Pause"], ["mute", "Mute"], ["toggle_fps", "FPS counter"],
]


## False stops the capture (dev helpers and tests).
var mouse_look_enabled: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED if wants_mouse_captured() else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode


## True during gameplay: a camera rig is in the scene and nothing (menu, diary, settings) paused it.
func wants_mouse_captured() -> bool:
	var tree: SceneTree = get_tree()
	return mouse_look_enabled and not tree.paused and tree.get_first_node_in_group("camera_rigs") != null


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
		for button: MouseButton in MOUSE.get(action, []):
			var click: InputEventMouseButton = InputEventMouseButton.new()
			click.button_index = button
			InputMap.action_add_event(action, click)


## The keys (and mouse buttons) for an action, readable: "X / Right mouse".
static func keys_for(action: String) -> String:
	if action == "camera_mouse":
		return "Move the mouse"
	var names: Array[String] = []
	for key: Key in KEYS.get(action, []):
		var key_name: String = OS.get_keycode_string(key)
		names.append({"Up": "Up arrow", "Down": "Down arrow", "Left": "Left arrow", "Right": "Right arrow",
			"Kp Enter": "Keypad Enter", "Escape": "ESC"}.get(key_name, key_name))
	for button: MouseButton in MOUSE.get(action, []):
		names.append({MOUSE_BUTTON_RIGHT: "Right mouse", MOUSE_BUTTON_LEFT: "Left mouse"}.get(button, "Mouse"))
	return " / ".join(names)


## [[keys, what it does], ...] for every control.
static func controls_rows() -> Array[Array]:
	var rows: Array[Array] = []
	for pair: Array in CONTROLS:
		rows.append([keys_for(str(pair[0])), str(pair[1])])
	return rows
