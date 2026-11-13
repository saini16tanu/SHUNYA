class_name StoryState
extends Node
## Autoload "Story": what the player has seen so far in this playthrough, for the Diary (TAB).
##   heard   - every dialogue line shown, in order ({"speaker", "text"})
##   tools   - tools learned: "keede" (Tez-Keeda), "aayam" (Aayam Chakra); "kaal" comes later
##   task    - the current goal line, e.g. "TASK: Find your 8 Yaadein (3/8)"

signal changed

const ALL_TOOLS: Array[String] = ["keede", "aayam", "poster", "kaal"]

var heard: Array[Dictionary] = []
var tools: Array[String] = []
var task: String = ""


func hear(speaker: String, text: String) -> void:
	if not heard.is_empty() and heard[-1]["speaker"] == speaker and heard[-1]["text"] == text:
		return  # the same line again (e.g. shown twice in a row): keep one
	heard.append({"speaker": speaker, "text": text})
	changed.emit()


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
	heard.clear()
	tools.clear()
	task = ""
	changed.emit()
