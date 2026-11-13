class_name TopBarButtons
extends CanvasLayer
## Autoload "TopBar": three round paper buttons in the top-right corner, always visible and
## clickable (also in menus, on the title screen and while paused):
##   gear    = Settings (also from the pause menu)
##   book    = Yaadon ki Diary (TAB)
##   speaker = mute / unmute (M)
## Icons are drawn with 2D lines, no image files.

const INK: Color = Color(0.294, 0.247, 0.333)
const PURPLE: Color = Color(0.54, 0.31, 0.85)
const SIZE: float = 44.0
const GAP: float = 10.0

var _settings: Button
var _diary: Button
var _mute: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mute = _make_button(0, "Sound on / off (M)", _draw_speaker, func() -> void: Sound.toggle_mute())
	_diary = _make_button(1, "Yaadon ki Diary (TAB)", _draw_book, func() -> void:
		if Diary.is_open():
			Diary.close()
		else:
			Diary.open())
	_settings = _make_button(2, "Settings", _draw_gear, func() -> void:
		if SettingsPanel.is_open():
			SettingsPanel.close()
		else:
			SettingsPanel.open())
	Sound.settings_changed.connect(_redraw)


func mute_button() -> Button:
	return _mute


func diary_button() -> Button:
	return _diary


func settings_button() -> Button:
	return _settings


func _redraw() -> void:
	for button: Button in [_mute, _diary, _settings]:
		if button != null:
			(button.get_child(0) as Control).queue_redraw()


## Button number `slot` from the right edge.
func _make_button(slot: int, tip: String, painter: Callable, action: Callable) -> Button:
	var button: Button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = tip
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	var right: float = -16.0 - slot * (SIZE + GAP)
	button.offset_left = right - SIZE
	button.offset_right = right
	button.offset_top = 14.0
	button.offset_bottom = 14.0 + SIZE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(1, 0.98, 0.94)
	style.border_color = INK
	style.set_border_width_all(3)
	style.set_corner_radius_all(int(SIZE / 2.0))
	style.shadow_color = Color(0.29, 0.22, 0.27, 0.3)
	style.shadow_size = 1
	style.shadow_offset = Vector2(3, 3)
	var hover: StyleBoxFlat = style.duplicate() as StyleBoxFlat
	hover.border_color = PURPLE
	hover.bg_color = Color(0.95, 0.91, 1.0)
	for state: String in ["normal", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, style)
	for state: String in ["hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, hover)
	button.pressed.connect(func() -> void:
		Sound.play("click")
		action.call())
	add_child(button)
	var icon: Control = Control.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.draw.connect(painter.bind(icon))
	button.add_child(icon)
	return button


func _draw_speaker(icon: Control) -> void:
	var c: Vector2 = Vector2(SIZE, SIZE) * 0.5
	icon.draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -4), c + Vector2(-5, -4), c + Vector2(2, -10),
		c + Vector2(2, 10), c + Vector2(-5, 4), c + Vector2(-10, 4)]), INK)
	if Sound.muted:
		icon.draw_line(c + Vector2(6, -5), c + Vector2(14, 5), PURPLE, 3.0)
		icon.draw_line(c + Vector2(14, -5), c + Vector2(6, 5), PURPLE, 3.0)
	else:
		icon.draw_arc(c + Vector2(2, 0), 7, -0.9, 0.9, 8, PURPLE, 2.5)
		icon.draw_arc(c + Vector2(2, 0), 12, -0.9, 0.9, 10, PURPLE, 2.5)


func _draw_book(icon: Control) -> void:
	var c: Vector2 = Vector2(SIZE, SIZE) * 0.5
	for side: float in [-1.0, 1.0]:
		var page: PackedVector2Array = PackedVector2Array([c + Vector2(0, -7), c + Vector2(12 * side, -10),
			c + Vector2(12 * side, 9), c + Vector2(0, 11)])
		icon.draw_colored_polygon(page, Color(1, 0.97, 0.9))
		page.append(page[0])
		icon.draw_polyline(page, INK, 2.5)
		for k: int in 2:
			icon.draw_line(c + Vector2(3 * side, -3 + k * 5), c + Vector2(9 * side, -4 + k * 5), PURPLE, 1.5)


func _draw_gear(icon: Control) -> void:
	var c: Vector2 = Vector2(SIZE, SIZE) * 0.5
	for k: int in 8:
		var a: float = TAU * k / 8.0
		icon.draw_line(c + Vector2(cos(a), sin(a)) * 7.0, c + Vector2(cos(a), sin(a)) * 13.0, INK, 4.5)
	icon.draw_circle(c, 9.0, INK)
	icon.draw_circle(c, 4.0, Color(1, 0.98, 0.94))
