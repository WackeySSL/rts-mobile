class_name BriefingMap
extends Control
## The mission briefing's map labels (plan row P709, Michael's "ret" of 2026-12-01), drawn over the
## briefing's quiet map picture (`MapPreview.quiet`, the starts left out) so a first look tells
## where you start, where you go and what the picture is:
## - each start is a pin in its team colour with an ink edge and a tag ("YOU", "ENEMY") on an ink
##   plate beside it: shape and word, not colour alone;
## - each place an objective sends you to is a light numbered badge (`draw_badge`); the briefing's
##   list puts the same number in front of that objective's line (`NumberBadge`);
## - a dashed line runs from your start to badge 1, the first primary place.
## Nothing hides another: a tag takes the side of its pin that leaves the badges' places free
## (`tag_plates`; right first), then a badge that would still overlap a pin, a tag or an earlier
## badge (two objectives on one area, a place at a start) moves to the nearest point where it
## stands free (`badge_points`), and the route ends at badge 1 where it stands.
## Pins and badges are `PIN_DP` in radius (28 dp across) and the numbers and tags are at the theme's
## body size, at every screen size. It lives in game/view beside MapPreview: its colours are the
## map's and the teams'. It takes no touch.

const PIN_DP: float = 14.0
const EDGE_DP: float = 2.0
const LINE_DP: float = 3.0
const DASH_DP: float = 10.0
const TAG_PAD_DP: float = 4.0
const STEPS_MAX: int = 4  ## Badge-widths a crowded badge may step from its place.
const INK: Color = MapPreview.INK
const LIGHT: Color = MissionMarkers.COLOUR

## The map's size in tiles; the picture keeps its aspect, centred.
var cells: Vector2i = Vector2i.ONE
## The starts, yours first: {"cell": Vector2 (tiles, the cell's centre), "colour": Color,
## "tag": String}.
var starts: Array[Dictionary] = []
## The numbered places: {"cell": Vector2 (tiles), "number": int}.
var places: Array[Dictionary] = []
## The place the dashed line runs to from your start (badge 1's first), or -1 for none.
var route_to: int = -1


func _init() -> void:
	name = &"BriefingMap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


## Where the picture stands inside this control (its aspect kept, centred), local px.
func picture_rect() -> Rect2:
	var aspect: float = float(cells.x) / float(maxi(cells.y, 1))
	var fit: Vector2 = Vector2(size.x, size.x / aspect)
	if fit.y > size.y:
		fit = Vector2(size.y * aspect, size.y)
	return Rect2((size - fit) * 0.5, fit)


## The local px of map point `cell` (tiles).
func to_px(cell: Vector2) -> Vector2:
	var picture: Rect2 = picture_rect()
	return picture.position + cell / Vector2(cells) * picture.size


func _draw() -> void:
	var dp: float = UiScale.dp(1.0)
	var font: Font = get_theme_font(&"font", &"Label")
	var font_size: int = get_theme_font_size(&"font_size", &"Label")
	var plates: Array[Rect2] = tag_plates(font, font_size)
	var points: PackedVector2Array = badge_points(font, font_size)
	if route_to >= 0 and route_to < places.size() and not starts.is_empty():
		var from: Vector2 = to_px(starts[0]["cell"])
		var to: Vector2 = points[route_to]
		draw_dashed_line(from, to, INK, (LINE_DP + EDGE_DP * 2.0) * dp, DASH_DP * dp)
		draw_dashed_line(from, to, LIGHT, LINE_DP * dp, DASH_DP * dp)
	for index: int in places.size():
		var number: String = str(places[index]["number"])
		draw_badge(self, points[index], PIN_DP * dp, number, font, font_size)
	for index: int in starts.size():
		var start: Dictionary = starts[index]
		_draw_pin(
			to_px(start["cell"]), start["colour"], start["tag"], plates[index], font, font_size
		)


## A start: the pin, and its tag on `plate`.
func _draw_pin(
	at: Vector2, colour: Color, tag: String, plate: Rect2, font: Font, font_size: int
) -> void:
	var dp: float = UiScale.dp(1.0)
	var radius: float = PIN_DP * dp
	draw_circle(at, radius + EDGE_DP * dp, INK)
	draw_circle(at, radius, colour)
	draw_circle(at, radius * 0.35, INK)
	var pad: float = TAG_PAD_DP * dp
	draw_rect(plate, INK)
	var baseline: float = plate.position.y + pad + font.get_ascent(font_size)
	draw_string(font, Vector2(plate.position.x + pad, baseline), tag, 0, -1.0, font_size, LIGHT)


## The tag's plate beside the pin at `at`, on its right (`right`) or its left.
func _plate(at: Vector2, tag: String, font: Font, font_size: int, right: bool) -> Rect2:
	var dp: float = UiScale.dp(1.0)
	var radius: float = PIN_DP * dp
	var pad: float = TAG_PAD_DP * dp
	var text: Vector2 = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var plate: Rect2 = Rect2(
		at + Vector2(radius + pad, -text.y * 0.5 - pad), text + Vector2.ONE * pad * 2.0
	)
	if not right:
		plate.position.x = at.x - radius - pad - plate.size.x
	return plate


