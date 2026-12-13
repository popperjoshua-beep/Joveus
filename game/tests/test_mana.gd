extends "res://tests/test_case.gd"

const Mana = preload("res://scripts/core/mana.gd")


func test_regenerates_one_point_every_two_ticks() -> void:
	var m = Mana.new(20, 2, 1, 0)
	m.tick()
	check_eq(m.current, 0, "after 1 tick")
	m.tick()
	check_eq(m.current, 1, "after 2 ticks")
	for i in 8:
		m.tick()
	check_eq(m.current, 5, "after 10 ticks")


func test_does_not_exceed_cap() -> void:
	var m = Mana.new(20, 2, 1, 19)
	for i in 10:
		m.tick()
	check_eq(m.current, 20)


func test_spend_and_refuse() -> void:
	var m = Mana.new(20, 2, 1, 6)
	check(m.spend(4), "can spend 4 of 6")
	check_eq(m.current, 2)
	check(not m.spend(4), "cannot spend 4 of 2")
	check_eq(m.current, 2, "failed spend changes nothing")


func test_refund_capped() -> void:
	var m = Mana.new(20, 2, 1, 18)
	m.refund(8)
	check_eq(m.current, 20)


func test_config_regen_is_one_per_second() -> void:
	var cfg = real_config()
	var ticks_per_second: float = 1.0 / cfg.get_float("tick_seconds")
	var per_second: float = cfg.get_float("mana_regen_amount") / cfg.get_float("mana_regen_every_ticks") * ticks_per_second
	check_eq(per_second, 1.0, "mana per second")
