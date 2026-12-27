class_name PondIcons
extends RefCounted
## The game's symbols, drawn as filled shapes (no pictures, no words): one per species, one per condition, and the
## small marks for what is troubling a species. `draw(canvas, kind, centre, radius, colour, cut)`: `cut` is the
## colour of the background, used for eyes, spirals and other holes.

const SPECIES := ["algae", "plants", "snails", "larvae", "frogs", "fish", "herons"]


static func draw(ci: CanvasItem, kind: String, c: Vector2, r: float, col: Color, cut: Color) -> void:
	match kind:
		"algae": _algae(ci, c, r, col, cut)
		"plants": _plants(ci, c, r, col)
		"snails": _snail(ci, c, r, col, cut)
		"larvae": _dragonfly(ci, c, r, col)
		"frogs": _frog(ci, c, r, col, cut)
		"fish": _fish(ci, c, r, col, cut)
		"herons": _heron(ci, c, r, col)
		"sun": _sun(ci, c, r, col)
		"rain": _rain(ci, c, r, col)
		"warmth": _thermometer(ci, c, r, col, cut)
		"runoff": _runoff(ci, c, r, col)
		"plus": _plus(ci, c, r, col, false)
		"minus": _plus(ci, c, r, col, true)
		"oxygen": _bubbles(ci, c, r, col)
		"food": _bowl(ci, c, r, col)
		"eaten": _jaws(ci, c, r, col)
		"light": _dim(ci, c, r, col, cut)
		"cold": _flake(ci, c, r, col)
		"up": _arrow(ci, c, r, col, -1.0)
		"down": _arrow(ci, c, r, col, 1.0)
		"steady": ci.draw_line(c - Vector2(r * 0.6, 0), c + Vector2(r * 0.6, 0), col, r * 0.3, true)
		"day": _day(ci, c, r, col, cut)


# --- helpers ---------------------------------------------------------------------

static func ellipse(c: Vector2, rx: float, ry: float, angle := 0.0, n := 24) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(angle))
	return out


## A filled shape with a smoothed edge (the polygon itself is not antialiased).
static func fill(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 3:
		return
	ci.draw_colored_polygon(pts, col)
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, col, 1.0, true)


static func blob(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, angle := 0.0) -> void:
	fill(ci, ellipse(c, rx, ry, angle), col)


## A thick curve through points, round at its joints and ends.
static func stroke(ci: CanvasItem, pts: PackedVector2Array, width: float, col: Color) -> void:
	ci.draw_polyline(pts, col, width, true)
	for p in pts:
		ci.draw_circle(p, width * 0.5, col, true, -1.0, true)


static func curve(a: Vector2, b: Vector2, cc: Vector2, n := 10) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		out.append(a.lerp(cc, t).lerp(cc.lerp(b, t), t))
	return out


## A leaf or blade: from `a` to `b` bowed toward `bow`, `w` wide at its widest.
static func blade(a: Vector2, b: Vector2, bow: Vector2, w: float) -> PackedVector2Array:
	var mid := curve(a, b, bow, 12)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in mid.size():
		var t := float(i) / (mid.size() - 1)
		var d := (mid[mini(i + 1, mid.size() - 1)] - mid[maxi(i - 1, 0)]).normalized()
		var n := Vector2(-d.y, d.x)
		var half := w * 0.5 * sin(PI * clampf(t * 0.85 + 0.15, 0.0, 1.0))
		left.append(mid[i] + n * half)
		right.append(mid[i] - n * half)
	right.reverse()
	left.append_array(right)
	return left


# --- species -------------------------------------------------------------------------

static func _algae(ci: CanvasItem, c: Vector2, r: float, col: Color, cut: Color) -> void:
	# a chain of diatom cells and a few loose round cells
	for i in 4:
		var p := c + Vector2(-0.55 + i * 0.36, 0.45 - i * 0.3) * r
		blob(ci, p, r * 0.2, r * 0.13, col, -0.7)
		ci.draw_circle(p, r * 0.05, cut, true, -1.0, true)
	for q: Vector2 in [Vector2(-0.55, -0.4), Vector2(0.55, 0.5), Vector2(-0.1, -0.75), Vector2(0.75, -0.1)]:
		ci.draw_circle(c + q * r, r * 0.12, col, true, -1.0, true)


