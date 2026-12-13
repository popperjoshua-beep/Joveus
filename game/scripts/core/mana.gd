extends RefCounted
## A wizard's mana pool. Regenerates on the tick only.

var current: int = 0
var cap: int = 20
var regen_every_ticks: int = 2
var regen_amount: int = 1
var _ticks_since_regen: int = 0


func _init(p_cap: int = 20, p_regen_every_ticks: int = 2, p_regen_amount: int = 1, p_start: int = 0) -> void:
	cap = p_cap
	regen_every_ticks = max(1, p_regen_every_ticks)
	regen_amount = p_regen_amount
	current = clampi(p_start, 0, cap)


## Called once per game tick.
func tick() -> void:
	_ticks_since_regen += 1
	if _ticks_since_regen >= regen_every_ticks:
		_ticks_since_regen = 0
		current = mini(cap, current + regen_amount)


func can_afford(cost: int) -> bool:
	return cost <= current


## Returns false and spends nothing if the cost is too high.
func spend(cost: int) -> bool:
	if not can_afford(cost):
		return false
	current -= cost
	return true


## Gives mana back, for a cancelled placement. Never goes past the cap.
func refund(amount: int) -> void:
	current = mini(cap, current + amount)
