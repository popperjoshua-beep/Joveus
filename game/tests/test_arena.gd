extends "res://tests/test_case.gd"

const Arena = preload("res://scripts/core/arena.gd")


func test_own_half() -> void:
	var a = Arena.new(3, 12)
	check(a.is_in_own_half(Arena.PLAYER, 0), "player row 0")
	check(a.is_in_own_half(Arena.PLAYER, 5), "player row 5")
	check(not a.is_in_own_half(Arena.PLAYER, 6), "player row 6 is enemy half")
	check(a.is_in_own_half(Arena.NPC, 6), "npc row 6")
	check(a.is_in_own_half(Arena.NPC, 11), "npc row 11")
	check(not a.is_in_own_half(Arena.NPC, 5), "npc row 5 is enemy half")
	check(not a.is_in_own_half(Arena.PLAYER, -1), "out of range")
	check(not a.is_in_own_half(Arena.NPC, 12), "out of range")


func test_lanes() -> void:
	var a = Arena.new(3, 12)
	check_eq(a.center_lane(), 1)
	check_eq(a.clamp_lane(-2), 0)
	check_eq(a.clamp_lane(7), 2)
	check(a.is_valid_lane(2) and not a.is_valid_lane(3), "lane bounds")


func test_back_rows_and_direction() -> void:
	var a = Arena.new(3, 12)
	check_eq(a.back_row(Arena.PLAYER), 0)
	check_eq(a.back_row(Arena.NPC), 11)
	check_eq(a.forward_dir(Arena.PLAYER), 1)
	check_eq(a.forward_dir(Arena.NPC), -1)