static func _plants(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var foot := c + Vector2(0, 0.9) * r
	fill(ci, blade(foot, c + Vector2(-0.75, -0.75) * r, c + Vector2(-0.05, -0.3) * r, r * 0.26), col)
	fill(ci, blade(foot, c + Vector2(0.1, -0.95) * r, c + Vector2(0.15, -0.1) * r, r * 0.28), col)
	fill(ci, blade(foot, c + Vector2(0.8, -0.55) * r, c + Vector2(0.25, -0.2) * r, r * 0.24), col)
	fill(ci, blade(foot, c + Vector2(-0.95, 0.05) * r, c + Vector2(-0.45, 0.25) * r, r * 0.2), col)


static func _snail(ci: CanvasItem, c: Vector2, r: float, col: Color, cut: Color) -> void:
	# the foot along the ground, feelers up at the front (right), the shell round over its back
	fill(ci, blade(c + Vector2(-0.9, 0.62) * r, c + Vector2(0.95, 0.58) * r, c + Vector2(0.1, 0.5) * r, r * 0.34), col)
	stroke(ci, PackedVector2Array([c + Vector2(0.72, 0.45) * r, c + Vector2(0.92, -0.05) * r]), r * 0.09, col)
	stroke(ci, PackedVector2Array([c + Vector2(0.62, 0.45) * r, c + Vector2(0.66, -0.02) * r]), r * 0.09, col)
	var sc := c + Vector2(-0.12, -0.05) * r
	blob(ci, sc, r * 0.58, r * 0.55, col)
	var spiral := PackedVector2Array()
	for i in 40:
		var t := float(i) / 39.0
		var a := t * TAU * 2.2
		spiral.append(sc + Vector2(cos(a), sin(a)) * r * (0.06 + 0.42 * t))
	ci.draw_polyline(spiral, cut, r * 0.08, true)


static func _dragonfly(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	# seen from above, flying up-right
	var ang := -0.8
	var along := Vector2(cos(ang), sin(ang))
	var side := Vector2(-along.y, along.x)
	var head := c + along * r * 0.62
	for k: float in [-1.0, 1.0]:
		for front: float in [0.0, 1.0]:
			var root := c + along * r * (0.28 - 0.18 * (1.0 - front))
			var tip := root + side * k * r * 0.85 + along * r * (0.12 if front > 0.5 else -0.12)
			blob(ci, root.lerp(tip, 0.5), r * 0.43, r * 0.13, Color(col, 0.75), (tip - root).angle())
	stroke(ci, PackedVector2Array([c - along * r * 0.95, head]), r * 0.13, col)
	ci.draw_circle(head, r * 0.15, col, true, -1.0, true)


static func _frog(ci: CanvasItem, c: Vector2, r: float, col: Color, cut: Color) -> void:
	# seen from above, facing up
	for k: float in [-1.0, 1.0]:
		stroke(ci, PackedVector2Array([c + Vector2(k * 0.3, 0.2) * r, c + Vector2(k * 0.85, 0.35) * r, c + Vector2(k * 0.55, 0.85) * r, c + Vector2(k * 0.85, 0.95) * r]), r * 0.15, col)
		stroke(ci, PackedVector2Array([c + Vector2(k * 0.25, -0.25) * r, c + Vector2(k * 0.6, -0.35) * r, c + Vector2(k * 0.7, -0.7) * r]), r * 0.12, col)
	blob(ci, c + Vector2(0, 0.15) * r, r * 0.42, r * 0.5, col)
	blob(ci, c + Vector2(0, -0.38) * r, r * 0.36, r * 0.28, col)
	for k: float in [-1.0, 1.0]:
		ci.draw_circle(c + Vector2(k * 0.24, -0.52) * r, r * 0.13, col, true, -1.0, true)
		ci.draw_circle(c + Vector2(k * 0.24, -0.54) * r, r * 0.06, cut, true, -1.0, true)


static func _fish(ci: CanvasItem, c: Vector2, r: float, col: Color, cut: Color) -> void:
	var body := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		var x := lerpf(0.75, -0.55, t)
		body.append(c + Vector2(x, -0.42 * sin(PI * pow(t, 0.8))) * r)
	for i in 25:
		var t := 1.0 - float(i) / 24.0
		var x := lerpf(0.75, -0.55, t)
		body.append(c + Vector2(x, 0.34 * sin(PI * pow(t, 0.8))) * r)
	fill(ci, body, col)
	fill(ci, PackedVector2Array([c + Vector2(-0.45, 0.0) * r, c + Vector2(-0.95, -0.42) * r, c + Vector2(-0.82, 0.0) * r, c + Vector2(-0.95, 0.4) * r]), col)
	fill(ci, PackedVector2Array([c + Vector2(0.05, -0.38) * r, c + Vector2(-0.2, -0.68) * r, c + Vector2(-0.3, -0.33) * r]), col)
	ci.draw_circle(c + Vector2(0.45, -0.08) * r, r * 0.07, cut, true, -1.0, true)


static func _heron(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	# standing, facing right: body, S neck, head and bill, long legs
	fill(ci, blade(c + Vector2(-0.75, 0.15) * r, c + Vector2(0.2, -0.08) * r, c + Vector2(-0.2, 0.3) * r, r * 0.45), col)
	stroke(ci, curve(c + Vector2(0.1, -0.05) * r, c + Vector2(0.15, -0.8) * r, c + Vector2(0.6, -0.45) * r, 12), r * 0.12, col)
	blob(ci, c + Vector2(0.22, -0.8) * r, r * 0.14, r * 0.11, col)
	stroke(ci, PackedVector2Array([c + Vector2(0.3, -0.8) * r, c + Vector2(0.85, -0.74) * r]), r * 0.07, col)
	stroke(ci, PackedVector2Array([c + Vector2(0.1, -0.86) * r, c + Vector2(-0.18, -0.9) * r]), r * 0.04, col)
	for k: float in [0.0, 1.0]:
		var hip := c + Vector2(-0.2 + k * 0.1, 0.25) * r
		stroke(ci, PackedVector2Array([hip, c + Vector2(-0.28 + k * 0.22, 0.6) * r, c + Vector2(-0.2 + k * 0.2, 0.98) * r]), r * 0.06, col)


# --- conditions ----------------------------------------------------------------------

static func _sun(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c, r * 0.42, col, true, -1.0, true)
	for i in 8:
		var d := Vector2.from_angle(TAU * i / 8.0)
		stroke(ci, PackedVector2Array([c + d * r * 0.62, c + d * r * 0.9]), r * 0.13, col)


static func _cloud(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-0.38, 0.05) * r, r * 0.3, col, true, -1.0, true)
	ci.draw_circle(c + Vector2(0.05, -0.15) * r, r * 0.42, col, true, -1.0, true)
	ci.draw_circle(c + Vector2(0.45, 0.07) * r, r * 0.28, col, true, -1.0, true)
	fill(ci, PackedVector2Array([c + Vector2(-0.38, 0.05) * r, c + Vector2(0.45, 0.07) * r, c + Vector2(0.45, 0.35) * r, c + Vector2(-0.38, 0.35) * r]), col)


static func _drop(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var a := -PI * 0.15 + (PI * 1.3) * i / 16.0      # round the bottom, open at the top
		pts.append(c + Vector2(cos(a), sin(a)) * s)
	pts.append(c + Vector2(0, -2.0) * s)
	fill(ci, pts, col)


static func _rain(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_cloud(ci, c + Vector2(0, -0.3) * r, r * 0.95, col)
	for i in 3:
		_drop(ci, c + Vector2(-0.45 + i * 0.45, 0.72 - (i % 2) * 0.12) * r, r * 0.12, col)


static func _thermometer(ci: CanvasItem, c: Vector2, r: float, col: Color, cut: Color) -> void:
	stroke(ci, PackedVector2Array([c + Vector2(0, -0.78) * r, c + Vector2(0, 0.4) * r]), r * 0.34, col)
	ci.draw_circle(c + Vector2(0, 0.55) * r, r * 0.33, col, true, -1.0, true)
	stroke(ci, PackedVector2Array([c + Vector2(0, -0.62) * r, c + Vector2(0, 0.4) * r]), r * 0.1, cut)
	ci.draw_circle(c + Vector2(0, 0.55) * r, r * 0.17, cut, true, -1.0, true)
	for i in 3:
		stroke(ci, PackedVector2Array([c + Vector2(0.28, -0.6 + i * 0.3) * r, c + Vector2(0.45, -0.6 + i * 0.3) * r]), r * 0.07, col)


static func _runoff(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	# a slope of field washing down into the water, grains carried with it
	fill(ci, PackedVector2Array([c + Vector2(-0.95, -0.55) * r, c + Vector2(0.15, 0.2) * r, c + Vector2(0.15, 0.36) * r, c + Vector2(-0.95, 0.36) * r]), col)
	for i in 3:
		var y := 0.5 + i * 0.0
		var wave := PackedVector2Array()
		for k in 9:
			var x := 0.25 + k * 0.085
			wave.append(c + Vector2(x, y + 0.08 * sin(k * 1.6 + i)) * r)
		ci.draw_polyline(wave, col, r * 0.1, true)
		break
	for q: Vector2 in [Vector2(-0.4, -0.55), Vector2(0.05, -0.25), Vector2(0.45, 0.05)]:
		ci.draw_circle(c + q * r, r * 0.1, col, true, -1.0, true)
	_drop(ci, c + Vector2(0.6, -0.45) * r, r * 0.13, col)


# --- marks ---------------------------------------------------------------------------

static func _plus(ci: CanvasItem, c: Vector2, r: float, col: Color, minus: bool) -> void:
	stroke(ci, PackedVector2Array([c - Vector2(r * 0.55, 0), c + Vector2(r * 0.55, 0)]), r * 0.24, col)
	if not minus:
		stroke(ci, PackedVector2Array([c - Vector2(0, r * 0.55), c + Vector2(0, r * 0.55)]), r * 0.24, col)


static func _bubbles(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for b: Vector3 in [Vector3(-0.35, 0.35, 0.36), Vector3(0.35, 0.05, 0.27), Vector3(-0.1, -0.5, 0.22)]:
		ci.draw_arc(c + Vector2(b.x, b.y) * r, b.z * r, 0.0, TAU, 20, col, r * 0.13, true)


static func _bowl(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	# nothing to eat: an empty ring, struck through
	ci.draw_arc(c, r * 0.68, 0.0, TAU, 24, col, r * 0.18, true)
	stroke(ci, PackedVector2Array([c + Vector2(-0.5, 0.5) * r, c + Vector2(0.5, -0.5) * r]), r * 0.18, col)


static func _jaws(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var top := PackedVector2Array()
	for i in 7:
		top.append(c + Vector2(-0.8 + i * 0.267, -0.2 if i % 2 == 0 else 0.25) * r)
	stroke(ci, top, r * 0.16, col)
	ci.draw_arc(c + Vector2(0, -0.1) * r, r * 0.85, PI + 0.4, TAU - 0.4, 16, col, r * 0.14, true)


static func _dim(ci: CanvasItem, c: Vector2, r: float, col: Color, cut: Color) -> void:
	ci.draw_arc(c, r * 0.6, 0.0, TAU, 24, col, r * 0.16, true)
	ci.draw_circle(c + Vector2(r * 0.3, -r * 0.2), r * 0.55, cut, true, -1.0, true)


static func _flake(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for i in 3:
		var d := Vector2.from_angle(PI * i / 3.0 + PI * 0.5) * r * 0.85
		stroke(ci, PackedVector2Array([c - d, c + d]), r * 0.13, col)


static func _arrow(ci: CanvasItem, c: Vector2, r: float, col: Color, dir: float) -> void:
	fill(ci, PackedVector2Array([c + Vector2(0, dir * 0.75) * r, c + Vector2(0.7, -dir * 0.35) * r, c + Vector2(-0.7, -dir * 0.35) * r]), col)


static func _day(ci: CanvasItem, c: Vector2, r: float, col: Color, cut: Color) -> void:
	# a sun half over the horizon
	ci.draw_circle(c + Vector2(0, 0.2) * r, r * 0.45, col, true, -1.0, true)
	ci.draw_rect(Rect2(c + Vector2(-1.0, 0.3) * r, Vector2(2.0, 0.8) * r), cut)
	stroke(ci, PackedVector2Array([c + Vector2(-0.9, 0.3) * r, c + Vector2(0.9, 0.3) * r]), r * 0.12, col)
	for i in 5:
		var d := Vector2.from_angle(PI + PI * (i + 0.5) / 5.0)
		stroke(ci, PackedVector2Array([c + Vector2(0, 0.2) * r + d * r * 0.62, c + Vector2(0, 0.2) * r + d * r * 0.85]), r * 0.1, col)
