extends Node2D
## Prototype view and input. Draws the match state and forwards input as
## requests to MatchState. It never changes gameplay state directly.

const GameConfig = preload("res://scripts/core/game_config.gd")
const MatchState = preload("res://scripts/core/match_state.gd")
const Arena = preload("res://scripts/core/arena.gd")
const GestureRecognizer = preload("res://scripts/input/gesture_recognizer.gd")

# Screen layout (viewport is 720 x 1280, portrait).
const ARENA_RECT := Rect2(60, 190, 600, 710)
const PAD_RECT := Rect2(20, 960, 440, 300)
const BOOK_RECT := Rect2(480, 960, 220, 300)
const WIZARD_RADIUS := 34.0
const MESSAGE_SECONDS := 1.8
const FLASH_SECONDS := 0.35

const COL_BG := Color("1b1b24")
const COL_LANE := Color("2b2b3a")
const COL_LANE_EDGE := Color("44445a")
const COL_MIDLINE := Color("8a6d3b")
const COL_PLAYER := Color("4fa3ff")
const COL_NPC := Color("ff6b5b")
const COL_MANA := Color("5b7cff")
const COL_HP := Color("49d17d")
const COL_TEXT := Color("e8e8f0")
const COL_DIM := Color(1, 1, 1, 0.4)
const COL_HIGHLIGHT := Color("ffd166")
const TYPE_COLORS := {
	"thrall": Color("c8c8a0"),
	"ward": Color("7fd1ff"),
	"orb": Color("c77dff"),
	"hex": Color("ff9f43"),
}
const TOKEN_GLYPHS := {
	"UP": "↑", "DOWN": "↓", "LEFT": "←", "RIGHT": "→",
	"UP_RIGHT": "↗", "UP_LEFT": "↖", "DOWN_RIGHT": "↘", "DOWN_LEFT": "↙",
	"CIRCLE": "circle", "ZIGZAG": "zigzag", "LOOP": "loop",
}

@onready var clock = $TickClock

var game_config
var match_state
var _font: Font
var _wizard_x: Array = [0.0, 0.0]  # drawn x, slides toward the lane centre

# Input state (view only).
enum Touch { NONE, WIZARD, PAD, ARENA, BOOK }
var _touch: int = Touch.NONE
var _drag_x := 0.0
var _stroke := PackedVector2Array()
var _last_tokens: Array = []
var _book_flipped := false

# Feedback (view only).
var _message := ""
var _message_time := 0.0
var _flashes: Array = []  # { lane, side, time }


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
	match_state = MatchState.new(game_config, randi())
	for side in [Arena.PLAYER, Arena.NPC]:
		_wizard_x[side] = lane_center_x(match_state.wizard(side).lane)
	_message = ""
	_flashes.clear()
	clock.running = true


func _on_tick() -> void:
	match_state.tick()
	for e in match_state.events:
		_show_event(e)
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
	_message_time = maxf(0.0, _message_time - delta)
	for f in _flashes:
		f["time"] -= delta
	_flashes = _flashes.filter(func(f): return f["time"] > 0.0)
	queue_redraw()


func _show_event(e: Dictionary) -> void:
	if e["side"] != Arena.PLAYER:
		return
	match e["type"]:
		"gesture_unmatched":
			_say("No spell in your hand for %s" % _glyphs(e["tokens"]))
		"cast_rejected":
			var spell: Dictionary = game_config.spell(e["spell_id"])
			if e["reason"] == "mana":
				_say("%s needs %d mana" % [spell["name"], spell["mana_cost"]])
			else:
				_say("%s is cooling down" % spell["name"])
		"placing":
			_say("Tap your half of the arena to place %s" % game_config.spell(e["spell_id"])["name"])
		"place_rejected":
			_say("Place it in your half")
		"cancelled":
			_say("Cancelled, mana refunded" if e["reason"] == "pad_tap" else "Too slow, mana refunded")
		"live":
			var spell: Dictionary = game_config.spell(e["spell_id"])
			if spell["type"] == "hex":
				_flashes.append({"lane": e["lane"], "side": e["side"], "time": FLASH_SECONDS})
				_say("%s cast (it does damage in the next milestone)" % spell["name"])
			else:
				_message_time = 0.0


