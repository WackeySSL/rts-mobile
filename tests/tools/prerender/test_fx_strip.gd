extends GdUnitTestSuite
## tools/prerender/fx_strip.py (plan row P760): the posted frames of a model laid side by side in
## order, and the refusals (exit 7, nothing written): ink on a cell's edge, a gap in the numbering,
## frames of two sizes. Frames are made in code here (filled discs, not art). It runs `python3 -I`
## with the pins of tools/prerender/requirements.txt, as test_prerender_post.gd.

const RunDir: GDScript = preload("res://tests/support/run_dir.gd")
const STRIP: String = "res://tools/prerender/fx_strip.py"

var _root: String


func before_test() -> void:
	_root = RunDir.make("test_fx_strip")
	DirAccess.make_dir_recursive_absolute(_root.path_join("post"))


func after_test() -> void:
	RunDir.remove(_root)


## A posted frame `n` of `fx_id`: a disc of `radius` texels in a `size` cell, centre `at`.
func _frame(fx_id: String, n: int, size: int, radius: float, at: Vector2 = Vector2(-1, -1)) -> void:
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var centre: Vector2 = at if at.x >= 0.0 else Vector2(size, size) * 0.5
	for y: int in size:
		for x: int in size:
			if Vector2(x + 0.5, y + 0.5).distance_to(centre) <= radius:
				image.set_pixel(x, y, Color(0.6, 0.6, 0.6, 0.8))
	image.save_png(_root.path_join("post/%s_f%02d.png" % [fx_id, n]))


func _strip() -> Dictionary:
	var output: Array = []
	var code: int = OS.execute(
		"python3",
		["-I", ProjectSettings.globalize_path(STRIP), ProjectSettings.globalize_path(_root)],
		output,
		true
	)
	return {"code": code, "text": "".join(output)}


func test_the_frames_are_laid_side_by_side_in_order() -> void:
	for n: int in 3:
		_frame("puff", n, 16, 2.0 + n)
	var run: Dictionary = _strip()
	assert_int(run.code).is_equal(0)
	var strip: Image = Image.load_from_file(_root.path_join("strip/puff.png"))
	assert_vector(Vector2(strip.get_size())).is_equal(Vector2(48, 16))
	assert_float(strip.get_pixel(8, 8).a).is_greater(0.5)
	assert_float(strip.get_pixel(16 + 8 + 3, 8).a).is_equal(0.0)  # Frame 1's disc is radius 3.
	assert_float(strip.get_pixel(32 + 8 + 3, 8).a).is_greater(0.5)  # Frame 2's is radius 4.
	assert_array(ArtManifest.strip_problems("puff.png", strip)).is_empty()


func test_ink_on_a_cell_edge_is_refused_naming_the_frame() -> void:
	_frame("puff", 0, 16, 3.0)
	_frame("puff", 1, 16, 3.0, Vector2(15.5, 8.0))  # Touches the right edge.
	var run: Dictionary = _strip()
	assert_int(run.code).is_equal(7)
	assert_str(run.text).contains("REFUSED puff frame 01").contains("on the cell edge")
	assert_bool(FileAccess.file_exists(_root.path_join("strip/puff.png"))).is_false()


func test_a_gap_in_the_numbering_or_two_sizes_are_refused() -> void:
	_frame("gap", 0, 16, 3.0)
	_frame("gap", 2, 16, 3.0)
	assert_str(_strip().text).contains("REFUSED gap: the frames are not numbered")
	_frame("gap", 1, 16, 3.0)
	_frame("mixed", 0, 16, 3.0)
	_frame("mixed", 1, 12, 3.0)
	var run: Dictionary = _strip()
	assert_int(run.code).is_equal(7)
	assert_str(run.text).contains("REFUSED mixed: the frames are not square and of one size")
