extends RefCounted
## The lane grid. Lane 0 is left, lane (lanes - 1) is right.
## Row 0 is the player's back row; row (rows - 1) is the opponent's back row.

const PLAYER := 0
const NPC := 1

var lanes: int = 3
var rows: int = 12


func _init(p_lanes: int = 3, p_rows: int = 12) -> void:
	lanes = p_lanes
	rows = p_rows


func is_valid_lane(lane: int) -> bool:
	return lane >= 0 and lane < lanes


func is_valid_row(row: int) -> bool:
	return row >= 0 and row < rows


func clamp_lane(lane: int) -> int:
	return clampi(lane, 0, lanes - 1)


func center_lane() -> int:
	return lanes / 2


## Each side owns half the rows. The middle of the arena is the boundary.
func is_in_own_half(side: int, row: int) -> bool:
	if not is_valid_row(row):
		return false
	var half := rows / 2
	if side == PLAYER:
		return row < half
	return row >= rows - half


## The row a side's wizard stands behind (its back row).
func back_row(side: int) -> int:
	return 0 if side == PLAYER else rows - 1


## +1 for the player (moves up the arena), -1 for the NPC.
func forward_dir(side: int) -> int:
	return 1 if side == PLAYER else -1
