class_name PondHud
extends Control
## The controls, all on screen, phone first (portrait): a tray at the bottom with a card for every species (its
## symbol, how many, rising or falling, and a mark for what troubles it), the chosen species' graph between a
## take-away and an add button, and the four conditions as sliders. Symbols, numbers and no words.

signal add_pressed(species: int)
signal remove_pressed(species: int)
signal condition_changed(key: String, value: float)

const FONT := preload("res://fonts/Fredoka.ttf")

# the look: dark pond-water glass, cream marks, a colour per species
const INK := Color(0.96, 0.93, 0.84)
const INK_DIM := Color(0.96, 0.93, 0.84, 0.55)
const GLASS := Color(0.05, 0.13, 0.13, 0.86)
const CARD := Color(0.1, 0.22, 0.21, 0.92)
const CARD_ON := Color(0.16, 0.32, 0.3, 1.0)
const WELL := Color(0.03, 0.09, 0.09, 0.9)
const RISE := Color(0.62, 0.86, 0.45)
const FALL := Color(0.95, 0.5, 0.38)
const WARN := Color(0.98, 0.72, 0.3)
const HUE := [
	Color(0.78, 0.86, 0.36),   # algae
	Color(0.36, 0.74, 0.5),    # plants
	Color(0.86, 0.62, 0.38),   # snails
	Color(0.42, 0.74, 0.95),   # larvae (their dragonflies)
	Color(0.56, 0.82, 0.3),    # frogs
	Color(0.98, 0.78, 0.32),   # fish
	Color(0.72, 0.76, 0.86),   # herons
]
const CONDITIONS := ["sun", "rain", "warmth", "runoff"]
const COND_HUE := {
	"sun": Color(1.0, 0.82, 0.35),
	"rain": Color(0.5, 0.75, 0.98),
	"warmth": Color(0.98, 0.52, 0.38),
	"runoff": Color(0.72, 0.6, 0.38),
}
const STRESS_MARK := ["", "food", "oxygen", "eaten", "light", "cold", ""]

var model: PondModel
var selected := PondModel.FISH
var tray: Control
## The tray is drawn into its own picture (a SubViewport), re-made only when something on it changes: drawn
## straight onto the screen its many code-drawn shapes cost ~520 draw calls every frame (each polygon is a call).
var holder: SubViewportContainer
var tray_view: SubViewport
var cards: Array = []
var graph: Control
var add_button: Control
var remove_button: Control
var sliders := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder = SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	var premult := CanvasItemMaterial.new()
	premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA   # the picture is drawn over a clear background
	holder.material = premult
	add_child(holder)
	tray_view = SubViewport.new()
	tray_view.transparent_bg = true
	tray_view.disable_3d = true
	tray_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	holder.add_child(tray_view)
	tray = Tray.new()
	tray.mouse_filter = Control.MOUSE_FILTER_STOP
	tray_view.add_child(tray)
	for s in PondModel.SPECIES:
		var c := Card.new()
		c.hud = self
		c.species = s
		tray.add_child(c)
		cards.append(c)
	graph = Graph.new()
	graph.hud = self
	tray.add_child(graph)
	remove_button = RoundButton.new()
	remove_button.glyph = "minus"
	remove_button.pressed.connect(func() -> void: remove_pressed.emit(selected))
	tray.add_child(remove_button)
	add_button = RoundButton.new()
	add_button.glyph = "plus"
	add_button.pressed.connect(func() -> void: add_pressed.emit(selected))
	tray.add_child(add_button)
	for k in CONDITIONS:
		var sl := CondSlider.new()
		sl.key = k
		sl.changed.connect(func(v: float) -> void: condition_changed.emit(k, v))
		tray.add_child(sl)
		sliders[k] = sl
	for c: CanvasItem in [tray] + tray.get_children():
		c.draw.connect(_retake)
	tray_view.size_changed.connect(_retake)
	resized.connect(_layout)
	_layout()


## Makes the tray's picture again this frame (called whenever any part of it redraws).
func _retake() -> void:
	tray_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Where a part of the tray is on screen (the tray is drawn in its own picture).
func screen_rect(part: Control) -> Rect2:
	var r := part.get_global_rect()
	r.position += holder.get_global_rect().position
	return r


