class_name DiaryBook
extends CanvasLayer
## Autoload "Diary": "Yaadon ki Diary", a paper notebook to read things again (TAB, or the
## pause menu's Diary button). Three tabs:
##   Baatein        - every dialogue line heard so far (from autoload Story)
##   Controls       - every key (from GameInput)
##   Task and Tools - the current task, and each tool learned with a one-line explanation
## It pauses the game while open (unless something else already paused it).

const PAGE_BAATEIN: int = 0
const PAGE_CONTROLS: int = 1
const PAGE_TASK: int = 2

var _paused_by_me: bool = false

@onready var _tabs: TabContainer = $Root/Center/Notebook/Rows/Tabs
@onready var _baatein: RichTextLabel = $Root/Center/Notebook/Rows/Tabs/Baatein
@onready var _keys: GridContainer = $Root/Center/Notebook/Rows/Tabs/Controls/Keys
@onready var _task: RichTextLabel = $"Root/Center/Notebook/Rows/Tabs/Task and Tools"


func _ready() -> void:
	visible = false
	for row: Array in GameInput.controls_rows():
		var keys: Label = Label.new()
		keys.text = str(row[0])
		keys.add_theme_color_override("font_color", Color(0.54, 0.31, 0.85))
		keys.add_theme_font_size_override("font_size", 17)
		var what: Label = Label.new()
		what.text = str(row[1])
		what.add_theme_font_size_override("font_size", 17)
		_keys.add_child(keys)
		_keys.add_child(what)
	_tabs.tab_changed.connect(func(_tab: int) -> void: Sound.play("click"))
	Story.changed.connect(refresh)


func open(page: int = -1) -> void:
	refresh()
	if page >= 0:
		_tabs.current_tab = page
	if visible:
		return
	visible = true
	Voice.stop()
	_paused_by_me = not get_tree().paused
	get_tree().paused = true
	Sound.play("click", 0.8)


func close() -> void:
	if not visible:
		return
	visible = false
	if _paused_by_me:
		get_tree().paused = false
	_paused_by_me = false
	Sound.play("click", 0.7)


func is_open() -> bool:
	return visible


func current_page() -> int:
	return _tabs.current_tab


## Plain text of a page (tests read it).
func page_text(page: int) -> String:
	if page == PAGE_BAATEIN:
		return _baatein.get_parsed_text()
	if page == PAGE_TASK:
		return _task.get_parsed_text()
	var cells: Array[String] = []
	for label: Node in _keys.get_children():
		cells.append((label as Label).text)
	return " ".join(cells)


func refresh() -> void:
	var lines: Array[String] = []
	for line: Dictionary in Story.heard:
		var speaker: String = str(line["speaker"])
		lines.append("[b][color=#%s]%s:[/color][/b] %s" % [DialogueData.speaker_color(speaker).to_html(false), speaker, _escape(str(line["text"]))])
	if lines.is_empty():
		lines.append("[i]Nothing yet. Every line you hear is written here.[/i]")
	_baatein.text = "\n".join(lines)
	var task: String = Story.task if not Story.task.is_empty() else "Explore, and listen to Chhotu."
	var parts: Array[String] = ["[b]%s[/b]" % _escape(task), "", "[b]Tools[/b]"]
	for tool_id: String in StoryState.ALL_TOOLS:
		var info: Dictionary = DialogueData.tool_info(tool_id)
		if Story.knows(tool_id):
			parts.append("[color=#8a4fd8][b]%s[/b][/color] (%s) - %s" % [info["name"], info["axis"], _escape(str(info["text"]))])
		else:
			parts.append("[color=#9a93a3]%s (%s) - %s[/color]" % [info["name"], info["axis"], _escape(str(info["locked"]))])
	_task.text = "\n".join(parts)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("diary"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_right"):
		_tabs.current_tab = (_tabs.current_tab + 1) % _tabs.get_tab_count()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_left"):
		_tabs.current_tab = (_tabs.current_tab + _tabs.get_tab_count() - 1) % _tabs.get_tab_count()
		get_viewport().set_input_as_handled()


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")
