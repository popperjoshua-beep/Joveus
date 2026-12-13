extends RefCounted
## One wizard's rules state: lane, HP, mana and lane-change cooldown.

const Mana = preload("res://scripts/core/mana.gd")

var side: int = 0
var lane: int = 1
var hp: int = 20
var max_hp: int = 20
var mana
var lane_cooldown: int = 0
## Lane requested by input, applied on the next allowed tick. -1 = none.
var pending_lane: int = -1


func _init(p_side: int, p_lane: int, p_hp: int, p_mana) -> void:
	side = p_side
	lane = p_lane
	hp = p_hp
	max_hp = p_hp
	mana = p_mana


func is_alive() -> bool:
	return hp > 0


func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
