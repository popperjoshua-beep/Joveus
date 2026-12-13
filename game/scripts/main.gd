extends Node2D
## Prototype view and input. Draws the match state and forwards input as
## requests to MatchState. It never changes gameplay state directly.

const GameConfig = preload("res://scripts/core/game_config.gd")
const MatchState = preload("res://scripts/core/match_state.gd")
const Arena = preload("res://scripts/core/arena.gd")

# Screen layout (viewport is 720 x 1280, portrait).
const HUD_RECT := Rect2(0, 0, 720, 150)
const ARENA_RECT := Rect2(60, 190, 600, 710)
const PAD_RECT := Rect2(20, 960, 440, 300)
const BOOK_RECT := Rect2(480, 960, 220, 300)
const WIZARD_RADIUS := 34.0

const COL_BG := Color("1b1b24")
const COL_LANE := Color("2b2b3a")
const COL_LANE_EDGE := Color("44445a")
const COL_MIDLINE := Color("8a6d3b")
const COL_PLAYER := Color("4fa3ff")
const COL_NPC := Color("ff6b5b")
const COL_MANA := Color("5b7cff")
const COL_HP := Color("49d17d")
const COL_TEXT := Color("e8e8f0")

@onready var clock = $TickClock

var game_config
var match_state
var _font: Font
var _wizard_x: Array = [0.0, 0.0]  # drawn x, slides toward the lane centre
var _dragging := false
var _drag_x := 0.0


func _ready() -> void:
	_font = ThemeDB.fallback_font
	game_config = GameConfig.load_default()
	if game_config == null:
		set_process(false)
		return
	clock.tick_seconds = game_config.get_float("tick_seconds")
	clock.ticked.connect(_on_tick)
	_start_match()


func _start_match() -> void:
	match_state = MatchState.new(game_config)
	for side in [Arena.PLAYER, Arena.NPC]:
		_wizard_x[side] = lane_center_x(match_state.wizard(side).lane)
	clock.running = true


func _on_tick() -> void:
	match_state.tick()
	if match_state.is_over():
		clock.running = false


func _process(delta: float) -> void:
	if match_state == null:
		return
	# Visual-only slide toward the lane; rules state already snapped on the tick.
	var slide: float = max(0.01, game_config.get_float("lane_slide_seconds"))
	var speed: float = lane_width() / slide
	for side in [Arena.PLAYER, Arena.NPC]:
		var target := lane_center_x(match_state.wizard(side).lane)
		_wizard_x[side] = move_toward(_wizard_x[side], target, speed * delta)
	queue_redraw()


# --- Layout helpers -------------------------------------------------------

func lane_width() -> float:
	return ARENA_RECT.size.x / match_state.arena.lanes


func row_height() -> float:
	return ARENA_RECT.size.y / match_state.arena.rows


func lane_center_x(lane: int) -> float:
	return ARENA_RECT.position.x + lane_width() * (lane + 0.5)


## Row 0 is at the bottom of the arena.
func row_center_y(row: int) -> float:
	return ARENA_RECT.end.y - row_height() * (row + 0.5)


func lane_at_x(x: float) -> int:
	var lane := int(floor((x - ARENA_RECT.position.x) / lane_width()))
	return match_state.arena.clamp_lane(lane)


func wizard_pos(side: int) -> Vector2:
	var y := ARENA_RECT.end.y + 4.0 if side == Arena.PLAYER else ARENA_RECT.position.y - 4.0
	return Vector2(_wizard_x[side], y)


# --- Input ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if match_state == null:
		return
	if match_state.is_over():
		if event is InputEventScreenTouch and event.pressed:
			_start_match()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			# Drag starts on the player's wizard.
			if event.position.distance_to(wizard_pos(Arena.PLAYER)) <= WIZARD_RADIUS * 2.0:
				_dragging = true
				_drag_x = event.position.x
		elif _dragging:
			_dragging = false
			match_state.request_lane(Arena.PLAYER, lane_at_x(_drag_x))
	elif event is InputEventScreenDrag and _dragging:
		_drag_x = event.position.x


# --- Drawing --------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(720, 1280)), COL_BG)
	if match_state == null:
		_text("spells.json not found", Vector2(40, 640), 32, COL_NPC)
		return
	_draw_arena()
	_draw_wizards()
	_draw_hud()
	_draw_bottom()
	if match_state.is_over():
		_draw_result()


