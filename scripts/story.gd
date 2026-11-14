class_name StoryState
extends Node
## Autoload "Story": what the Diary (TAB) shows. No conversation log: only what helps to play.
##   task    - the current goal line, e.g. "TASK: Return the kettle to the chai stall"
##   next    - a short hint for the next step (the latest hint shown on screen)
##   hints   - important hints, newest last, at most MAX_HINTS, no repeats
##   tools   - tools learned: "keede" (Tez-Keeda), "aayam" (Aayam Chakra), ...

signal changed

const ALL_TOOLS: Array[String] = ["keede", "aayam", "squash", "surang", "maha", "poster", "kaal"]
const MAX_HINTS: int = 8

var tools: Array[String] = []
var task: String = ""
var next: String = ""
var hints: Array[String] = []


## A hint was shown on screen ("{X} or right mouse: Tez-Keeda"): it becomes the next-step hint
## and goes into the important hints (keys written as [X]).
func note_hint(text: String) -> void:
	var plain: String = plain_hint(text)
	if plain.is_empty() or plain == next:
		return
	next = plain
	hints.erase(plain)
	hints.append(plain)
	while hints.size() > MAX_HINTS:
		hints.pop_front()
	changed.emit()


## "{W}{A}{S}{D}: walk" -> "[W][A][S][D]: walk"
static func plain_hint(text: String) -> String:
	return text.replace("{", "[").replace("}", "]").strip_edges()


func learn(tool: String) -> void:
	if tool in tools:
		return
	tools.append(tool)
	changed.emit()


func knows(tool: String) -> bool:
	return tool in tools


func set_task(text: String) -> void:
	if text == task:
		return
	task = text
	changed.emit()


## A fresh start (new game from the title screen; tests).
func reset() -> void:
	tools.clear()
	hints.clear()
	task = ""
	next = ""
	changed.emit()
