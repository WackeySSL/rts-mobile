extends GdUnitTestSuite
## Row 250: the warm-up under the loading card covers every kind of geometry the battle view draws,
## not only the FX shader's modes (`test_fx_uber.gd`). Compatibility compiles the plain canvas
## shader per specialization (quad, primitive, polygon) at its first draw; the first tracer (a
## hitscan shot's `draw_line`, tick 434 of the ai_4b arena) was the view's first primitive draw.
## Every engine draw call in `game/view` maps to a warmed `FxWarmup.Shape`, so a new kind of draw
## fails here until the warm-up draws it too. Row 250b: a CanvasGroup in the view (its composite
## is its own shader version) and the silhouette material are warmed too. Sounds need no draw:
## every cue's streams are made at match start.

const VIEW_DIR: String = "res://game/view"
## The engine's draw calls by geometry. `draw_line` is split by its arguments in `_line_shape`.
const SHAPE_OF: Dictionary[String, int] = {
	"draw_rect": FxWarmup.Shape.RECT,
	"draw_texture": FxWarmup.Shape.RECT,
	"draw_texture_rect": FxWarmup.Shape.RECT,
	"draw_texture_rect_region": FxWarmup.Shape.RECT,
	"draw_string": FxWarmup.Shape.RECT,  # Glyph quads.
	"draw_string_outline": FxWarmup.Shape.RECT,
	"draw_polyline": FxWarmup.Shape.POLYLINE_AA,
	"draw_arc": FxWarmup.Shape.POLYLINE_AA,
	"draw_multiline": FxWarmup.Shape.MULTILINE,
	"draw_dashed_line": FxWarmup.Shape.MULTILINE,  # Its dashes are one multiline.
	"draw_colored_polygon": FxWarmup.Shape.POLYGON,
	"draw_polygon": FxWarmup.Shape.POLYGON,
	"draw_circle": FxWarmup.Shape.CIRCLE,
}
## Draw-state calls that draw nothing.
const NO_GEOMETRY: PackedStringArray = ["draw_set_transform", "draw_set_transform_matrix"]


func test_every_shape_is_painted_once() -> void:
	var item: Node2D = auto_free(Node2D.new())
	add_child(item)
	var drawn: Array[int] = []
	item.draw.connect(func() -> void: drawn.append(FxWarmup.paint_shapes(item)))
	item.queue_redraw()
	await await_idle_frame()
	await await_idle_frame()
	assert_array(drawn).is_not_empty()
	assert_int(drawn[0]).is_equal(FxWarmup.Shape.size())


func test_the_warm_up_paints_a_branch_per_shape() -> void:
	var source: String = FileAccess.get_file_as_string("res://game/view/FxWarmup.gd")
	for name: String in FxWarmup.Shape.keys():
		assert_str(source).override_failure_message(name).contains("Shape.%s:" % name)


func test_every_draw_call_of_the_view_is_a_warmed_shape() -> void:
	var used: Dictionary[int, bool] = {}
	var calls: int = 0
	for path: String in _scripts(VIEW_DIR):
		var source: String = FileAccess.get_file_as_string(path)
		var found: RegEx = RegEx.create_from_string("\\b(draw_[a-z_]+)\\(")
		for hit: RegExMatch in found.search_all(source):
			var name: String = hit.get_string(1)
			if name in NO_GEOMETRY or not ClassDB.class_has_method(&"CanvasItem", name):
				continue  # Our own helpers (draw_coded, draw_badge) or state.
			var shape: int = (
				_line_shape(source, hit.get_end())
				if name == "draw_line"
				else SHAPE_OF.get(name, -1)
			)
			assert_int(shape).override_failure_message("%s in %s" % [name, path]).is_not_equal(-1)
			used[shape] = true
			calls += 1
	assert_int(calls).is_greater(50)  # The scan found the view's painters.
	# The tracer's antialiased line, the first draw of the row-250 hitch, is one of them.
	assert_bool(used.has(FxWarmup.Shape.LINE_AA)).is_true()
	for shape: int in used:
		assert_int(shape).is_between(0, FxWarmup.Shape.size() - 1)


