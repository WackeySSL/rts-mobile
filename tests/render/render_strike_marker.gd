extends Node
## The render test of the strike's marks as one triangle array (`StrikeMesh`): the frame of
## `StrikeMarkerLayer` against the engine's own circles, polylines and lines (`EngineDrawn`, the
## layer's drawing before the mesh), on a real renderer, and the draw calls of both. CI only,
## through scripts/ci/run-render-tests.sh, under xvfb-run with the Compatibility renderer.
##
## Run: xvfb-run -a godot --path . --rendering-driver opengl3 \
##        --rendering-method gl_compatibility res://tests/render/render_strike_marker.tscn \
##        [-- --out=<dir>]
## A scene, not `-s`: the layer names `MatchRunner`, which needs the autoloads.
## Each case is drawn at zoom 0.3, 1 and 2 and at a device scale of 1 and 2 over an uneven
## ground: at most `MAX_DIFF` of 255 a channel may differ, the picture must hold the mark at all,
## and the layer takes exactly one draw call, or none when it is empty. Prints one
## `render_strike_marker:` line per case and a last line `render_strike_marker: OK <n> cases` or
## `FAIL`. `--out` saves each case's two frames as `<case>-<zoom>-<scale>-old.png` and `-new.png`.

const Rig: GDScript = preload("res://tests/input/support/strike_rig.gd")
const SIZE: Vector2i = Vector2i(640, 360)
const ZOOMS: Array[float] = [0.3, 1.0, 2.0]
const SCALES: Array[int] = [1, 2]
const MAX_DIFF: int = 1
const NOW: int = 100
const RADIUS: int = 3000
const AT: Vector2i = Vector2i(7500, 7500)
const NEAR: Vector2i = Vector2i(9500, 6500)  ## Its circle overlaps the one at `AT`.
const NONE: int = -1
const SHOWN: int = 21  ## Ticks left with the triangle on and the closing ring wide open.
## By name: the ticks left of player 1's and player 2's strike and whether one aims. The triangle
## shows at 0, 21 and 41 ticks left and not at 23; the ring closes from 45 and is a point at 0.
## Each layer first draws the same strikes at `SHOWN`, so a shape that goes must really go.
const CASES: Dictionary[String, Array] = {
	"empty": [NONE, NONE, false],
	"aim": [NONE, NONE, true],
	"strike-triangle": [21, NONE, false],
	"strike-blink-off": [23, NONE, false],
	"strike-landing": [1, NONE, false],
	"strike-at-its-point": [0, NONE, false],
	"two-strikes": [21, 41, false],
	"aim-and-strike": [NONE, 21, true],
}

var _cases: int = 0
var _failed: int = 0
var _out: String = ""


## The layer as it drew before `StrikeMesh`: the engine's draw functions, one shape at a time.
class EngineDrawn:
	extends StrikeMarkerLayer

	func _draw() -> void:
		var unit: float = UiScale.base_px_per_dp() / get_canvas_transform().get_scale().x
		var snap: MatchSnapshot = runner.snapshot
		if _aims():
			var spot: Vector2 = IsoProjection.ground_to_px(aim.point.x, aim.point.y)
			_old_zone(spot, aim.radius, MoveMarkerLayer.WARNING, unit)
		var radius: int = StrikeLandings.rupture_radius(snap)
		for player: int in snap.strike_tick.size():
			var landing: int = snap.strike_tick[player]
			if landing == 0:
				continue
			var at: Vector2 = IsoProjection.ground_to_px(
				snap.strike_x[player], snap.strike_y[player]
			)
			var left: float = float(landing - snap.tick)
			_old_zone(at, radius, MoveMarkerLayer.DANGER, unit)
			var closing: int = closing_radius(radius, left, _first[landing])
			_old_stroke(at, closing, Color.WHITE, STROKE_DP * 0.6 * unit)
			if blinks_on(left):
				_old_triangle(at, unit)

	func _old_zone(at: Vector2, radius: int, color: Color, unit: float) -> void:
		draw_set_transform(at, 0.0, Vector2(1.0, IsoProjection.GROUND_FLATTEN))
		draw_circle(Vector2.ZERO, IsoProjection.ellipse_px(radius).x, Color(color, FILL_ALPHA))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_old_stroke(at, radius, color, STROKE_DP * unit)

	func _old_stroke(at: Vector2, radius: int, color: Color, width: float) -> void:
		_trace(at, radius)
		var outline: float = width + FeedbackStyle.OUTLINE_DP * 2.0
		draw_polyline(_ring, FeedbackStyle.OUTLINE, outline, true)
		draw_polyline(_ring, color, width, true)

	func _old_triangle(at: Vector2, unit: float) -> void:
		var half: float = TRIANGLE_DP * unit
		var top: Vector2 = at + Vector2(0.0, -half)
		var corners: PackedVector2Array = [
			top, at + Vector2(half, half), at + Vector2(-half, half), top
		]
		draw_polyline(corners, FeedbackStyle.OUTLINE, (STROKE_DP + 2.0) * unit, true)
		draw_polyline(corners, MoveMarkerLayer.DANGER, STROKE_DP * unit, true)
		var stem: Vector2 = Vector2(0.0, half * 0.35)
		draw_line(at - stem, at + stem * 0.8, MoveMarkerLayer.DANGER, STROKE_DP * unit)
		var dot: Vector2 = at + Vector2(0.0, half * 0.6)
		draw_circle(dot, STROKE_DP * 0.6 * unit, MoveMarkerLayer.DANGER)


