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

var hand  # Hand
## spell id -> ticks left before it can be cast again
var cooldowns: Dictionary = {}

enum Cast { IDLE, PLACING, WINDUP }
var cast_state: int = Cast.IDLE
var cast_spell: String = ""
var cast_page: int = -1
var cast_ticks: int = 0      # PLACING: ticks until auto-cancel. WINDUP: ticks until live.
var cast_lane: int = -1
var cast_row: int = -1
var cast_mana: int = 0       # mana held for the current cast, refundable until live


func _init(p_side: int, p_lane: int, p_hp: int, p_mana, p_hand = null) -> void:
	side = p_side
	hand = p_hand
	lane = p_lane
	hp = p_hp
	max_hp = p_hp
	mana = p_mana


func is_alive() -> bool:
	return hp > 0


func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)


func is_on_cooldown(spell_id: String) -> bool:
	return cooldowns.get(spell_id, 0) > 0


func clear_cast() -> void:
	cast_state = Cast.IDLE
	cast_spell = ""
	cast_page = -1
	cast_ticks = 0
	cast_lane = -1
	cast_row = -1
	cast_mana = 0
