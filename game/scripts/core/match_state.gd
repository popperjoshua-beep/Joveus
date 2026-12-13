extends RefCounted
## The whole match simulation. Every gameplay change happens inside tick().
## Input and the NPC only queue requests; tick() applies them.

const Arena = preload("res://scripts/core/arena.gd")
const Mana = preload("res://scripts/core/mana.gd")
const WizardState = preload("res://scripts/core/wizard_state.gd")
const Hand = preload("res://scripts/core/hand.gd")

enum Result { ONGOING, PLAYER_WINS, NPC_WINS, DRAW }
const Cast = WizardState.Cast

var config
var arena
var wizards: Array = []  # index by side: Arena.PLAYER, Arena.NPC
var tick_count: int = 0
var time_limit_ticks: int = 0
var lane_change_cooldown_ticks: int = 1
var placement_cancel_ticks: int = 6
var result: int = Result.ONGOING

## Units, wards and orbs on the arena. Each is a Dictionary:
## { id, side, type, spell_id, lane, row, hp, ticks_alive }
var entities: Array = []
var _next_entity_id: int = 1

## Things that happened during the last tick, for the view and tests.
## Each is a Dictionary with at least { "type": String, "side": int }.
var events: Array = []

## Requests queued by input or the NPC, applied on the next tick.
var _requests: Array = []


func _init(p_config, rng_seed: int = 0) -> void:
	config = p_config
	arena = Arena.new(config.get_int("lanes"), config.get_int("arena_rows"))
	lane_change_cooldown_ticks = config.get_int("lane_change_cooldown_ticks")
	var tick_seconds: float = config.get_float("tick_seconds")
	time_limit_ticks = int(round(config.get_float("match_time_limit_seconds") / tick_seconds))
	placement_cancel_ticks = int(round(config.get_float("placement_cancel_seconds") / tick_seconds))
	var spell_ids: Array = []
	for spell in config.spells:
		spell_ids.append(spell["id"])
	spell_ids = spell_ids.slice(0, config.get_int("deck_size"))
	for side in [Arena.PLAYER, Arena.NPC]:
		var mana = Mana.new(
			config.get_int("mana_cap"),
			config.get_int("mana_regen_every_ticks"),
			config.get_int("mana_regen_amount"),
			0)
		var hand = Hand.new(spell_ids, config.get_int("hand_size"), rng_seed * 2 + side)
		wizards.append(WizardState.new(side, arena.center_lane(), config.get_int("wizard_hp"), mana, hand))


func wizard(side: int):
	return wizards[side]


func is_over() -> bool:
	return result != Result.ONGOING


func ticks_remaining() -> int:
	return maxi(0, time_limit_ticks - tick_count)


# --- Requests (input / NPC) --------------------------------------------------

## Ask to move a wizard to a lane. Applied on a later tick.
func request_lane(side: int, lane: int) -> void:
	var w = wizards[side]
	lane = arena.clamp_lane(lane)
	w.pending_lane = -1 if lane == w.lane else lane


## A gesture was drawn on the pad.
func request_gesture(side: int, tokens: Array) -> void:
	_requests.append({"kind": "gesture", "side": side, "tokens": tokens})


## The arena was tapped while placing.
func request_place(side: int, lane: int, row: int) -> void:
	_requests.append({"kind": "place", "side": side, "lane": lane, "row": row})


## The pad was tapped while placing: cancel and refund.
func request_cancel(side: int) -> void:
	_requests.append({"kind": "cancel", "side": side})


# --- Tick --------------------------------------------------------------------

## Advance the simulation by one fixed tick.
func tick() -> void:
	if is_over():
		return
	tick_count += 1
	events.clear()
	for w in wizards:
		w.mana.tick()
		_tick_lane(w)
		_tick_cooldowns(w)
	_apply_requests()
	for w in wizards:
		_tick_cast(w)
	for e in entities:
		e["ticks_alive"] += 1
	_check_result()


func _tick_lane(w) -> void:
	if w.lane_cooldown > 0:
		w.lane_cooldown -= 1
		return
	if w.pending_lane >= 0:
		w.lane = w.pending_lane
		w.pending_lane = -1
		w.lane_cooldown = lane_change_cooldown_ticks


func _tick_cooldowns(w) -> void:
	for id in w.cooldowns.keys():
		w.cooldowns[id] = maxi(0, w.cooldowns[id] - 1)


func _apply_requests() -> void:
	var requests := _requests
	_requests = []
	for r in requests:
		var w = wizards[r["side"]]
		match r["kind"]:
			"gesture": _on_gesture(w, r["tokens"])
			"place": _on_place(w, r["lane"], r["row"])
			"cancel": _cancel(w, "pad_tap")


