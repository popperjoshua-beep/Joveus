extends RefCounted
## Turns one finger stroke into gesture tokens.
##
## Output is either one shape token (["CIRCLE"], ["ZIGZAG"], ["LOOP"]) or a
## list of direction tokens such as ["DOWN", "UP"]. An empty list means the
## stroke was too short (a tap) or could not be read.
##
## Points are in screen space (y grows downward).
##
## Shapes, as the prototype defines them:
## - CIRCLE: the stroke turns through roughly a full turn and ends near its start.
## - LOOP:   the stroke turns through roughly a full turn, crosses itself, and
##           ends away from its start (a curl or pigtail).
## - ZIGZAG: three or more straight segments, each a sharp turn from the last.
## Everything else is split into straight segments and each one snapped to
## one of eight directions.

const DIRECTIONS := ["RIGHT", "UP_RIGHT", "UP", "UP_LEFT", "LEFT", "DOWN_LEFT", "DOWN", "DOWN_RIGHT"]

## Strokes shorter than this (in pixels) are taps, not gestures.
const MIN_STROKE_LENGTH := 40.0
const RESAMPLE_STEP := 6.0
## Total turning (degrees) that makes a stroke a CIRCLE or LOOP.
const FULL_TURN_DEGREES := 280.0
## End-to-start distance, as a fraction of the stroke's size, that counts as closed.
const CLOSED_FRACTION := 0.35
## Simplification tolerance, as a fraction of the stroke's size.
const SIMPLIFY_FRACTION := 0.18
## Segments shorter than this fraction of the stroke are ignored as wobble.
const MIN_SEGMENT_FRACTION := 0.15
## A turn sharper than this (degrees) counts as a zigzag corner.
const ZIGZAG_TURN_DEGREES := 100.0


static func recognize(raw_points: PackedVector2Array) -> Array:
	var pts := _resample(raw_points, RESAMPLE_STEP)
	if pts.size() < 2 or _length(pts) < MIN_STROKE_LENGTH:
		return []
	var size := _stroke_size(pts)

	var turning := absf(_total_turning_degrees(pts))
	if turning >= FULL_TURN_DEGREES:
		var closed := pts[0].distance_to(pts[pts.size() - 1]) <= size * CLOSED_FRACTION
		if closed:
			return ["CIRCLE"]
		if _self_intersects(pts):
			return ["LOOP"]

	var corners := _simplify(pts, size * SIMPLIFY_FRACTION)
	corners = _drop_short_segments(corners, _length(pts) * MIN_SEGMENT_FRACTION)
	if corners.size() >= 4 and _all_turns_sharp(corners):
		return ["ZIGZAG"]

	var tokens: Array = []
	for i in range(corners.size() - 1):
		var token := direction_token(corners[i + 1] - corners[i])
		if tokens.is_empty() or tokens[tokens.size() - 1] != token:
			tokens.append(token)
	return tokens


## Snaps a screen-space vector to one of the eight direction tokens.
static func direction_token(v: Vector2) -> String:
	var angle := atan2(-v.y, v.x)  # flip y so UP is positive
	var idx := int(round(angle / (PI / 4.0)))
	idx = posmod(idx, 8)
	return DIRECTIONS[idx]


# --- helpers ---------------------------------------------------------------

static func _length(pts: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	return total


static func _stroke_size(pts: PackedVector2Array) -> float:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return maxf(r.size.length(), 1.0)


static func _resample(pts: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.is_empty():
		return out
	out.append(pts[0])
	var last := pts[0]
	for i in range(1, pts.size()):
		var p := pts[i]
		while last.distance_to(p) >= step:
			last = last.move_toward(p, step)
			out.append(last)
	if out[out.size() - 1] != pts[pts.size() - 1] and last.distance_to(pts[pts.size() - 1]) > step * 0.5:
		out.append(pts[pts.size() - 1])
	return out


static func _total_turning_degrees(pts: PackedVector2Array) -> float:
	var total := 0.0
	var prev := Vector2.ZERO
	for i in range(1, pts.size()):
		var d := pts[i] - pts[i - 1]
		if d.length() < 0.001:
			continue
		if prev != Vector2.ZERO:
			total += prev.angle_to(d)
		prev = d
	return rad_to_deg(total)


static func _self_intersects(pts: PackedVector2Array) -> bool:
	var n := pts.size()
	for i in range(n - 1):
		for j in range(i + 2, n - 1):
			if Geometry2D.segment_intersects_segment(pts[i], pts[i + 1], pts[j], pts[j + 1]) != null:
				return true
	return false


## Ramer-Douglas-Peucker simplification. Returns the corner points.
static func _simplify(pts: PackedVector2Array, epsilon: float) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var a := pts[0]
	var b := pts[pts.size() - 1]
	var max_dist := -1.0
	var index := 0
	for i in range(1, pts.size() - 1):
		var d := pts[i].distance_to(Geometry2D.get_closest_point_to_segment(pts[i], a, b))
		if d > max_dist:
			max_dist = d
			index = i
	if max_dist <= epsilon:
		return PackedVector2Array([a, b])
	var left := _simplify(pts.slice(0, index + 1), epsilon)
	var right := _simplify(pts.slice(index), epsilon)
	left.remove_at(left.size() - 1)
	left.append_array(right)
	return left


static func _drop_short_segments(corners: PackedVector2Array, min_len: float) -> PackedVector2Array:
	if corners.size() <= 2:
		return corners
	var out := PackedVector2Array([corners[0]])
	for i in range(1, corners.size() - 1):
		if out[out.size() - 1].distance_to(corners[i]) >= min_len:
			out.append(corners[i])
	var end := corners[corners.size() - 1]
	if out.size() > 1 and out[out.size() - 1].distance_to(end) < min_len:
		out.remove_at(out.size() - 1)
	out.append(end)
	return out


static func _all_turns_sharp(corners: PackedVector2Array) -> bool:
	for i in range(1, corners.size() - 1):
		var d1 := corners[i] - corners[i - 1]
		var d2 := corners[i + 1] - corners[i]
		if rad_to_deg(absf(d1.angle_to(d2))) < ZIGZAG_TURN_DEGREES:
			return false
	return true