func _say(text: String) -> void:
	_message = text
	_message_time = MESSAGE_SECONDS


func _glyphs(tokens: Array) -> String:
	var parts: PackedStringArray = []
	for t in tokens:
		parts.append(TOKEN_GLYPHS.get(t, t))
	return " ".join(parts)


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


func row_at_y(y: float) -> int:
	return int(floor((ARENA_RECT.end.y - y) / row_height()))


func wizard_pos(side: int) -> Vector2:
	var y := ARENA_RECT.end.y + 4.0 if side == Arena.PLAYER else ARENA_RECT.position.y - 4.0
	return Vector2(_wizard_x[side], y)


func page_rect(i: int) -> Rect2:
	return Rect2(BOOK_RECT.position + Vector2(8, 40 + i * 58), Vector2(BOOK_RECT.size.x - 16, 54))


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
			_touch_down(event.position)
		else:
			_touch_up(event.position)
	elif event is InputEventScreenDrag:
		match _touch:
			Touch.WIZARD:
				_drag_x = event.position.x
			Touch.PAD:
				_stroke.append(event.position)


func _touch_down(pos: Vector2) -> void:
	if pos.distance_to(wizard_pos(Arena.PLAYER)) <= WIZARD_RADIUS * 1.5:
		_touch = Touch.WIZARD
		_drag_x = pos.x
	elif PAD_RECT.has_point(pos):
		_touch = Touch.PAD
		_stroke = PackedVector2Array([pos])
	elif BOOK_RECT.has_point(pos):
		_touch = Touch.BOOK
	elif ARENA_RECT.has_point(pos):
		_touch = Touch.ARENA
	else:
		_touch = Touch.NONE


func _touch_up(pos: Vector2) -> void:
	var w = match_state.wizard(Arena.PLAYER)
	match _touch:
		Touch.WIZARD:
			if absf(pos.x - wizard_pos(Arena.PLAYER).x) < lane_width() * 0.3 and w.cast_state == MatchState.Cast.PLACING:
				_place_at(pos)  # a tap on the wizard's own tile while placing
			else:
				match_state.request_lane(Arena.PLAYER, lane_at_x(_drag_x))
		Touch.PAD:
			_stroke.append(pos)
			var tokens := GestureRecognizer.recognize(_stroke)
			if tokens.is_empty():
				# A tap on the pad cancels a placement.
				if w.cast_state == MatchState.Cast.PLACING:
					match_state.request_cancel(Arena.PLAYER)
			else:
				_last_tokens = tokens
				match_state.request_gesture(Arena.PLAYER, tokens)
		Touch.BOOK:
			_book_flipped = not _book_flipped
		Touch.ARENA:
			if w.cast_state == MatchState.Cast.PLACING:
				_place_at(pos)
	_touch = Touch.NONE
	_stroke = PackedVector2Array()


## Snap a tap to a lane and a row. Taps past the middle snap to the
## nearest row of the player's own half.
func _place_at(pos: Vector2) -> void:
	var a = match_state.arena
	var row := clampi(row_at_y(pos.y), 0, a.rows / 2 - 1)
	match_state.request_place(Arena.PLAYER, lane_at_x(pos.x), row)


# --- Drawing --------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(720, 1280)), COL_BG)
	if match_state == null:
		_text("spells.json not found", Vector2(40, 640), 32, COL_NPC)
		return
	_draw_arena()
	_draw_entities()
	_draw_cast_preview()
	_draw_flashes()
	_draw_wizards()
	_draw_hud()
	_draw_pad()
	_draw_book()
	if _message_time > 0.0:
		var alpha := clampf(_message_time / 0.4, 0.0, 1.0)
		var bar := Rect2(ARENA_RECT.position.x, ARENA_RECT.get_center().y - 60, ARENA_RECT.size.x, 40)
		draw_rect(bar, Color(0, 0, 0, 0.7 * alpha))
		_text_centered(_message, bar, 22, Color(COL_TEXT, alpha))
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
	if match_state.wizard(Arena.PLAYER).cast_state == MatchState.Cast.PLACING:
		var pulse := 0.12 + 0.06 * sin(Time.get_ticks_msec() / 150.0)
		draw_rect(Rect2(ARENA_RECT.position.x, mid_y, ARENA_RECT.size.x, ARENA_RECT.end.y - mid_y),
				Color(COL_HIGHLIGHT, pulse))
	draw_dashed_line(Vector2(ARENA_RECT.position.x, mid_y), Vector2(ARENA_RECT.end.x, mid_y), COL_MIDLINE, 3.0, 14.0)