func bind(new_model: PondModel) -> void:
	model = new_model
	for k in CONDITIONS:
		sliders[k].value = model.get(k)
	refresh()


func select(species: int) -> void:
	selected = species
	refresh()


func refresh() -> void:
	for c in cards:
		c.queue_redraw()
	graph.queue_redraw()
	add_button.tint = HUE[selected]
	remove_button.tint = HUE[selected]
	add_button.queue_redraw()
	remove_button.queue_redraw()


## The share of the screen's height the tray covers (the camera lifts the diorama above it).
func tray_share() -> float:
	return tray.size.y / maxf(size.y, 1.0)


func _layout() -> void:
	var w := size.x
	var pad := 14.0
	var tray_h := 520.0
	# as wide as a portrait screen at most: on a landscape or desktop screen it sits bottom middle
	var tw := minf(w - pad * 2.0, 720.0 - pad * 2.0)
	holder.position = Vector2((w - tw) * 0.5, size.y - tray_h - pad)
	holder.size = Vector2(tw, tray_h)
	tray.position = Vector2.ZERO
	tray.size = Vector2(tw, tray_h)
	var inner := tray.size.x - 28.0
	var gap := 8.0
	var cw := (inner - gap * 6.0) / 7.0
	for i in cards.size():
		cards[i].position = Vector2(14.0 + i * (cw + gap), 16.0)
		cards[i].size = Vector2(cw, 132.0)
	var btn := 104.0
	remove_button.position = Vector2(14.0, 170.0)
	remove_button.size = Vector2(btn, btn)
	add_button.position = Vector2(tray.size.x - 14.0 - btn, 170.0)
	add_button.size = Vector2(btn, btn)
	graph.position = Vector2(14.0 + btn + 12.0, 164.0)
	graph.size = Vector2(inner - btn * 2.0 - 24.0, 116.0)
	var sw := (inner - 16.0) / 2.0
	for i in CONDITIONS.size():
		var sl: Control = sliders[CONDITIONS[i]]
		sl.position = Vector2(14.0 + (i % 2) * (sw + 16.0), 300.0 + (i / 2) * 104.0)
		sl.size = Vector2(sw, 92.0)


static func short_number(v: float) -> String:
	if v >= 1000.0:
		return "%.1fk" % (v / 1000.0)
	return str(int(round(v)))


static func amount_text(m: PondModel, s: int) -> String:
	if s == PondModel.ALGAE or s == PondModel.PLANTS:
		return "%d%%" % int(round(m.amount[s]))
	return short_number(m.amount[s])


# --- parts ---------------------------------------------------------------------------

class Tray extends Control:
	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = PondHud.GLASS
		sb.set_corner_radius_all(34)
		sb.border_color = Color(1, 1, 1, 0.06)
		sb.set_border_width_all(2)
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		# the line between the species and the conditions
		draw_line(Vector2(30, 290), Vector2(size.x - 30, 290), Color(1, 1, 1, 0.07), 2.0, true)