## Each start's tag plate: on the side of its pin that stays inside this control and covers no
## badge's place and no earlier tag (right first); where neither side is clear, the side inside.
func tag_plates(font: Font, font_size: int) -> Array[Rect2]:
	var radius: float = UiScale.dp(PIN_DP + EDGE_DP)
	var homes: PackedVector2Array = PackedVector2Array()
	for place: Dictionary in places:
		homes.append(to_px(place["cell"]))
	var bounds: Rect2 = Rect2(Vector2.ZERO, size)
	var plates: Array[Rect2] = []
	for start: Dictionary in starts:
		var at: Vector2 = to_px(start["cell"])
		var right: Rect2 = _plate(at, start["tag"], font, font_size, true)
		var left: Rect2 = _plate(at, start["tag"], font, font_size, false)
		var chosen: Rect2 = right if bounds.encloses(right) else left
		for side: Rect2 in [right, left]:
			if bounds.encloses(side) and _clear(side, homes, radius, plates):
				chosen = side
				break
		plates.append(chosen)
	return plates


static func _clear(
	plate: Rect2, homes: PackedVector2Array, radius: float, plates: Array[Rect2]
) -> bool:
	for home: Vector2 in homes:
		if home.distance_to(home.clamp(plate.position, plate.end)) < radius:
			return false
	for other: Rect2 in plates:
		if plate.intersects(other):
			return false
	return true


## Where each badge stands (local px), after the tags have taken their sides: at its place, or at
## the nearest point (quarter-badge steps, at most `STEPS_MAX` badge-widths away; sideways first,
## then right, then up) where it overlaps no pin, no tag and no badge placed before it, and stays
## inside the picture. A small clash moves it a little, so it keeps to its area's outline.
func badge_points(font: Font, font_size: int) -> PackedVector2Array:
	var dp: float = UiScale.dp(1.0)
	var radius: float = (PIN_DP + EDGE_DP) * dp
	var step: float = radius * 2.0 + EDGE_DP * dp
	var discs: PackedVector2Array = PackedVector2Array()
	var plates: Array[Rect2] = tag_plates(font, font_size)
	for start: Dictionary in starts:
		discs.append(to_px(start["cell"]))
	var inside: Rect2 = picture_rect().grow(-radius).abs()  # A badge never leaves the picture.
	var shifts: Array[Vector2] = _shifts(step)
	var points: PackedVector2Array = PackedVector2Array()
	for place: Dictionary in places:
		var home: Vector2 = to_px(place["cell"])
		if inside.has_area():
			home = home.clamp(inside.position, inside.end)  # A place at the map's edge.
		var at: Vector2 = home
		for shift: Vector2 in shifts:
			var spot: Vector2 = home + shift
			var fits: bool = not inside.has_area() or inside.has_point(spot)
			if fits and _free(spot, radius, discs, plates):
				at = spot
				break
		discs.append(at)
		points.append(at)
	return points


## The steps a badge may take from its place, nearest first: no step, then quarter-badge steps
## out to `STEPS_MAX` badge-widths; at one distance sideways before up or down, right before left,
## up before down.
static func _shifts(step: float) -> Array[Vector2]:
	var reach: int = STEPS_MAX * 4
	var grid: Array[Vector2i] = []
	for y: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			if x * x + y * y <= reach * reach:
				grid.append(Vector2i(x, y))
	grid.sort_custom(
		func(a: Vector2i, b: Vector2i) -> bool:
			var length: int = a.length_squared() - b.length_squared()
			if length != 0:
				return length < 0
			if absi(a.y) != absi(b.y):
				return absi(a.y) < absi(b.y)
			if a.x != b.x:
				return a.x > b.x
			return a.y < b.y
	)
	var out: Array[Vector2] = []
	for cell: Vector2i in grid:
		out.append(Vector2(cell) * step * 0.25)
	return out


static func _free(
	at: Vector2, radius: float, discs: PackedVector2Array, plates: Array[Rect2]
) -> bool:
	for other: Vector2 in discs:
		if at.distance_to(other) < radius * 2.0:
			return false
	for plate: Rect2 in plates:
		var near: Vector2 = at.clamp(plate.position, plate.end)
		if at.distance_to(near) < radius:
			return false
	return true


## A numbered badge: a light disc with an ink edge and its number in ink, centred on `centre`.
static func draw_badge(
	canvas: CanvasItem, centre: Vector2, radius: float, text: String, font: Font, font_size: int
) -> void:
	canvas.draw_circle(centre, radius + EDGE_DP * radius / PIN_DP, INK)
	canvas.draw_circle(centre, radius, LIGHT)
	var size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var baseline: Vector2 = (
		centre + Vector2(-size.x * 0.5, font.get_ascent(font_size) - size.y * 0.5)
	)
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, INK)
