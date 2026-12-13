extends "res://tests/test_case.gd"

const MatchState = preload("res://scripts/core/match_state.gd")
const Arena = preload("res://scripts/core/arena.gd")
const P := 0


func _match():
	return MatchState.new(real_config(), 3)


## Puts a spell on page 0 of the player's hand and gives mana.
func _prepare(m, spell_id: String, mana: int):
	var w = m.wizard(P)
	var idx: int = w.hand.page_of(spell_id)
	if idx < 0:
		var r: int = w.hand.reserve.find(spell_id)
		w.hand.reserve[r] = w.hand.pages[0]
		w.hand.pages[0] = spell_id
	w.mana.current = mana
	return w


func _gesture(id: String) -> Array:
	return Array(real_config().spell(id)["gesture"])


func _cost(id: String) -> int:
	return int(real_config().spell(id)["mana_cost"])


func test_gesture_enters_placing_and_holds_mana() -> void:
	var m = _match()
	var w = _prepare(m, "skeleton", 10)
	m.request_gesture(P, _gesture("skeleton"))
	m.tick()
	check_eq(w.cast_state, MatchState.Cast.PLACING)
	check_eq(w.mana.current, 10 - _cost("skeleton"), "mana held while placing")


func test_gesture_not_in_hand_does_nothing() -> void:
	var m = _match()
	var w = m.wizard(P)
	var missing: String = w.hand.reserve[0]
	w.mana.current = 20
	m.request_gesture(P, _gesture(missing))
	m.tick()
	check_eq(w.cast_state, MatchState.Cast.IDLE)
	check_eq(w.mana.current, 20)


func test_not_enough_mana_rejected() -> void:
	var m = _match()
	var w = _prepare(m, "raise_the_dead", 2)
	m.request_gesture(P, _gesture("raise_the_dead"))
	m.tick()
	check_eq(w.cast_state, MatchState.Cast.IDLE)
	check(m.events.any(func(e): return e["type"] == "cast_rejected" and e["reason"] == "mana"), "mana rejection event")


func test_cancel_by_pad_tap_refunds() -> void:
	var m = _match()
	var w = _prepare(m, "skeleton", 10)
	m.request_gesture(P, _gesture("skeleton"))
	m.tick()
	m.request_cancel(P)
	m.tick()
	check_eq(w.cast_state, MatchState.Cast.IDLE)
	check(w.mana.current >= 10, "refunded (plus regen)")


func test_placing_times_out_and_refunds() -> void:
	var m = _match()
	var w = _prepare(m, "skeleton", 10)
	m.request_gesture(P, _gesture("skeleton"))
	m.tick()
	var after_spend: int = w.mana.current
	for i in m.placement_cancel_ticks:
		m.tick()
	check_eq(w.cast_state, MatchState.Cast.IDLE, "auto-cancelled after 3 s")
	check(w.mana.current >= after_spend + _cost("skeleton"), "refunded")


func test_place_only_in_own_half() -> void:
	var m = _match()
	var w = _prepare(m, "shield_totem", 20)
	m.request_gesture(P, _gesture("shield_totem"))
	m.tick()
	m.request_place(P, 1, m.arena.rows - 1)
	m.tick()
	check_eq(w.cast_state, MatchState.Cast.PLACING, "enemy half rejected")
	m.request_place(P, 1, 3)
	m.tick()
	check_eq(w.cast_state, MatchState.Cast.WINDUP, "own half accepted")


func test_windup_then_live_refills_page_and_spawns() -> void:
	var m = _match()
	var w = _prepare(m, "shield_totem", 20)
	var next: String = w.hand.next_in_reserve()
	m.request_gesture(P, _gesture("shield_totem"))
	m.tick()
	m.request_place(P, 2, 4)
	m.tick()
	check(m.entities.is_empty(), "nothing on arena during windup")
	var windup := int(real_config().spell("shield_totem")["windup_ticks"])
	for i in windup:
		m.tick()
	check_eq(w.cast_state, MatchState.Cast.IDLE, "cast finished")
	check_eq(m.entities.size(), 1)
	check_eq(m.entities[0]["lane"], 2)
	check_eq(m.entities[0]["row"], 4)
	check_eq(m.entities[0]["type"], "ward")
	check_eq(w.hand.pages[0], next, "page refilled")
	check(w.is_on_cooldown("shield_totem"), "cooldown started")


func test_mana_not_refunded_after_live() -> void:
	var m = _match()
	var w = _prepare(m, "lightning_orb", 6)
	m.request_gesture(P, _gesture("lightning_orb"))
	m.tick()
	m.request_place(P, 0, 2)
	m.tick()
	m.tick()
	m.tick()
	check_eq(w.cast_state, MatchState.Cast.IDLE)
	m.request_cancel(P)
	m.tick()
	check(w.mana.current <= 3, "cancel after live gives nothing back")


func test_thralls_do_not_stack() -> void:
	var m = _match()
	var w = _prepare(m, "raise_the_dead", 20)
	m.request_gesture(P, _gesture("raise_the_dead"))
	m.tick()
	m.request_place(P, 1, 4)
	for i in 3:
		m.tick()
	var rows: Array = []
	for e in m.entities:
		check_eq(e["lane"], 1)
		rows.append(e["row"])
	rows.sort()
	check_eq(rows, [2, 3, 4], "three thralls, each one tile further back")


func test_hex_goes_live_at_once() -> void:
	var m = _match()
	var w = _prepare(m, "firebolt", 10)
	m.request_gesture(P, _gesture("firebolt"))
	m.tick()
	check_eq(w.cast_state, MatchState.Cast.IDLE)
	check(m.events.any(func(e): return e["type"] == "live" and e["spell_id"] == "firebolt"), "live event")
	check(w.mana.current <= 10 - _cost("firebolt") + 1, "mana spent")
