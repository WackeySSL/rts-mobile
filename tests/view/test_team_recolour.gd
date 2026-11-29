extends GdUnitTestSuite
## The team recolour twin (ADR 0053 sections 4 and 9, plan row P644a), headless: the error
## bounds against committed ground-truth re-renders, `coverage` on crafted mixes, and the rules that
## keep non-team pixels and alpha untouched. The shader against the twin is the render test
## (tests/render/render_team_recolour.gd, CI only, under xvfb-run); the dummy renderer cannot draw.

const SIGNAL: Color = Color("#E8681F")  ## WorldSort.TRIADS mids of the two default players.
const KOBOLT: Color = Color("#3F6FE0")
const SENTINEL: Color = Color("#D234D2")
const CROPS: Array[String] = ["hull", "dome"]
## ADR 0053 section 9: the twin's bounds against the re-render in the target colour.
const MEAN_MAX: float = 3.5
const P99_MAX: float = 40.0
const OVER12_MAX: float = 0.02
const FRINGE_MAX: float = 2.0


func _pixel(r: int, g: int, b: int, a: int = 255) -> Image:
	var image: Image = Image.create(1, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, Color8(r, g, b, a))
	return image


func _strip(colors: Array[Color]) -> Image:
	var image: Image = Image.create(len(colors), 1, false, Image.FORMAT_RGBA8)
	for i: int in len(colors):
		image.set_pixel(i, 0, colors[i])
	return image


func _bounds_cases() -> Array[Array]:
	var cases: Array[Array] = []
	for crop: String in CROPS:
		cases.append([crop, "signal", SIGNAL])
		cases.append([crop, "kobolt", KOBOLT])
	return cases


func test_twin_error_bounds(
	crop: String, target_name: String, target: Color, _test_parameters := _bounds_cases()
) -> void:
	var src: Image = RecolourStats.load_fixture("src_%s.png" % crop)
	var truth: Image = RecolourStats.load_fixture("truth_%s_%s.png" % [target_name, crop])
	var stats: Dictionary[String, float] = RecolourStats.measure(
		src, truth, TeamRecolour.recolour(src, target)
	)
	assert_float(stats["team_px"]).is_greater(500.0)
	assert_float(stats["mean"]).is_less_equal(MEAN_MAX)
	assert_float(stats["p99"]).is_less_equal(P99_MAX)
	assert_float(stats["over12_share"]).is_less_equal(OVER12_MAX)
	assert_float(stats["fringe"]).is_less_equal(FRINGE_MAX)


func test_fixture_frames_have_no_clipped_sentinel() -> void:
	for crop: String in CROPS:
		(
			assert_int(
				RecolourStats.clipped_sentinel(RecolourStats.load_fixture("src_%s.png" % crop))
			)
			. is_equal(0)
		)


func test_recolour_leaves_no_key_behind() -> void:
	# The frame's coverage after the recolour is a small remainder of the edge pixels, never the key.
	for crop: String in CROPS:
		var src: Image = RecolourStats.load_fixture("src_%s.png" % crop)
		var before: float = TeamRecolour.coverage(src)
		for target: Color in [SIGNAL, KOBOLT]:
			var after: float = TeamRecolour.coverage(TeamRecolour.recolour(src, target))
			assert_float(after).is_less(before * 0.02)


func test_sentinel_mid_becomes_the_target_mid() -> void:
	for target: Color in [SIGNAL, KOBOLT, Color("#F26A5E"), Color("#FFFFFF")]:
		var out: Color = TeamRecolour.recolour(_pixel(0xD2, 0x34, 0xD2), target).get_pixel(0, 0)
		assert_int(absi(out.r8 - target.r8)).is_less_equal(1)
		assert_int(absi(out.g8 - target.g8)).is_less_equal(1)
		assert_int(absi(out.b8 - target.b8)).is_less_equal(1)


func test_non_team_pixels_and_alpha_are_copied_exactly() -> void:
	var colors: Array[Color] = [
		Color8(120, 125, 131, 255),  # steel
		Color8(12, 12, 14, 255),  # dark trim
		Color8(200, 90, 40, 255),  # a warm paint outside the key band
		Color8(40, 200, 90, 255),  # green
		Color8(60, 90, 220, 255),  # blue
		Color8(255, 255, 255, 255),  # white
		Color8(0, 0, 0, 0),  # nothing
		Color8(210, 52, 210, 0),  # sentinel on a transparent texel: colour recoloured, alpha kept
		Color8(210, 52, 210, 77),  # half alpha: alpha kept
	]
	var src: Image = _strip(colors)
	var out: Image = TeamRecolour.recolour(src, SIGNAL)
	for i: int in 7:
		assert_object(out.get_pixel(i, 0)).is_equal(src.get_pixel(i, 0))
	assert_int(out.get_pixel(7, 0).a8).is_equal(0)
	assert_int(out.get_pixel(8, 0).a8).is_equal(77)
	assert_int(out.get_pixel(8, 0).r8).is_not_equal(210)


func test_recolour_does_not_touch_its_input_and_takes_other_formats() -> void:
	var src: Image = _pixel(0xD2, 0x34, 0xD2)
	var before: PackedByteArray = src.get_data()
	TeamRecolour.recolour(src, SIGNAL)
	assert_array(src.get_data()).is_equal(before)
	var rgb: Image = src.duplicate()
	rgb.convert(Image.FORMAT_RGB8)
	var out: Image = TeamRecolour.recolour(rgb, SIGNAL)
	assert_int(out.get_format()).is_equal(Image.FORMAT_RGBA8)
	assert_int(absi(out.get_pixel(0, 0).r8 - SIGNAL.r8)).is_less_equal(1)