func _on_gesture(w, tokens: Array) -> void:
	if w.cast_state != Cast.IDLE:
		_event(w, "gesture_ignored", {"reason": "busy"})
		return
	var spell_id := _match_gesture(w, tokens)
	if spell_id == "":
		_event(w, "gesture_unmatched", {"tokens": tokens})
		return
	var spell: Dictionary = config.spell(spell_id)
	if w.is_on_cooldown(spell_id):
		_event(w, "cast_rejected", {"spell_id": spell_id, "reason": "cooldown"})
		return
	var cost := int(spell["mana_cost"])
	if not w.mana.spend(cost):
		_event(w, "cast_rejected", {"spell_id": spell_id, "reason": "mana"})
		return
	w.cast_spell = spell_id
	w.cast_page = w.hand.page_of(spell_id)
	w.cast_mana = cost
	if spell["placement"] == "aimed":
		# Hexes have no placement step. They fire down the caster's lane.
		# (Projectiles arrive in milestone 3.)
		w.cast_lane = w.lane
		_go_live(w)
		return
	w.cast_state = Cast.PLACING
	w.cast_ticks = placement_cancel_ticks
	_event(w, "placing", {"spell_id": spell_id})


func _match_gesture(w, tokens: Array) -> String:
	if tokens.is_empty():
		return ""
	for id in w.hand.pages:
		if Array(config.spell(id)["gesture"]) == tokens:
			return id
	return ""


func _on_place(w, lane: int, row: int) -> void:
	if w.cast_state != Cast.PLACING:
		return
	if not arena.is_valid_lane(lane) or not arena.is_in_own_half(w.side, row):
		_event(w, "place_rejected", {"lane": lane, "row": row})
		return
	w.cast_state = Cast.WINDUP
	w.cast_lane = lane
	w.cast_row = row
	w.cast_ticks = int(config.spell(w.cast_spell)["windup_ticks"])
	_event(w, "windup", {"spell_id": w.cast_spell, "lane": lane, "row": row})


func _cancel(w, reason: String) -> void:
	if w.cast_state != Cast.PLACING:
		return
	w.mana.refund(w.cast_mana)
	_event(w, "cancelled", {"spell_id": w.cast_spell, "reason": reason})
	w.clear_cast()


func _tick_cast(w) -> void:
	match w.cast_state:
		Cast.PLACING:
			w.cast_ticks -= 1
			if w.cast_ticks <= 0:
				_cancel(w, "timeout")
		Cast.WINDUP:
			w.cast_ticks -= 1
			if w.cast_ticks <= 0:
				_go_live(w)


## The spell goes live: mana is now spent for good, the page refills,
## the cooldown starts and the spell appears on the arena.
func _go_live(w) -> void:
	var spell: Dictionary = config.spell(w.cast_spell)
	w.hand.use_page(w.cast_page)
	w.cooldowns[w.cast_spell] = int(spell["cooldown_ticks"])
	match spell["type"]:
		"thrall": _spawn_thralls(w, spell)
		"ward", "orb": _spawn(w.side, spell, w.cast_lane, w.cast_row)
		"hex": pass
	_event(w, "live", {"spell_id": w.cast_spell, "lane": w.cast_lane, "row": w.cast_row})
	w.clear_cast()


func _spawn_thralls(w, spell: Dictionary) -> void:
	var count := int(spell["effect"].get("count", 1))
	var row: int = w.cast_row
	var back: int = -arena.forward_dir(w.side)
	for i in count:
		# Thralls cannot stack: step back toward the caster until a tile is free.
		while arena.is_valid_row(row) and _thralls_at(w.cast_lane, row) >= config.get_int("thrall_stack_limit"):
			row += back
		if not arena.is_valid_row(row):
			return
		_spawn(w.side, spell, w.cast_lane, row)


func _thralls_at(lane: int, row: int) -> int:
	var n := 0
	for e in entities:
		if e["type"] == "thrall" and e["lane"] == lane and e["row"] == row:
			n += 1
	return n


func _spawn(side: int, spell: Dictionary, lane: int, row: int) -> Dictionary:
	var e := {
		"id": _next_entity_id,
		"side": side,
		"type": spell["type"],
		"spell_id": spell["id"],
		"lane": lane,
		"row": row,
		"hp": int(spell["effect"].get("hp", 0)),
		"ticks_alive": 0,
	}
	_next_entity_id += 1
	entities.append(e)
	return e


func _event(w, type: String, data: Dictionary = {}) -> void:
	var e := {"type": type, "side": w.side}
	e.merge(data)
	events.append(e)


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
