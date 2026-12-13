extends RefCounted
## The whole match simulation. Every gameplay change happens inside tick().
## Input and the NPC only queue requests; tick() applies them.

const Arena = preload("res://scripts/core/arena.gd")
const Mana = preload("res://scripts/core/mana.gd")
const WizardState = preload("res://scripts/core/wizard_state.gd")

enum Result { ONGOING, PLAYER_WINS, NPC_WINS, DRAW }

var config
var arena
var wizards: Array = []  # index by side: Arena.PLAYER, Arena.NPC
var tick_count: int = 0
var time_limit_ticks: int = 0
var lane_change_cooldown_ticks: int = 1
var result: int = Result.ONGOING


func _init(p_config) -> void:
	config = p_config
	arena = Arena.new(config.get_int("lanes"), config.get_int("arena_rows"))
	lane_change_cooldown_ticks = config.get_int("lane_change_cooldown_ticks")
	time_limit_ticks = int(round(config.get_float("match_time_limit_seconds") / config.get_float("tick_seconds")))
	for side in [Arena.PLAYER, Arena.NPC]:
		var mana = Mana.new(
			config.get_int("mana_cap"),
			config.get_int("mana_regen_every_ticks"),
			config.get_int("mana_regen_amount"),
			0)
		wizards.append(WizardState.new(side, arena.center_lane(), config.get_int("wizard_hp"), mana))


func wizard(side: int):
	return wizards[side]


func is_over() -> bool:
	return result != Result.ONGOING


func ticks_remaining() -> int:
	return maxi(0, time_limit_ticks - tick_count)


## Input: ask to move a wizard to a lane. Applied on a later tick.
func request_lane(side: int, lane: int) -> void:
	var w = wizards[side]
	lane = arena.clamp_lane(lane)
	w.pending_lane = -1 if lane == w.lane else lane


## Advance the simulation by one fixed tick.
func tick() -> void:
	if is_over():
		return
	tick_count += 1
	for w in wizards:
		w.mana.tick()
		_tick_lane(w)
	_check_result()


func _tick_lane(w) -> void:
	if w.lane_cooldown > 0:
		w.lane_cooldown -= 1
		return
	if w.pending_lane >= 0:
		w.lane = w.pending_lane
		w.pending_lane = -1
		w.lane_cooldown = lane_change_cooldown_ticks


func _check_result() -> void:
	var p = wizards[Arena.PLAYER]
	var n = wizards[Arena.NPC]
	if not p.is_alive() and not n.is_alive():
		result = Result.DRAW
	elif not n.is_alive():
		result = Result.PLAYER_WINS
	elif not p.is_alive():
		result = Result.NPC_WINS
	elif tick_count >= time_limit_ticks:
		if p.hp > n.hp:
			result = Result.PLAYER_WINS
		elif n.hp > p.hp:
			result = Result.NPC_WINS
		else:
			result = Result.DRAW
