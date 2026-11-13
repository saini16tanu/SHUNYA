class_name SaveSystem
extends Node
## Autoload "SaveGame": progress in user://save.cfg, so Continue on the title screen picks up
## where you left off.
##   scene    - the level to continue in (res:// path)
##   chapter  - 1 (Ira's room, Ghar ke Bahar) or 2 (Chamak Nagar)
##   yaadein  - per level, the names of the Yaadein already found there
##   unlocked - powers kept forever (e.g. "poster_walk")
## Levels call reach() when they start and found_yaad()/lost_yaad() as the player plays.

const DEFAULT_PATH: String = "user://save.cfg"

var save_path: String = DEFAULT_PATH  ## tests point this at a scratch file
var scene: String = ""
var chapter: int = 0
var _yaadein: Dictionary = {}  ## level key ("ghar") -> Array of Yaad names
var _unlocked: Array[String] = []


func _ready() -> void:
	load_game()


func has_save() -> bool:
	return not scene.is_empty() and ResourceLoader.exists(scene)


## A level started: remember it as the place to continue.
func reach(level_path: String, chapter_number: int) -> void:
	scene = level_path
	chapter = chapter_number
	save()


func found_yaad(level_path: String, yaad_name: String) -> void:
	var names: Array = _yaadein.get(_key(level_path), [])
	if not yaad_name in names:
		names.append(yaad_name)
	_yaadein[_key(level_path)] = names
	save()


func lost_yaad(level_path: String, yaad_name: String) -> void:
	var names: Array = _yaadein.get(_key(level_path), [])
	names.erase(yaad_name)
	_yaadein[_key(level_path)] = names
	save()


func found_in(level_path: String) -> Array[String]:
	var names: Array[String] = []
	for yaad_name: Variant in _yaadein.get(_key(level_path), []):
		names.append(str(yaad_name))
	return names


func unlock(power: String) -> void:
	if not power in _unlocked:
		_unlocked.append(power)
		save()


func is_unlocked(power: String) -> bool:
	return power in _unlocked


## New Game: forget everything (also the save file).
func new_game() -> void:
	scene = ""
	chapter = 0
	_yaadein.clear()
	_unlocked.clear()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func save() -> Error:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("progress", "scene", scene)
	config.set_value("progress", "chapter", chapter)
	config.set_value("progress", "unlocked", _unlocked)
	for key: String in _yaadein:
		config.set_value("yaadein", key, _yaadein[key])
	return config.save(save_path)


func load_game() -> void:
	scene = ""
	chapter = 0
	_yaadein.clear()
	_unlocked.clear()
	var config: ConfigFile = ConfigFile.new()
	if config.load(save_path) != OK:
		return
	scene = str(config.get_value("progress", "scene", ""))
	chapter = int(config.get_value("progress", "chapter", 0))
	for power: Variant in config.get_value("progress", "unlocked", []):
		_unlocked.append(str(power))
	if config.has_section("yaadein"):
		for key: String in config.get_section_keys("yaadein"):
			_yaadein[key] = config.get_value("yaadein", key, [])


## "res://scenes/levels/ghar.tscn" -> "ghar" (a safe key for the save file).
static func _key(level_path: String) -> String:
	return level_path.get_file().get_basename()
