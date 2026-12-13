extends RefCounted
## Loads data/spells.json: the global `config` and the `spells` list.
## All tunable numbers come from here. Do not hard-code spell values in scripts.

const DEFAULT_PATHS := [
	"res://data/spells.json",   # if the data folder is ever copied into the project
	"res://../data/spells.json", # repository layout: data/ sits next to game/
]

var config: Dictionary = {}
var spells: Array = []
var spells_by_id: Dictionary = {}


static func load_default():
	var script = load("res://scripts/core/game_config.gd")
	for path in DEFAULT_PATHS:
		var real_path: String = ProjectSettings.globalize_path(path).simplify_path()
		if FileAccess.file_exists(real_path):
			return script.from_file(real_path)
	push_error("spells.json not found in %s" % [DEFAULT_PATHS])
	return null


static func from_file(path: String):
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("Could not read %s" % path)
		return null
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Invalid JSON in %s" % path)
		return null
	return from_dict(data)


static func from_dict(data: Dictionary):
	var cfg = load("res://scripts/core/game_config.gd").new()
	cfg.config = data.get("config", {})
	cfg.spells = data.get("spells", [])
	for spell in cfg.spells:
		cfg.spells_by_id[spell["id"]] = spell
	return cfg


func get_int(key: String) -> int:
	assert(config.has(key), "Missing config key: %s" % key)
	return int(config[key])


func get_float(key: String) -> float:
	assert(config.has(key), "Missing config key: %s" % key)
	return float(config[key])


func spell(id: String) -> Dictionary:
	return spells_by_id.get(id, {})
