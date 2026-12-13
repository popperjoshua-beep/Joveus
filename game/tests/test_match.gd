extends "res://tests/test_case.gd"

const MatchState = preload("res://scripts/core/match_state.gd")
const Arena = preload("res://scripts/core/arena.gd")


func _config(overrides: Dictionary = {}):
	var cfg = real_config()
	var c: Dictionary = cfg.config.duplicate()
	c.merge(overrides, true)
	return GameConfig.from_dict({"config": c, "spells": cfg.spells})


func test_starts_centered_with_full_hp_and_no_mana() -> void:
	var m = MatchState.new(_config())
	for side in [Arena.PLAYER, Arena.NPC]:
		var w = m.wizard(side)
		check_eq(w.lane, 1, "start lane")
		check_eq(w.hp, m.config.get_int("wizard_hp"), "start hp")
		check_eq(w.mana.current, 0, "start mana")


func test_lane_change_applies_on_tick_not_before() -> void:
	var m = MatchState.new(_config())
	m.request_lane(Arena.PLAYER, 0)
	check_eq(m.wizard(Arena.PLAYER).lane, 1, "before tick")
	m.tick()
	check_eq(m.wizard(Arena.PLAYER).lane, 0, "after tick")


func test_lane_change_cooldown() -> void:
	var m = MatchState.new(_config({"lane_change_cooldown_ticks": 1}))
	m.request_lane(Arena.PLAYER, 0)
	m.tick()  # moves to 0, cooldown 1
	m.request_lane(Arena.PLAYER, 2)
	m.tick()  # blocked by cooldown
	check_eq(m.wizard(Arena.PLAYER).lane, 0, "blocked during cooldown")
	m.tick()  # request still pending, now applies
	check_eq(m.wizard(Arena.PLAYER).lane, 2, "applies after cooldown")


func test_lane_request_is_clamped() -> void:
	var m = MatchState.new(_config())
	m.request_lane(Arena.PLAYER, 9)
	m.tick()
	check_eq(m.wizard(Arena.PLAYER).lane, 2)


func test_mana_regenerates_with_ticks() -> void:
	var m = MatchState.new(_config())
	for i in 10:
		m.tick()
	check_eq(m.wizard(Arena.PLAYER).mana.current, 5)
	check_eq(m.wizard(Arena.NPC).mana.current, 5, "npc gets the same regen")


func test_hp_zero_ends_match() -> void:
	var m = MatchState.new(_config())
	m.wizard(Arena.NPC).take_damage(999)
	m.tick()
	check_eq(m.result, MatchState.Result.PLAYER_WINS)
	var t = m.tick_count
	m.tick()
	check_eq(m.tick_count, t, "no ticks after the match ends")


func test_time_limit_higher_hp_wins() -> void:
	var m = MatchState.new(_config({"match_time_limit_seconds": 2}))
	m.wizard(Arena.PLAYER).take_damage(3)
	for i in 3:
		m.tick()
	check_eq(m.result, MatchState.Result.ONGOING, "still running at 1.5 s")
	m.tick()
	check_eq(m.result, MatchState.Result.NPC_WINS, "npc has more hp at time")


func test_time_limit_equal_hp_draws() -> void:
	var m = MatchState.new(_config({"match_time_limit_seconds": 1}))
	m.tick()
	m.tick()
	check_eq(m.result, MatchState.Result.DRAW)