func _ready() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		_fail("no renderer: the display server is headless (run under xvfb-run)")
		_finish()
		return
	var driver: String = RenderingServer.get_current_rendering_driver_name()
	var adapter: String = RenderingServer.get_video_adapter_name()
	print("render_strike_marker: renderer %s, %s" % [driver, adapter])
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	for scale: int in SCALES:
		for zoom: float in ZOOMS:
			for label: String in CASES:
				await _case(label, zoom, scale)
	_finish()


func _case(label: String, zoom: float, scale: int) -> void:
	_cases += 1
	var id: String = "%s-%s-%dx" % [label, zoom, scale]
	var case: Array = CASES[label]
	var before: Array[int] = []
	for left: int in [case[0], case[1]]:
		before.append(NONE if left == NONE else SHOWN)
	var runner: MatchRunner = Rig.runner(null)
	var snaps: Array[MatchSnapshot] = [_snapshot(before), _snapshot(case)]
	var aim: StrikeAim = StrikeAim.new()
	aim.active = case[2]
	aim.has_point = aim.active
	aim.point = AT
	aim.radius = RADIUS
	var bare: Array = await _frame(null, runner, snaps, aim, zoom, scale)
	var old: Array = await _frame(EngineDrawn.new(), runner, snaps, aim, zoom, scale)
	var new: Array = await _frame(StrikeMarkerLayer.new(), runner, snaps, aim, zoom, scale)
	aim.free()
	runner.free()
	var diff: int = _largest_difference(old[0], new[0])
	var drawn: int = _largest_difference(bare[0], new[0])
	var calls_old: int = old[1] - bare[1]
	var calls_new: int = new[1] - bare[1]
	var text: String = "%s: largest difference %d, draw calls %d -> %d"
	print("render_strike_marker: " + text % [id, diff, calls_old, calls_new])
	if diff > MAX_DIFF:
		_fail("%s: differs by %d of 255" % [id, diff])
	if (drawn > 30) != (label != "empty"):
		_fail("%s: the mark's largest difference from the bare ground is %d" % [id, drawn])
	if calls_new != (0 if label == "empty" else 1):
		_fail("%s: %d draw calls" % [id, calls_new])
	if _out != "":
		(old[0] as Image).save_png("%s/%s-old.png" % [_out, id])
		(new[0] as Image).save_png("%s/%s-new.png" % [_out, id])


func _snapshot(case: Array) -> MatchSnapshot:
	var world: World = Rig.world()
	world.tick = NOW
	for player: int in [1, 2]:
		var left: int = case[player - 1]
		var at: Vector2i = AT if player == 1 else NEAR
		world.strike_tick[player] = 0 if left == NONE else NOW + left
		world.strike_x[player] = at.x
		world.strike_y[player] = at.y
	return Rig.snapshot(world)


## The frame with `layer` over the ground (none for null) and the draw calls it took, at the second
## of `snaps` after some frames of the first.
func _frame(
	layer: StrikeMarkerLayer,
	runner: MatchRunner,
	snaps: Array[MatchSnapshot],
	aim: StrikeAim,
	zoom: float,
	scale: int
) -> Array:
	runner.snapshot = snaps[0]
	var view: SubViewport = SubViewport.new()
	view.size = SIZE * scale
	view.size_2d_override = SIZE
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var middle: Vector2 = IsoProjection.ground_to_px(AT.x, AT.y)
	var centre: Vector2 = Vector2(SIZE) * 0.5 - middle * zoom
	view.add_child(_ground(middle))
	if layer != null:
		layer.runner = runner
		layer.aim = aim
		for snap: MatchSnapshot in snaps:
			for landing: int in snap.strike_tick:
				layer._first[landing] = 45.0
		view.add_child(layer)
	add_child(view)
	view.canvas_transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, centre)
	for snap: MatchSnapshot in snaps:
		runner.snapshot = snap
		for frame: int in 3:
			await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	var calls: int = RenderingServer.viewport_get_render_info(
		view.get_viewport_rid(),
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS,
		RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	)
	view.free()
	return [image, calls]


## A ground of uneven colour, so that blending shows: a gradient over the whole view.
func _ground(middle: Vector2) -> Sprite2D:
	var colors: Gradient = Gradient.new()
	colors.set_color(0, Color(0.62, 0.52, 0.34))
	colors.set_color(1, Color(0.18, 0.24, 0.16))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = colors
	texture.fill_to = Vector2.ONE
	var ground: Sprite2D = Sprite2D.new()
	ground.texture = texture
	ground.scale = Vector2.ONE * 64.0
	ground.position = middle
	return ground


func _largest_difference(a: Image, b: Image) -> int:
	var left: PackedByteArray = a.get_data()
	var right: PackedByteArray = b.get_data()
	if left.size() != right.size():
		return 255
	if left == right:
		return 0
	var largest: int = 0
	for index: int in left.size():
		largest = maxi(largest, absi(left[index] - right[index]))
	return largest


func _fail(text: String) -> void:
	_failed += 1
	print("render_strike_marker: FAIL " + text)


func _finish() -> void:
	if _failed == 0:
		print("render_strike_marker: OK %d cases" % _cases)
	else:
		print("render_strike_marker: FAIL %d of %d cases" % [_failed, _cases])
	get_tree().quit(0 if _failed == 0 else 1)