func _tile_rect(lane: int, row: int) -> Rect2:
	var c := Vector2(lane_center_x(lane), row_center_y(row))
	var s := Vector2(lane_width() - 16, row_height() - 6)
	return Rect2(c - s * 0.5, s)


func _draw_entities() -> void:
	for e in match_state.entities:
		var spell: Dictionary = game_config.spell(e["spell_id"])
		var col: Color = TYPE_COLORS.get(e["type"], COL_TEXT)
		var owner_col := COL_PLAYER if e["side"] == Arena.PLAYER else COL_NPC
		var tile := _tile_rect(e["lane"], e["row"])
		match e["type"]:
			"thrall":
				var r := Rect2(tile.get_center() - Vector2(18, 18), Vector2(36, 36))
				draw_rect(r, col)
				draw_rect(r, owner_col, false, 3.0)
			"ward":
				var span := int(spell["effect"].get("covers_lanes", 1))
				var first: int = match_state.arena.clamp_lane(e["lane"] - span / 2)
				var last: int = match_state.arena.clamp_lane(e["lane"] + span / 2)
				var left := _tile_rect(first, e["row"])
				var right := _tile_rect(last, e["row"])
				var r := Rect2(left.position + Vector2(0, tile.size.y * 0.25),
						Vector2(right.end.x - left.position.x, tile.size.y * 0.5))
				draw_rect(r, col)
				draw_rect(r, owner_col, false, 3.0)
			"orb":
				var radius := float(spell["effect"].get("radius_tiles", 1))
				draw_circle(tile.get_center(), row_height() * (radius + 0.5), Color(col, 0.18))
				draw_circle(tile.get_center(), 16, col)
				draw_arc(tile.get_center(), 16, 0, TAU, 24, owner_col, 3.0)
		_text_centered(spell["name"], Rect2(tile.position + Vector2(0, tile.size.y - 2), Vector2(tile.size.x, 14)), 12, COL_TEXT)


func _draw_cast_preview() -> void:
	var w = match_state.wizard(Arena.PLAYER)
	if w.cast_state != MatchState.Cast.WINDUP:
		return
	var spell: Dictionary = game_config.spell(w.cast_spell)
	var col: Color = TYPE_COLORS.get(spell["type"], COL_TEXT)
	var tile := _tile_rect(w.cast_lane, w.cast_row)
	var total := float(spell["windup_ticks"])
	var progress: float = 1.0 - (w.cast_ticks - clock.alpha()) / maxf(total, 1.0)
	draw_rect(tile, Color(col, 0.25))
	draw_rect(Rect2(tile.position, Vector2(tile.size.x * clampf(progress, 0, 1), 4)), col)
	draw_rect(tile, col, false, 2.0)


func _draw_flashes() -> void:
	for f in _flashes:
		var x := lane_center_x(f["lane"])
		var a: float = f["time"] / FLASH_SECONDS
		draw_line(Vector2(x, ARENA_RECT.end.y), Vector2(x, ARENA_RECT.position.y), Color(TYPE_COLORS["hex"], a), 10.0)


func _draw_wizards() -> void:
	for side in [Arena.PLAYER, Arena.NPC]:
		var col := COL_PLAYER if side == Arena.PLAYER else COL_NPC
		var w = match_state.wizard(side)
		var pos := wizard_pos(side)
		draw_circle(pos, WIZARD_RADIUS, col)
		if w.lane_cooldown > 0:
			draw_arc(pos, WIZARD_RADIUS + 6, 0, TAU, 32, Color(1, 1, 1, 0.4), 3.0)
	if _touch == Touch.WIZARD:
		var ghost := Vector2(lane_center_x(lane_at_x(_drag_x)), wizard_pos(Arena.PLAYER).y)
		draw_arc(ghost, WIZARD_RADIUS, 0, TAU, 32, COL_PLAYER, 3.0)


