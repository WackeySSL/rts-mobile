class_name StrikeMesh
extends RefCounted
## The shapes of `StrikeMarkerLayer` as one triangle array: one draw call, however many strikes are
## in the air. The engine gives each `draw_polyline` of its own that call, an antialiased one three
## (the line and a soft edge on each side): 13 a strike, 21 with its triangle.
## The geometry is the engine's own (Godot 4.7 `RendererCanvasCull`: `canvas_item_add_polyline`,
## `_ellipse`, `_line`), in the same order, so the picture is the same;
## `tests/render/render_strike_marker.gd` compares the two on a real renderer. As there, the soft
## edge is `FEATHER` canvas units wide and scales with the zoom.
## Every mark is a block with the same vertices in the same places, so the indices and the colours
## are built once per count of marks and a frame writes points only. A hidden shape is a block of
## equal points, which covers no pixel. Use: `begin`, the aim if there is one, the strikes, `send`.

const FEATHER: float = 1.25  ## The engine's `FEATHER_SIZE`.
const MITRE_MAX: float = 3.0  ## The engine's limit on a corner's reach.
const FAN: int = 64  ## The segments of the engine's circle.
const RAILS: int = 4  ## A stroke's points across: soft edge, line, line, soft edge.
const BAR: int = 4

var _fan: PackedVector2Array = PackedVector2Array()  ## The unit circle, closed.
var _aims: int = -1
var _strikes: int = -1
var _points: PackedVector2Array = PackedVector2Array()
var _colors: PackedColorArray = PackedColorArray()
var _indices: PackedInt32Array = PackedInt32Array()
var _next: int = 0  ## The next point to write.


func _init() -> void:
	for step: int in FAN + 1:
		_fan.append(Vector2.from_angle(TAU * step / FAN))


## Starts a frame of `aims` aim circles (0 or 1), then `strikes` warnings.
func begin(aims: int, strikes: int) -> void:
	_next = 0
	if aims == _aims and strikes == _strikes:
		return
	_aims = aims
	_strikes = strikes
	_colors.clear()
	_indices.clear()
	for mark: int in aims + strikes:
		var warns: bool = mark >= aims
		var color: Color = MoveMarkerLayer.DANGER if warns else MoveMarkerLayer.WARNING
		_lay_fan(Color(color, StrikeMarkerLayer.FILL_ALPHA))
		_lay_outlined(StrikeMarkerLayer.POINTS + 1, color)
		if warns:
			_lay_outlined(StrikeMarkerLayer.POINTS + 1, Color.WHITE)
			_lay_outlined(StrikeMarkerLayer.CORNERS.size(), color)
			_lay_bar(color)
			_lay_fan(color)
	_points.resize(_colors.size())


## A filled ellipse of half axes `semi` at `at`.
func disc(at: Vector2, semi: Vector2) -> void:
	for point: Vector2 in _fan:
		_points[_next] = at + point * semi
		_next += 1
	_points[_next] = at
	_next += 1


## An antialiased closed line through `line`, `width` wide; `edges` are its `edges_of`.
func stroke(line: PackedVector2Array, edges: PackedVector2Array, width: float) -> void:
	var core: float = compensated(width)
	var half: float = core * 0.5
	var outer: float = half + FEATHER * minf(core, 1.0)
	var index: int = _next
	for step: int in line.size():
		var at: Vector2 = line[step]
		var edge: Vector2 = edges[step]
		_points[index] = at + edge * outer
		_points[index + 1] = at + edge * half
		_points[index + 2] = at - edge * half
		_points[index + 3] = at - edge * outer
		index += RAILS
	_next = index


## A straight line with hard ends.
func bar(from: Vector2, to: Vector2, width: float) -> void:
	var side: Vector2 = (from - to).orthogonal().normalized() * width * 0.5
	_points[_next] = from + side
	_points[_next + 1] = from - side
	_points[_next + 2] = to - side
	_points[_next + 3] = to + side
	_next += BAR


## Fills the next `count` points with `at`: shapes that do not show.
func hide(at: Vector2, count: int) -> void:
	for index: int in range(_next, _next + count):
		_points[index] = at
	_next += count


## Draws the frame on canvas item `item` with one command.
func send(item: RID) -> void:
	RenderingServer.canvas_item_add_triangle_array(item, _indices, _points, _colors)


## The points an outlined stroke takes along `count` points: the dark pass and the colour pass.
static func outlined_points(count: int) -> int:
	return count * RAILS * 2


## The points of the warning triangle with its bar and dot.
static func triangle_points() -> int:
	return outlined_points(StrikeMarkerLayer.CORNERS.size()) + BAR + FAN + 2


## The engine's line width under a soft edge (`canvas_item_get_compensated_antialiasing_width`).
static func compensated(width: float) -> float:
	if width <= FEATHER * 2.0:
		return width * 0.5
	if width <= FEATHER * 4.0:
		return remap(width, FEATHER * 2.0, FEATHER * 4.0, width * 0.5, width - FEATHER * 0.5)
	return width - FEATHER * 0.5


## For each point of a closed line (the last is the first again), the engine's direction across it,
## longer in a corner so that the sides stay parallel. It depends on the shape and not on its size.
static func edges_of(line: PackedVector2Array) -> PackedVector2Array:
	var last: int = line.size() - 1
	var edges: PackedVector2Array = PackedVector2Array()
	for step: int in last:
		var before: Vector2 = line[step] - line[last - 1 if step == 0 else step - 1]
		var dir_in: Vector2 = before.normalized()
		var dir_out: Vector2 = (line[step + 1] - line[step]).normalized()
		var bisector: Vector2 = (dir_in - dir_out).normalized()
		var sine: float = sin(bisector.angle_to(dir_in))
		if is_zero_approx(sine) or dir_in.is_equal_approx(dir_out):
			edges.append(dir_out.orthogonal())
		else:
			edges.append(bisector * clampf(1.0 / sine, -MITRE_MAX, MITRE_MAX))
	edges.append(edges[0])
	return edges


func _lay_fan(color: Color) -> void:
	var base: int = _colors.size()
	for index: int in FAN + 2:
		_colors.append(color)
	for step: int in FAN:
		_indices.append_array([base + FAN + 1, base + step, base + step + 1])


func _lay_bar(color: Color) -> void:
	var base: int = _colors.size()
	for index: int in BAR:
		_colors.append(color)
	_indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


func _lay_outlined(count: int, color: Color) -> void:
	_lay_stroke(count, FeedbackStyle.OUTLINE)
	_lay_stroke(count, color)


## The line first, then one soft edge and the other, as the engine draws them.
func _lay_stroke(count: int, color: Color) -> void:
	var base: int = _colors.size()
	var clear: Color = Color(color, 0.0)
	for step: int in count:
		_colors.append_array([clear, color, color, clear])
	_lay_strip(base, count, 1, 2)
	_lay_strip(base, count, 1, 0)
	_lay_strip(base, count, 2, 3)


func _lay_strip(base: int, count: int, a: int, b: int) -> void:
	for step: int in count - 1:
		var here: int = base + step * RAILS
		var next: int = here + RAILS
		_indices.append_array([here + a, here + b, next + a, here + b, next + a, next + b])
