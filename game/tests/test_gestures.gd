extends "res://tests/test_case.gd"

const GR = preload("res://scripts/input/gesture_recognizer.gd")


func _line(points: Array) -> PackedVector2Array:
	# Builds a dense stroke through the given corner points.
	var out := PackedVector2Array()
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		for s in 20:
			out.append(a.lerp(b, s / 20.0))
	out.append(points[points.size() - 1])
	return out


func _circle(center: Vector2, r: float, start_deg: float, sweep_deg: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 61:
		var a := deg_to_rad(start_deg + sweep_deg * i / 60.0)
		out.append(center + Vector2(cos(a), sin(a)) * r)
	return out


func test_eight_directions() -> void:
	var c := Vector2(200, 200)
	var cases := {
		"UP": Vector2(0, -100), "DOWN": Vector2(0, 100),
		"LEFT": Vector2(-100, 0), "RIGHT": Vector2(100, 0),
		"UP_RIGHT": Vector2(80, -80), "UP_LEFT": Vector2(-80, -80),
		"DOWN_RIGHT": Vector2(80, 80), "DOWN_LEFT": Vector2(-80, 80),
	}
	for name in cases:
		check_eq(GR.recognize(_line([c, c + cases[name]])), [name], name)


func test_slightly_off_axis_still_cardinal() -> void:
	check_eq(GR.recognize(_line([Vector2(200, 300), Vector2(215, 180)])), ["UP"])


func test_tap_is_empty() -> void:
	check_eq(GR.recognize(_line([Vector2(10, 10), Vector2(14, 12)])), [])


func test_two_part_gestures() -> void:
	check_eq(GR.recognize(_line([Vector2(200, 100), Vector2(200, 250), Vector2(200, 120)])), ["DOWN", "UP"])
	check_eq(GR.recognize(_line([Vector2(300, 200), Vector2(150, 200), Vector2(290, 200)])), ["LEFT", "RIGHT"])


func test_circle() -> void:
	check_eq(GR.recognize(_circle(Vector2(200, 200), 70, 0, 350)), ["CIRCLE"], "clockwise")
	check_eq(GR.recognize(_circle(Vector2(200, 200), 70, 90, -355)), ["CIRCLE"], "counter-clockwise")


func test_loop() -> void:
	# A pigtail: come in from the left, curl a full turn, carry on to the right.
	var pts := _line([Vector2(40, 200), Vector2(200, 200)])
	pts.append_array(_circle(Vector2(200, 150), 50, 90, -360))
	pts.append_array(_line([Vector2(200, 200), Vector2(360, 200)]))
	check_eq(GR.recognize(pts), ["LOOP"])


func test_zigzag() -> void:
	var pts := _line([Vector2(100, 100), Vector2(200, 160), Vector2(100, 220), Vector2(200, 280)])
	check_eq(GR.recognize(pts), ["ZIGZAG"])


func test_every_spell_gesture_is_recognisable() -> void:
	# Each spell's gesture in spells.json must be either one shape token or
	# valid direction tokens, so the pad can produce it.
	var shapes := ["CIRCLE", "ZIGZAG", "LOOP"]
	for spell in real_config().spells:
		var g: Array = spell["gesture"]
		if g.size() == 1 and g[0] in shapes:
			continue
		for t in g:
			check(t in GR.DIRECTIONS, "%s has unknown token %s" % [spell["id"], t])


func test_gestures_are_unique() -> void:
	var seen := {}
	for spell in real_config().spells:
		var key := ",".join(PackedStringArray(spell["gesture"]))
		check(not seen.has(key), "%s and %s share gesture %s" % [spell["id"], seen.get(key, ""), key])
		seen[key] = spell["id"]