func _draw_arena() -> void:
	var a = match_state.arena
	for lane in a.lanes:
		var r := Rect2(ARENA_RECT.position.x + lane * lane_width() + 4, ARENA_RECT.position.y,
				lane_width() - 8, ARENA_RECT.size.y)
		draw_rect(r, COL_LANE)
		draw_rect(r, COL_LANE_EDGE, false, 2.0)
		for row in a.rows:
			var y := row_center_y(row) + row_height() * 0.5
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), COL_LANE_EDGE, 1.0)
	var mid_y := ARENA_RECT.position.y + ARENA_RECT.size.y * 0.5
	draw_dashed_line(Vector2(ARENA_RECT.position.x, mid_y), Vector2(ARENA_RECT.end.x, mid_y), COL_MIDLINE, 3.0, 14.0)


func _draw_wizards() -> void:
	for side in [Arena.PLAYER, Arena.NPC]:
		var col := COL_PLAYER if side == Arena.PLAYER else COL_NPC
		var w = match_state.wizard(side)
		var pos := wizard_pos(side)
		draw_circle(pos, WIZARD_RADIUS, col)
		if w.lane_cooldown > 0:
			draw_arc(pos, WIZARD_RADIUS + 6, 0, TAU, 32, Color(1, 1, 1, 0.4), 3.0)
	if _dragging:
		var ghost := Vector2(lane_center_x(lane_at_x(_drag_x)), wizard_pos(Arena.PLAYER).y)
		draw_arc(ghost, WIZARD_RADIUS, 0, TAU, 32, COL_PLAYER, 3.0)


func _draw_hud() -> void:
	var p = match_state.wizard(Arena.PLAYER)
	var n = match_state.wizard(Arena.NPC)
	# Opponent HP
	_bar(Rect2(20, 20, 300, 22), float(n.hp) / n.max_hp, COL_NPC)
	_text("Opponent  %d HP" % n.hp, Vector2(330, 39), 22, COL_TEXT)
	# Timer
	var secs := int(ceil(match_state.ticks_remaining() * game_config.get_float("tick_seconds")))
	_text("%d:%02d" % [secs / 60, secs % 60], Vector2(610, 39), 26, COL_TEXT)
	# Player HP and mana
	_bar(Rect2(20, 64, 300, 22), float(p.hp) / p.max_hp, COL_HP)
	_text("You  %d HP" % p.hp, Vector2(330, 83), 22, COL_TEXT)
	_bar(Rect2(20, 104, 680, 28), float(p.mana.current) / p.mana.cap, COL_MANA)
	for i in range(1, p.mana.cap):
		var x: float = 20.0 + 680.0 * i / p.mana.cap
		draw_line(Vector2(x, 104), Vector2(x, 132), Color(0, 0, 0, 0.35), 1.0)
	_text("Mana %d / %d" % [p.mana.current, p.mana.cap], Vector2(30, 126), 20, COL_TEXT)


func _draw_bottom() -> void:
	draw_rect(PAD_RECT, Color("23232f"))
	draw_rect(PAD_RECT, COL_LANE_EDGE, false, 2.0)
	_text("Gesture pad (next milestone)", PAD_RECT.position + Vector2(20, 40), 20, Color(1, 1, 1, 0.4))
	_text("Drag your wizard to change lane", PAD_RECT.position + Vector2(20, 80), 20, Color(1, 1, 1, 0.4))
	draw_rect(BOOK_RECT, Color("23232f"))
	draw_rect(BOOK_RECT, COL_LANE_EDGE, false, 2.0)
	_text("Spellbook", BOOK_RECT.position + Vector2(20, 40), 20, Color(1, 1, 1, 0.4))


func _draw_result() -> void:
	draw_rect(Rect2(0, 520, 720, 200), Color(0, 0, 0, 0.75))
	var label := "Draw"
	match match_state.result:
		MatchState.Result.PLAYER_WINS: label = "You win"
		MatchState.Result.NPC_WINS: label = "You lose"
	_text(label, Vector2(60, 610), 56, COL_TEXT)
	_text("Tap to play again", Vector2(60, 670), 24, COL_TEXT)


func _bar(r: Rect2, fraction: float, col: Color) -> void:
	draw_rect(r, Color(1, 1, 1, 0.08))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(fraction, 0, 1), r.size.y)), col)


func _text(s: String, pos: Vector2, size: int, col: Color) -> void:
	draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
