extends RefCounted
## Minimal assertion helpers shared by the test suites.

const GameConfig = preload("res://scripts/core/game_config.gd")

var errors: Array[String] = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		errors.append(msg)


func check_eq(actual, expected, msg: String = "") -> void:
	if actual != expected:
		errors.append("%s expected %s, got %s" % [msg, str(expected), str(actual)])


## The real spells.json, so tests follow whatever values are tuned there.
func real_config():
	return GameConfig.load_default()
