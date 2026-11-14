class_name DialogueData
extends RefCounted
## Reads res://data/dialogue.json: the conversations, speaker colours and tutorial hints.
## The file is plain text, so the story can be rewritten without touching any code.

const PATH: String = "res://data/dialogue.json"
const INK: Color = Color(0.294, 0.247, 0.333)

static var _cache: Dictionary = {}


## The whole file as a Dictionary (read once, then cached). Empty if the file is broken.
static func data() -> Dictionary:
	if _cache.is_empty():
		var json: JSON = load(PATH) as JSON
		if json == null or not json.data is Dictionary:
			push_error("DialogueData: could not read %s" % PATH)
			return {}
		_cache = json.data
	return _cache


## The lines of one conversation, each {"id": String, "speaker": String, "text": String}. The id
## ("<conversation>_<n>", n from 1) names the recorded voice file (voice/README.md).
static func conversation(id: String) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var all: Dictionary = data().get("conversations", {})
	if not all.has(id):
		push_error("DialogueData: no conversation '%s'" % id)
		return lines
	var n: int = 0
	for line: Variant in all[id]:
		if line is Dictionary:
			n += 1
			lines.append({"id": "%s_%d" % [id, n], "speaker": str(line.get("speaker", "")), "text": str(line.get("text", ""))})
	return lines


static func speaker_color(speaker: String) -> Color:
	var colors: Dictionary = data().get("speakers", {})
	if colors.has(speaker):
		return Color.from_string(str(colors[speaker]), INK)
	return INK


static func hint(id: String) -> String:
	return str(data().get("hints", {}).get(id, ""))


## Speaker names that have a colour in the file.
static func speakers() -> Array[String]:
	var names: Array[String] = []
	for speaker: Variant in data().get("speakers", {}).keys():
		names.append(str(speaker))
	return names


## Text-to-speech settings for a speaker: {"prefer": [...], "pitch": float, "rate": float, "blip": float}.
static func voice_settings(speaker: String) -> Dictionary:
	var voices: Dictionary = data().get("voices", {})
	var settings: Variant = voices.get(speaker, {})
	return settings if settings is Dictionary else {}


## The memory for the n-th Yaad picked up: {"id": String, "text": String, "doodle": String}. `list` is
## "memories" (Chapter 1) or "memories_chamak" (Chapter 2).
static func memory(index: int, list: String = "memories") -> Dictionary:
	var all: Array = data().get(list, [])
	if all.is_empty():
		return {"id": "", "text": "", "doodle": ""}
	var at: int = clampi(index, 0, all.size() - 1)
	var item: Variant = all[at]
	var line_id: String = "%s_%d" % [list, at + 1]
	if not item is Dictionary:
		return {"id": line_id, "text": str(item), "doodle": ""}
	return {"id": line_id, "text": str(item.get("text", "")), "doodle": str(item.get("doodle", ""))}


static func memory_count(list: String = "memories") -> int:
	return (data().get(list, []) as Array).size()


## Every conversation id in the file.
static func conversation_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: Variant in data().get("conversations", {}).keys():
		ids.append(str(id))
	return ids


static func word_count(text: String) -> int:
	return text.split(" ", false).size()


## A tool's diary entry: {"name", "axis", "text", "locked"} from "tools" in the file.
static func tool_info(tool_id: String) -> Dictionary:
	var info: Variant = data().get("tools", {}).get(tool_id, {})
	var entry: Dictionary = info if info is Dictionary else {}
	return {"name": str(entry.get("name", tool_id)), "axis": str(entry.get("axis", "")),
		"text": str(entry.get("text", "")), "locked": str(entry.get("locked", "Not found yet."))}