func test_a_canvas_group_in_the_view_is_warmed() -> void:
	var groups: int = 0
	for path: String in _scripts(VIEW_DIR):
		if FileAccess.get_file_as_string(path).contains("extends CanvasGroup"):
			groups += 1
	assert_int(groups).is_greater(0)  # MoveMarkerLayer.Mark; with none, drop the warm-up's group.
	var port: SubViewport = _warm_port(true)
	var found: Array[Node] = port.find_children("*", "CanvasGroup", true, false)
	assert_int(found.size()).is_equal(1)
	assert_int(found[0].get_child_count()).is_equal(1)  # One member draws into the composite.


func test_the_silhouette_shader_is_warmed_even_under_reduced() -> void:
	var shaders: Array[String] = []
	for item: Node in _warm_port(true).get_children():
		var made: ShaderMaterial = (item as CanvasItem).material as ShaderMaterial
		if made != null:
			shaders.append(made.shader.resource_path)
	assert_array(shaders).is_equal([WorldSort.SILHOUETTE_SHADER])


func test_the_line_shapes_split_by_their_arguments() -> void:
	assert_int(_line_shape("draw_line(a, b, c)", 10)).is_equal(FxWarmup.Shape.LINE_THIN)
	assert_int(_line_shape("draw_line(a, b, c, w)", 10)).is_equal(FxWarmup.Shape.LINE)
	assert_int(_line_shape("draw_line(a, f(b, c), c, w, true)", 10)).is_equal(
		FxWarmup.Shape.LINE_AA
	)
	assert_int(_line_shape("draw_line(a, b, c, w, false)", 10)).is_equal(FxWarmup.Shape.LINE)


func test_every_sound_cue_is_made_at_match_start() -> void:
	var table: AudioCueTable = load(BattleSounds.CUES_PATH) as AudioCueTable
	var built: BattleSounds.Built = BattleSounds._make_built(table)
	assert_int(built.variants.size()).is_equal(table.cues.size())
	for cue: int in table.cues.size():
		assert_int(built.variants[cue]).is_greater(0)
		for variant: int in built.variants[cue]:
			assert_object(built.streams[built.first[cue] + variant]).is_not_null()


## The shape of the `draw_line` call whose arguments start at `at` (just after its parenthesis):
## two or three arguments, a width, or a literal true fifth (antialiased). It reads antialiasing
## only from a literal: in 4.7.2 every `draw_line` is one specialization (USE_PRIMITIVE), so a
## variable fifth argument read as LINE is still warmed; the split keeps the shapes honest.
static func _line_shape(source: String, at: int) -> int:
	var depth: int = 0
	var args: PackedStringArray = [""]
	var index: int = at
	while index < source.length():
		var c: String = source[index]
		if c == "(" or c == "[":
			depth += 1
		elif c == ")" or c == "]":
			if depth == 0:
				break
			depth -= 1
		elif c == "," and depth == 0:
			args.append("")
			index += 1
			continue
		args[args.size() - 1] += c
		index += 1
	if args.size() <= 3:
		return FxWarmup.Shape.LINE_THIN
	if args.size() >= 5 and args[4].strip_edges() == "true":
		return FxWarmup.Shape.LINE_AA
	return FxWarmup.Shape.LINE


## The port of a warm-up started with `reduced` (only the plain part when true).
func _warm_port(reduced: bool) -> SubViewport:
	FxWarmup.started = 0
	FxWarmup.plain_started = 0
	var host: Node = auto_free(Node.new())
	add_child(host)
	assert_bool(FxWarmup.start(host, reduced, true)).is_true()
	FxWarmup.started = 0
	FxWarmup.plain_started = 0
	return host.get_child(0).get_child(0) as SubViewport


static func _scripts(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var dir: DirAccess = DirAccess.open(dir_path)
	for file: String in dir.get_files():
		if file.ends_with(".gd"):
			out.append(dir_path.path_join(file))
	for sub: String in dir.get_directories():
		out.append_array(_scripts(dir_path.path_join(sub)))
	return out