func _draw_hud() -> void:
	var p = match_state.wizard(Arena.PLAYER)
	var n = match_state.wizard(Arena.NPC)
	_bar(Rect2(20, 20, 300, 22), float(n.hp) / n.max_hp, COL_NPC)
	_text("Opponent  %d HP" % n.hp, Vector2(330, 39), 22, COL_TEXT)
	var secs := int(ceil(match_state.ticks_remaining() * game_config.get_float("tick_seconds")))
	_text("%d:%02d" % [secs / 60, secs % 60], Vector2(610, 39), 26, COL_TEXT)
	_bar(Rect2(20, 64, 300, 22), float(p.hp) / p.max_hp, COL_HP)
	_text("You  %d HP" % p.hp, Vector2(330, 83), 22, COL_TEXT)
	_bar(Rect2(20, 104, 680, 28), float(p.mana.current) / p.mana.cap, COL_MANA)
	for i in range(1, p.mana.cap):
		var x: float = 20.0 + 680.0 * i / p.mana.cap
		draw_line(Vector2(x, 104), Vector2(x, 132), Color(0, 0, 0, 0.35), 1.0)
	_text("Mana %d / %d" % [p.mana.current, p.mana.cap], Vector2(30, 126), 20, COL_TEXT)


func _draw_pad() -> void:
	var w = match_state.wizard(Arena.PLAYER)
	var placing: bool = w.cast_state == MatchState.Cast.PLACING
	draw_rect(PAD_RECT, Color("23232f"))
	draw_rect(PAD_RECT, COL_HIGHLIGHT if placing else COL_LANE_EDGE, false, 2.0)
	var hint := "Tap here to cancel" if placing else "Draw a spell here"
	_text(hint, PAD_RECT.position + Vector2(16, 30), 20, COL_DIM)
	if not _last_tokens.is_empty():
		_text("Last: %s" % _glyphs(_last_tokens), PAD_RECT.position + Vector2(16, PAD_RECT.size.y - 16), 20, COL_DIM)
	if _stroke.size() >= 2:
		draw_polyline(_stroke, COL_HIGHLIGHT, 6.0, true)


func _draw_book() -> void:
	var w = match_state.wizard(Arena.PLAYER)
	draw_rect(BOOK_RECT, Color("23232f"))
	draw_rect(BOOK_RECT, COL_LANE_EDGE, false, 2.0)
	if _book_flipped:
		_text("Next page", BOOK_RECT.position + Vector2(12, 30), 20, COL_DIM)
		_draw_page(page_rect(0), w.hand.next_in_reserve(), w, false)
		_text("Tap to flip back", BOOK_RECT.position + Vector2(12, BOOK_RECT.size.y - 14), 16, COL_DIM)
		return
	_text("Spellbook", BOOK_RECT.position + Vector2(12, 30), 20, COL_DIM)
	for i in w.hand.pages.size():
		var casting: bool = w.cast_state != MatchState.Cast.IDLE and w.cast_page == i
		_draw_page(page_rect(i), w.hand.pages[i], w, casting)
	_text("Tap to see next", BOOK_RECT.position + Vector2(12, BOOK_RECT.size.y - 14), 16, COL_DIM)


func _draw_page(r: Rect2, spell_id: String, w, casting: bool) -> void:
	if spell_id == "":
		return
	var spell: Dictionary = game_config.spell(spell_id)
	var col: Color = TYPE_COLORS.get(spell["type"], COL_TEXT)
	var usable: bool = w.mana.current >= int(spell["mana_cost"]) and not w.is_on_cooldown(spell_id)
	var alpha := 1.0 if usable or casting else 0.45
	draw_rect(r, Color(col, 0.18 * alpha))
	draw_rect(r, COL_HIGHLIGHT if casting else Color(col, alpha), false, 3.0 if casting else 1.5)
	_text(spell["name"], r.position + Vector2(8, 22), 17, Color(COL_TEXT, alpha))
	_text(_glyphs(spell["gesture"]), r.position + Vector2(8, 46), 20, Color(col, alpha))
	_text("%d" % spell["mana_cost"], Vector2(r.end.x - 30, r.position.y + 22), 18, Color(COL_MANA.lightened(0.3), alpha))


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


func _text_centered(s: String, r: Rect2, size: int, col: Color) -> void:
	draw_string(_font, Vector2(r.position.x, r.get_center().y + size * 0.35), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size, col)
