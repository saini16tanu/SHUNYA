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


## The lines of one conversation, each {"speaker": String, "text": String}.
static func conversation(id: String) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var all: Dictionary = data().get("conversations", {})
	if not all.has(id):
		push_error("DialogueData: no conversation '%s'" % id)
		return lines
	for line: Variant in all[id]:
		if line is Dictionary:
			lines.append({"speaker": str(line.get("speaker", "")), "text": str(line.get("text", ""))})
	return lines


static func speaker_color(speaker: String) -> Color:
	var colors: Dictionary = data().get("speakers", {})
	if colors.has(speaker):
		return Color.from_string(str(colors[speaker]), INK)
	return INK


static func hint(id: String) -> String:
	return str(data().get("hints", {}).get(id, ""))
