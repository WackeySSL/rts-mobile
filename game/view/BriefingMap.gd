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
## Pins and badges are `PIN_DP` in radius (28 dp across) and the numbers and tags are at the theme's
## body size, at every screen size. It lives in game/view beside MapPreview: its colours are the
## map's and the teams'. It takes no touch.

const PIN_DP: float = 14.0
const EDGE_DP: float = 2.0
const LINE_DP: float = 3.0
const DASH_DP: float = 10.0
const TAG_PAD_DP: float = 4.0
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
	if route_to >= 0 and route_to < places.size() and not starts.is_empty():
		var from: Vector2 = to_px(starts[0]["cell"])
		var to: Vector2 = to_px(places[route_to]["cell"])
		draw_dashed_line(from, to, INK, (LINE_DP + EDGE_DP * 2.0) * dp, DASH_DP * dp)
		draw_dashed_line(from, to, LIGHT, LINE_DP * dp, DASH_DP * dp)
	for place: Dictionary in places:
		draw_badge(self, to_px(place["cell"]), PIN_DP * dp, str(place["number"]), font, font_size)
	for start: Dictionary in starts:
		_draw_pin(to_px(start["cell"]), start["colour"], start["tag"], font, font_size, dp)


## A start: the pin and its tag beside it (left of it where the right side has no room).
func _draw_pin(
	at: Vector2, colour: Color, tag: String, font: Font, font_size: int, dp: float
) -> void:
	var radius: float = PIN_DP * dp
	draw_circle(at, radius + EDGE_DP * dp, INK)
	draw_circle(at, radius, colour)
	draw_circle(at, radius * 0.35, INK)
	var text: Vector2 = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var pad: float = TAG_PAD_DP * dp
	var plate: Rect2 = Rect2(
		at + Vector2(radius + pad, -text.y * 0.5 - pad), text + Vector2.ONE * pad * 2.0
	)
	if plate.end.x > size.x:
		plate.position.x = at.x - radius - pad - plate.size.x
	draw_rect(plate, INK)
	var baseline: float = plate.position.y + pad + font.get_ascent(font_size)
	draw_string(font, Vector2(plate.position.x + pad, baseline), tag, 0, -1.0, font_size, LIGHT)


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