class Card extends Control:
	var hud: PondHud
	var species := 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hud.select(species)
			accept_event()

	func _draw() -> void:
		var on := hud.selected == species
		var hue: Color = PondHud.HUE[species]
		var sb := StyleBoxFlat.new()
		sb.bg_color = PondHud.CARD_ON if on else PondHud.CARD
		sb.set_corner_radius_all(22)
		sb.anti_aliasing = true
		if on:
			sb.border_color = hue
			sb.set_border_width_all(4)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var m := hud.model
		var gone := m != null and m.amount[species] <= 0.0
		var col := hue if not gone else Color(hue, 0.3)
		PondIcons.draw(self, PondIcons.SPECIES[species], Vector2(size.x * 0.5, 50.0), 30.0, col, sb.bg_color)
		if m == null:
			return
		var text := PondHud.amount_text(m, species)
		var fs := 26
		var tw := PondHud.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(PondHud.FONT, Vector2((size.x - tw) * 0.5, 116.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PondHud.INK if not gone else PondHud.INK_DIM)
		if gone:
			return
		var r: float = m.rate[species]
		var mark := "steady"
		var mc := PondHud.INK_DIM
		if r > 0.01:
			mark = "up"
			mc = PondHud.RISE
		elif r < -0.01:
			mark = "down"
			mc = PondHud.FALL
		PondIcons.draw(self, mark, Vector2(size.x - 18.0, 19.0), 10.0, mc, sb.bg_color)
		var why: String = PondHud.STRESS_MARK[m.stress[species]]
		if why != "":
			draw_circle(Vector2(18.0, 18.0), 13.0, PondHud.WARN, true, -1.0, true)
			PondIcons.draw(self, why, Vector2(18.0, 18.0), 8.5, PondHud.WELL, PondHud.WARN)


class Graph extends Control:
	var hud: PondHud

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = PondHud.WELL
		sb.set_corner_radius_all(20)
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var m := hud.model
		if m == null:
			return
		var s := hud.selected
		var hue: Color = PondHud.HUE[s]
		PondIcons.draw(self, PondIcons.SPECIES[s], Vector2(40.0, 40.0), 24.0, hue, sb.bg_color)
		var text := PondHud.amount_text(m, s)
		draw_string(PondHud.FONT, Vector2(18.0, size.y - 18.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, PondHud.INK)
		var h: PackedFloat32Array = m.history[s]
		if h.size() < 2:
			return
		var top := 1.0
		for v in h:
			top = maxf(top, v)
		var area := Rect2(Vector2(92.0, 14.0), Vector2(size.x - 106.0, size.y - 28.0))
		var pts := PackedVector2Array()
		var n := PondModel.HISTORY
		for i in h.size():
			var x := area.position.x + area.size.x * float(n - h.size() + i) / float(n - 1)
			var y := area.end.y - area.size.y * h[i] / (top * 1.1)
			pts.append(Vector2(x, y))
		var under := pts.duplicate()
		under.append(Vector2(pts[-1].x, area.end.y))
		under.append(Vector2(pts[0].x, area.end.y))
		draw_colored_polygon(under, Color(hue, 0.18))
		draw_polyline(pts, hue, 4.0, true)
		draw_circle(pts[-1], 6.0, hue, true, -1.0, true)


class RoundButton extends Control:
	signal pressed
	var glyph := "plus"
	var tint := Color.WHITE
	var _down := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_down = true
				pressed.emit()
			else:
				_down = false
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, tint if _down else Color(tint, 0.9), true, -1.0, true)
		draw_circle(c, r - 5.0, PondHud.WELL if not _down else Color(tint, 0.6), true, -1.0, true)
		PondIcons.draw(self, glyph, c, r * 0.55, tint if not _down else PondHud.WELL, PondHud.WELL)


class CondSlider extends Control:
	signal changed(value: float)
	var key := "sun"
	var value := 0.5:
		set(v):
			value = clampf(v, 0.0, 1.0)
			queue_redraw()
	var _held := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _track() -> Rect2:
		return Rect2(Vector2(78.0, size.y * 0.5 - 9.0), Vector2(size.x - 78.0 - 26.0, 18.0))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_held = e.pressed
			if e.pressed:
				_set_from(e.position.x)
			accept_event()
		elif e is InputEventMouseMotion and _held:
			_set_from(e.position.x)
			accept_event()

	func _set_from(x: float) -> void:
		var t := _track()
		value = (x - t.position.x) / t.size.x
		changed.emit(value)

	func _draw() -> void:
		var hue: Color = PondHud.COND_HUE[key]
		var sb := StyleBoxFlat.new()
		sb.bg_color = PondHud.CARD
		sb.set_corner_radius_all(22)
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		PondIcons.draw(self, key, Vector2(40.0, size.y * 0.5), 24.0, hue, sb.bg_color)
		var t := _track()
		var well := StyleBoxFlat.new()
		well.bg_color = PondHud.WELL
		well.set_corner_radius_all(9)
		well.anti_aliasing = true
		draw_style_box(well, t)
		var filled := Rect2(t.position, Vector2(maxf(t.size.x * value, 18.0), t.size.y))
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(hue, 0.85)
		fill.set_corner_radius_all(9)
		fill.anti_aliasing = true
		draw_style_box(fill, filled)
		var knob := Vector2(t.position.x + t.size.x * value, t.get_center().y)
		draw_circle(knob, 21.0, PondHud.INK, true, -1.0, true)
		draw_circle(knob, 13.0, hue, true, -1.0, true)
