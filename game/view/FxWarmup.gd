class_name FxWarmup
extends Node
## Compiles the FX uber material once per app run, under the loading card (ADR 0059 section 2, plan
## row P770): Compatibility compiles a canvas shader at its first draw, which would be the first
## flame of a match. `DeployCard` calls `start` when it shows. The node draws one pixel of every
## coded mode into a small square viewport that updates once, waits two frames for the draw, and
## frees itself. It does nothing under the headless display server or once both parts are warm.
## Row 250: Compatibility also compiles the plain canvas shader per kind of geometry at its first
## draw: a rect or sprite is a quad, but a line, polyline, polygon or circle is a polygon draw
## (and a line of width -1 a primitive). The first tracer of a match (a hitscan shot,
## `EffectsLayer`'s antialiased `draw_line`) was the battle view's first polygon draw: a 55-60 ms
## frame on a Pixel 9a. So a second item, with no material, draws one of every `Shape` into the
## same port; `test_fx_warmup.gd` checks that every draw call in `game/view` maps to a shape.
## Row 250b: `reduced` skips only the FX shader (reduced effects draw no coded quad), never the
## plain shapes: tracers still draw, and reduced effects mostly means a low-end phone. Each part is
## warmed once per app run, so a later call with `reduced` off still warms the FX shader.

## The geometry kinds the battle view draws with the plain canvas material.
enum Shape { RECT, LINE, LINE_AA, LINE_THIN, POLYLINE_AA, MULTILINE, POLYGON, CIRCLE }

const FRAMES: int = 2

static var started: int = 0  ## FX shader warm-ups made this app run (0 or 1): the card's fx_warm.
static var plain_started: int = 0  ## Plain shape warm-ups made this app run (0 or 1).

var _fx: bool = true
var _plain: bool = true
var _frames: int = 0


func _init(fx: bool = true, plain: bool = true) -> void:
	_fx = fx
	_plain = plain


## Starts the warm-up under `host` when it is due; returns whether it did.
## `can_draw` is false under the headless display server (tests pass it).
static func start(
	host: Node, reduced: bool, can_draw: bool = DisplayServer.get_name() != "headless"
) -> bool:
	if not can_draw:
		return false
	var fx: bool = started == 0 and not reduced
	var plain: bool = plain_started == 0
	if not (fx or plain):
		return false
	started += int(fx)
	plain_started += int(plain)
	host.add_child(FxWarmup.new(fx, plain))
	return true


func _ready() -> void:
	var port: SubViewport = SubViewport.new()
	port.size = Vector2i(side(), side())
	port.transparent_bg = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(port)
	if _fx:
		var item: Node2D = FxUber.new()
		item.material = FxUber.make_material()
		port.add_child(item)
		item.draw.connect(_paint.bind(item))
		item.queue_redraw()
	if _plain:
		var plain: Node2D = Node2D.new()  # No material: the plain canvas shader.
		port.add_child(plain)
		plain.draw.connect(paint_shapes.bind(plain))
		plain.queue_redraw()


func _process(_delta: float) -> void:
	_frames += 1
	if _frames >= FRAMES:
		queue_free()


## Every `FxShade.Mode` gets a quad: one pixel each, `side()` to a row of a square port that holds
## them all (a new mode makes it larger, never drops a mode).
static func mode_count() -> int:
	return FxShade.Mode.size()


static func side() -> int:
	return ceili(sqrt(float(mode_count())))


@warning_ignore("integer_division")
func _paint(item: Node2D) -> void:
	for mode: int in mode_count():
		item.draw_rect(Rect2(mode % side(), mode / side(), 1, 1), FxShade.encode(mode, 0.5, 7, 1.0))


## Draws one of every `Shape` into `item`, inside a `side()` square; returns how many it drew.
static func paint_shapes(item: CanvasItem) -> int:
	var end: float = float(side())
	var ink: Color = Color(1.0, 1.0, 1.0, 0.5)
	var a: Vector2 = Vector2(0.0, 0.0)
	var b: Vector2 = Vector2(end, end)
	var drawn: int = 0
	for shape: int in Shape.size():
		match shape:
			Shape.RECT:
				item.draw_rect(Rect2(a, Vector2.ONE), ink)
			Shape.LINE:
				item.draw_line(a, b, ink, 1.0)
			Shape.LINE_AA:
				item.draw_line(a, b, ink, 1.0, true)
			Shape.LINE_THIN:
				item.draw_line(a, b, ink)
			Shape.POLYLINE_AA:
				item.draw_polyline(PackedVector2Array([a, b, Vector2(end, 0.0)]), ink, 1.0, true)
			Shape.MULTILINE:
				item.draw_multiline(PackedVector2Array([a, b]), ink, 1.0)
			Shape.POLYGON:
				item.draw_colored_polygon(PackedVector2Array([a, b, Vector2(end, 0.0)]), ink)
			Shape.CIRCLE:
				item.draw_circle(b * 0.5, 1.0, ink)
		drawn += 1
	return drawn
