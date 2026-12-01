extends GdUnitTestSuite
## tools/prerender/post.py (plan row P656b): its PNGs hold only IHDR, IDAT and IEND, a clipped
## sentinel pixel is refused naming the frame and the count, the box filter and the shadow alpha,
## and with --ground (plan row P656c2s) a ground piece's see-through rim past its diamond takes the
## colour just inside the edge, so it draws no dark seam over the neighbouring cell.
## It runs `python3 -I` with the pins of tools/prerender/requirements.txt; a missing numpy or
## Pillow fails every test (CI installs them in its setup-python step, verify.sh checks them).

const RunDir: GDScript = preload("res://tests/support/run_dir.gd")
const POST: String = "res://tools/prerender/post.py"

var _root: String


func _require_python() -> void:
	var output: Array = []
	var code: int = OS.execute("python3", ["-I", "-c", "import numpy, PIL"], output, true)
	(
		assert_int(code)
		. override_failure_message(
			"numpy or Pillow is missing: python3 -m pip install -r tools/prerender/requirements.txt"
		)
		. is_equal(0)
	)


func _raw(name: String, colour: Color, scale: int = 4) -> void:
	DirAccess.make_dir_recursive_absolute(_root)
	var image: Image = Image.create(3 * scale, 2 * scale, false, Image.FORMAT_RGBA8)
	image.fill(colour)
	image.save_png(_root.path_join(name))
	var info: FileAccess = FileAccess.open(_root.path_join("bake_info.json"), FileAccess.WRITE)
	info.store_string('{"scale": %d, "shadow_alpha": 0.35}' % scale)


func _post(flags: Array[String] = []) -> Dictionary:
	var output: Array = []
	var dir: String = ProjectSettings.globalize_path(_root)
	var args: Array[String] = ["-I", ProjectSettings.globalize_path(POST), dir]
	args.append_array(flags)
	var code: int = OS.execute("python3", args, output, true)
	return {"code": code, "text": "".join(output)}


func before_test() -> void:
	_root = RunDir.make("test_prerender_post")


func after_test() -> void:
	RunDir.remove(_root)


func _chunks(path: String) -> PackedStringArray:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var found: PackedStringArray = PackedStringArray()
	var at: int = 8
	while at < bytes.size():
		found.append(bytes.slice(at + 4, at + 8).get_string_from_ascii())
		at += 12 + _be(bytes, at)
	return found


func _be(b: PackedByteArray, at: int) -> int:
	return (b[at] << 24) | (b[at + 1] << 16) | (b[at + 2] << 8) | b[at + 3]


func test_the_output_has_no_time_gamma_icc_or_text_chunk_and_is_1x() -> void:
	_require_python()
	_raw("a_hull.png", Color8(200, 40, 200))
	assert_int(_post().code).is_equal(0)
	var out: String = _root + "/post/a_hull.png"
	assert_array(_chunks(out)).is_equal(["IHDR", "IDAT", "IEND"])
	var image: Image = Image.load_from_file(out)
	assert_vector(image.get_size()).is_equal(Vector2i(3, 2))
	assert_int(image.get_pixel(0, 0).to_html(false).hex_to_int()).is_equal(0xC828C8)


func test_a_clipped_sentinel_pixel_is_refused_naming_the_frame_and_the_count() -> void:
	_require_python()
	_raw("bad_hull.png", Color8(255, 60, 220))
	var run: Dictionary = _post()
	assert_int(run.code).is_equal(6)
	assert_str(run.text).contains("bad_hull.png: 6 clipped sentinel pixels")
	assert_bool(DirAccess.dir_exists_absolute(_root + "/post")).is_false()


func test_a_saturated_colour_outside_the_key_band_is_not_refused() -> void:
	_require_python()
	_raw("red_hull.png", Color8(255, 0, 0))
	assert_int(_post().code).is_equal(0)


func test_the_shadow_frame_is_black_at_the_bands_alpha() -> void:
	_require_python()
	_raw("a_shadow.png", Color8(0, 0, 0, 255))
	assert_int(_post().code).is_equal(0)
	var pixel: Color = Image.load_from_file(_root + "/post/a_shadow.png").get_pixel(1, 1)
	assert_int(pixel.a8).is_equal(89)
	assert_int(pixel.r8 + pixel.g8 + pixel.b8).is_equal(0)


## A 128 x 64 ground frame at scale 1: the diamond opaque at value 150, and a see-through dark rim
## (value 40, alpha 100) up to 2 texels past its edge, as a blend's disc sides leave it.
func _ground(name: String) -> void:
	DirAccess.make_dir_recursive_absolute(_root)
	var image: Image = Image.create(128, 64, false, Image.FORMAT_RGBA8)
	for y: int in 64:
		for x: int in 128:
			var inside: float = (
				(1.0 - absf(x + 0.5 - 64.0) / 64.0 - absf(y + 0.5 - 32.0) / 32.0) * 28.6
			)
			if inside >= 0.0:
				image.set_pixel(x, y, Color8(150, 150, 150))
			elif inside > -2.0:
				image.set_pixel(x, y, Color8(40, 40, 40, 100))
	image.save_png(_root.path_join(name))
	var info: FileAccess = FileAccess.open(_root.path_join("bake_info.json"), FileAccess.WRITE)
	info.store_string('{"scale": 1, "shadow_alpha": 0.35}')


func test_with_ground_a_pieces_rim_past_its_diamond_takes_the_colour_inside_its_edge() -> void:
	_require_python()
	_ground("scrub_blend_side_se.png")
	_ground("bridge_deck_ns_0.png")
	assert_int(_post(["--ground"]).code).is_equal(0)
	var piece: Image = Image.load_from_file(_root + "/post/scrub_blend_side_se.png")
	var bridge: Image = Image.load_from_file(_root + "/post/bridge_deck_ns_0.png")
	for at: Vector2i in [Vector2i(96, 49), Vector2i(32, 15), Vector2i(67, 0)]:
		var rim: Color = piece.get_pixel(at.x, at.y)
		assert_int(rim.a8).override_failure_message(str(at)).is_equal(100)  # The alpha is kept.
		assert_int(rim.r8).override_failure_message(str(at)).is_equal(150)
	# A bridge's deck stands over the water: its dark sides stay.
	assert_int(bridge.get_pixel(96, 49).r8).is_equal(40)


func test_without_ground_the_rim_keeps_its_colour() -> void:
	_require_python()
	_ground("scrub_blend_side_se.png")
	assert_int(_post().code).is_equal(0)
	var piece: Image = Image.load_from_file(_root + "/post/scrub_blend_side_se.png")
	assert_int(piece.get_pixel(96, 49).r8).is_equal(40)