func test_recolour_to_the_sentinel_is_the_identity() -> void:
	var src: Image = RecolourStats.load_fixture("src_hull.png")
	var out: Image = TeamRecolour.recolour(src, SENTINEL)
	var a: PackedByteArray = src.get_data()
	var b: PackedByteArray = out.get_data()
	var worst: int = 0
	for i: int in len(a):
		worst = maxi(worst, absi(a[i] - b[i]))
	assert_int(worst).is_less_equal(1)


func test_coverage_is_exact_on_crafted_pixels() -> void:
	assert_float(TeamRecolour.coverage(_pixel(0xD2, 0x34, 0xD2))).is_equal_approx(1.0, 1.0e-4)
	for grey: int in [0, 1, 40, 128, 255]:
		assert_float(TeamRecolour.coverage(_pixel(grey, grey, grey))).is_equal(0.0)
	var not_key: Array[Array] = [[232, 104, 31], [63, 111, 224], [40, 200, 90], [255, 255, 0]]
	for rgb: Array in not_key:
		assert_float(TeamRecolour.coverage(_pixel(rgb[0], rgb[1], rgb[2]))).is_equal(0.0)


func test_coverage_counts_only_opaque_pixels() -> void:
	var colors: Array[Color] = [
		Color8(0xD2, 0x34, 0xD2, 255),
		Color8(0xD2, 0x34, 0xD2, 128),  # the first opaque alpha
		Color8(0xD2, 0x34, 0xD2, 127),
		Color8(0xD2, 0x34, 0xD2, 0),
	]
	var strip: Image = _strip(colors)
	assert_float(TeamRecolour.coverage(strip)).is_equal_approx(2.0, 1.0e-4)
	assert_int(TeamRecolour.opaque_count(strip)).is_equal(2)


func test_coverage_of_a_mix_is_the_key_share() -> void:
	# A pixel that is the sentinel at a share t over a grey of linear value A_s.r has min(R, B) of
	# A_s.r and R - G of t * (A_s.r - A_s.g), so w is exactly t.
	var a_s: Vector3 = TeamRecolour.albedo(SENTINEL)
	var colors: Array[Color] = []
	var want: float = 0.0
	for t: float in [0.25, 0.5, 0.75]:
		var mixed: Vector3 = a_s * t + Vector3.ONE * a_s.x * (1.0 - t)
		colors.append(
			Color(
				TeamRecolour.to_srgb(mixed.x),
				TeamRecolour.to_srgb(mixed.y),
				TeamRecolour.to_srgb(mixed.z)
			)
		)
		want += t
	# 8-bit rounding of three channels moves w by about 0.01 a pixel.
	assert_float(TeamRecolour.coverage(_strip(colors))).is_equal_approx(want, 0.05)


func test_coverage_is_the_hue_share_not_the_brightness() -> void:
	# The sentinel lit dark is still all team: the light is recovered in E, not in w.
	var a_s: Vector3 = TeamRecolour.albedo(SENTINEL)
	var dark: Vector3 = a_s * 0.2
	var pixel: Color = Color(
		TeamRecolour.to_srgb(dark.x), TeamRecolour.to_srgb(dark.y), TeamRecolour.to_srgb(dark.z)
	)
	assert_float(TeamRecolour.coverage(_strip([pixel]))).is_equal_approx(1.0, 0.03)


func test_key_weight_is_zero_without_light() -> void:
	var a_s: Vector3 = TeamRecolour.albedo(SENTINEL)
	assert_float(TeamRecolour.key_weight(0.0, 0.0, 0.0, a_s)).is_equal(0.0)
	assert_float(TeamRecolour.key_weight(0.00005, 0.0, 0.00005, a_s)).is_equal(0.0)
	assert_float(TeamRecolour.key_weight(a_s.x, a_s.y, a_s.z, a_s)).is_equal_approx(1.0, 1.0e-6)


func test_the_shader_defaults_are_the_twins_albedos() -> void:
	# The defaults are for a reader's sake (the pass always sets both); the dummy renderer does not
	# compile the shader, so the numbers are read from its source, to three significant digits.
	var shader: Shader = load(TeamRecolourPass.SHADER_PATH) as Shader
	assert_object(shader).is_not_null()
	assert_vector(_default_of(shader.code, "source_albedo")).is_equal_approx(
		TeamRecolour.albedo(SENTINEL), Vector3.ONE * 0.002
	)
	assert_vector(_default_of(shader.code, "target_albedo")).is_equal_approx(
		TeamRecolour.albedo(SIGNAL), Vector3.ONE * 0.002
	)


func _default_of(code: String, uniform_name: String) -> Vector3:
	var expression: RegEx = RegEx.create_from_string(
		uniform_name + "\\s*=\\s*vec3\\(([^,]+),([^,]+),([^)]+)\\)"
	)
	var found: RegExMatch = expression.search(code)
	assert_object(found).is_not_null()
	if found == null:
		return Vector3.INF
	return Vector3(
		found.get_string(1).to_float(),
		found.get_string(2).to_float(),
		found.get_string(3).to_float()
	)


func test_the_pass_does_not_run_under_the_dummy_renderer() -> void:
	# gdUnit4 runs headless: the display server is the dummy, so the strip stays in the sentinel.
	assert_bool(TeamRecolourPass.available()).is_false()
	var node: TeamRecolourPass = auto_free(TeamRecolourPass.new())
	var strip: Image = RecolourStats.load_fixture("src_hull.png")
	var out: Image = node.recolour(strip, SIGNAL)
	assert_bool(node.used_gpu).is_false()
	assert_array(out.get_data()).is_equal(strip.get_data())
	assert_object(out).is_not_same(strip)
