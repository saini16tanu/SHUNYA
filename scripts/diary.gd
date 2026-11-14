class_name DiaryBook
extends CanvasLayer
## Autoload "Diary": "Yaadon ki Diary", a short paper notebook (TAB, or the book button / pause
## menu). No conversation log - only what helps to play. Four pages:
##   Task     - the current task, and a short hint for the next step
##   Tools    - each tool learned, one line each
##   Hints    - important hints (at most 8 short lines, newest last)
##   Controls - every key (from GameInput)
## It pauses the game while open (unless something else already paused it).

const PAGE_TASK: int = 0
const PAGE_TOOLS: int = 1
const PAGE_HINTS: int = 2
const PAGE_CONTROLS: int = 3

var _paused_by_me: bool = false

@onready var _tabs: TabContainer = $Root/Center/Notebook/Rows/Tabs
@onready var _task: RichTextLabel = $Root/Center/Notebook/Rows/Tabs/Task
@onready var _tools: RichTextLabel = $Root/Center/Notebook/Rows/Tabs/Tools
@onready var _hints: RichTextLabel = $Root/Center/Notebook/Rows/Tabs/Hints
@onready var _keys: GridContainer = $Root/Center/Notebook/Rows/Tabs/Controls/Keys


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
	match page:
		PAGE_TASK:
			return _task.get_parsed_text()
		PAGE_TOOLS:
			return _tools.get_parsed_text()
		PAGE_HINTS:
			return _hints.get_parsed_text()
	var cells: Array[String] = []
	for label: Node in _keys.get_children():
		cells.append((label as Label).text)
	return " ".join(cells)


## Every page's text together (tests: no conversation log anywhere).
func all_text() -> String:
	var pages: Array[String] = []
	for page: int in _tabs.get_tab_count():
		pages.append(page_text(page))
	return "\n".join(pages)


func refresh() -> void:
	var task: String = Story.task if not Story.task.is_empty() else "Explore, and listen to Chhotu."
	var parts: Array[String] = ["[b]Current task[/b]", _escape(task)]
	if not Story.next.is_empty():
		parts.append_array(["", "[b]Next step[/b]", "[color=#8a4fd8]%s[/color]" % _escape(Story.next)])
	_task.text = "\n".join(parts)
	var tools: Array[String] = []
	for tool_id: String in StoryState.ALL_TOOLS:
		if Story.knows(tool_id):
			var info: Dictionary = DialogueData.tool_info(tool_id)
			tools.append("[color=#8a4fd8][b]%s[/b][/color] - %s" % [info["name"], _escape(str(info["text"]))])
	if tools.is_empty():
		tools.append("[i]No tools yet. Chhotu will teach you.[/i]")
	_tools.text = "\n".join(tools)
	var hints: Array[String] = []
	for hint: String in Story.hints:
		hints.append("- " + _escape(hint))
	if hints.is_empty():
		hints.append("[i]Hints you see will be kept here.[/i]")
	_hints.text = "\n".join(hints)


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
