extends Node
## Turns frame time into fixed game ticks. The only place real time enters the game.

signal ticked

var tick_seconds: float = 0.5
var running: bool = true
var _accumulator: float = 0.0


func _process(delta: float) -> void:
	if not running:
		return
	_accumulator += delta
	while _accumulator >= tick_seconds:
		_accumulator -= tick_seconds
		ticked.emit()


## 0..1 progress through the current tick, for smooth visuals.
func alpha() -> float:
	return clampf(_accumulator / tick_seconds, 0.0, 1.0)
