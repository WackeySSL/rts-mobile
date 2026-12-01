extends GdUnitTestSuite
## The flames, the glow and the jet (ADR 0059 section 2, plan row P771), headless: the twin's maths
## (the ramp, the noise, the flicker on match time only, the local UV of the UV cell), the colour
## rule of a rendered flame (Michael's answer 2: at most 25 % of its opaque texels in the 1.6 to
## 45.3 degree hue band at saturation 0.30 or more, a yellow-white core), the shader's source scan,
## and the ring's coded quads. The shader against its twin is tests/render/render_fx_passthrough.gd
## (CI, xvfb-run); the anchoring on real sheets is test_damage_fx_burn.gd's and its neighbours'.

const SHADER: String = "res://game/view/fx_uber.gdshader"
const LOOK: LifeSettings = preload("res://data/life_settings.tres")
const BAND_LOW: float = 1.6
const BAND_HIGH: float = 45.3
const MIN_SAT: float = 0.30
const OPAQUE: float = 0.25  ## A texel is opaque (shows) from this much of its brightest channel.
const SIDE: int = 48


func test_the_ramp_runs_from_its_first_stop_to_its_last_through_the_data() -> void:
	var stops: PackedColorArray = LOOK.flame_ramp
	assert_int(stops.size()).is_equal(5)
	for stop: int in 5:
		var want: Vector3 = Vector3(stops[stop].r, stops[stop].g, stops[stop].b)
		assert_vector(FxShade.ramp(stop / 4.0, LOOK)).is_equal_approx(want, Vector3.ONE * 1e-6)
	assert_vector(FxShade.ramp(-1.0, LOOK)).is_equal(FxShade.ramp(0.0, LOOK))
	assert_vector(FxShade.ramp(2.0, LOOK)).is_equal(FxShade.ramp(1.0, LOOK))
	var mid: Vector3 = FxShade.ramp(0.125, LOOK)  # Half way between the first two.
	assert_float(mid.x).is_equal_approx((stops[0].r + stops[1].r) * 0.5, 1e-6)
	# Hotter is brighter: green and blue never fall along the ramp.
	for step: int in 20:
		var cold: Vector3 = FxShade.ramp(step / 20.0, LOOK)
		var hot: Vector3 = FxShade.ramp((step + 1) / 20.0, LOOK)
		assert_float(hot.y).is_greater_equal(cold.y - 1e-6)
		assert_float(hot.z).is_greater_equal(cold.z - 1e-6)


func test_the_script_defaults_are_the_data_files_numbers() -> void:
	var fresh: LifeSettings = LifeSettings.new()
	assert_array(fresh.flame_ramp).is_equal(LOOK.flame_ramp)
	assert_float(fresh.flame_flicker).is_equal(LOOK.flame_flicker)
	assert_float(fresh.flame_cool).is_equal(LOOK.flame_cool)
	assert_that(fresh.glow_color).is_equal(LOOK.glow_color)


func test_the_noise_is_the_bilinear_of_its_texels_and_wraps() -> void:
	# On a texel's centre the value is the texel; half way it is the mean of the neighbours.
	assert_float(FxNoise.value(10.5 / 128.0, 20.5 / 128.0)).is_equal_approx(
		FxNoise.texel(10, 20), 1e-6
	)
	var half: float = FxNoise.value(11.0 / 128.0, 20.5 / 128.0)
	assert_float(half).is_equal_approx((FxNoise.texel(10, 20) + FxNoise.texel(11, 20)) * 0.5, 1e-6)
	assert_float(FxNoise.value(1.25, 2.5)).is_equal_approx(FxNoise.value(0.25, 0.5), 1e-6)


func test_the_local_uv_is_the_cells_bytes_filtered_and_within_a_byte_of_the_ideal() -> void:
	assert_that(FxShade.local_uv(Vector2(0.0, 0.0))).is_equal(Vector2(0.0, 0.0))
	assert_that(FxShade.local_uv(Vector2(1.0, 1.0))).is_equal(Vector2(1.0, 1.0))
	assert_that(FxShade.local_uv(Vector2(-3.0, 9.0))).is_equal(Vector2(0.0, 1.0))
	for step: int in 101:
		var u: float = step / 100.0
		var got: Vector2 = FxShade.local_uv(Vector2(u, 1.0 - u))
		assert_float(got.x).is_equal_approx(u, 0.5 / 255.0 + 1e-6)
		assert_float(got.y).is_equal_approx(1.0 - u, 0.5 / 255.0 + 1e-6)
	# At a texel of the cell it is that texel's byte.
	var at: Vector2 = FxShade.local_uv(Vector2(10.0 / 63.0, 63.0 / 63.0))
	assert_float(at.x * 255.0).is_equal_approx(float(FxUvCell.byte_of(10)), 1e-3)


func test_the_cell_is_64_square_with_its_texel_in_red_and_green() -> void:
	var image: Image = FxUvCell.image()
	assert_that(image.get_size()).is_equal(Vector2i(64, 64))
	for index: int in [0, 1, 31, 62, 63]:
		var texel: Color = image.get_pixel(index, 63 - index)
		assert_int(texel.r8).is_equal(FxUvCell.byte_of(index))
		assert_int(texel.g8).is_equal(FxUvCell.byte_of(63 - index))
		assert_int(texel.b8).is_equal(0)
		assert_int(texel.a8).is_equal(255)
	assert_int(FxUvCell.byte_of(0)).is_equal(0)
	assert_int(FxUvCell.byte_of(63)).is_equal(255)
	assert_that(FxUvCell.inset(Rect2(10, 20, 64, 64))).is_equal(Rect2(10.5, 20.5, 63, 63))


func test_a_flame_is_deterministic_and_only_match_time_changes_its_flicker() -> void:
	var code: Color = FxShade.encode(FxShade.Mode.FLAME, 0.1, 77, 1.0)
	var first: float = _sum(code, 1000.0)
	assert_float(_sum(code, 1000.0)).is_equal(first)  # The same inputs, the same flame.
	assert_float(_sum(code, 1120.0)).is_not_equal(first)  # Match time moves it.
	assert_float(_sum(code, 1000.0 + 1000.0 / 15.0)).is_not_equal(first)  # Even one tick.
	var other: Color = FxShade.encode(FxShade.Mode.FLAME, 0.1, 78, 1.0)
	assert_float(_sum(other, 1000.0)).is_not_equal(first)  # The seed gives another flame.
	var spot: Color = FxShade.shade_local(code, Color.BLACK, Vector2(0.5, 0.9), 1000.0, LOOK)
	assert_float(spot.a).is_equal(0.0)  # Added, never mixed.


func test_the_flame_has_its_base_at_the_bottom_and_tapers_and_the_jet_lies_down() -> void:
	var code: Color = FxShade.encode(FxShade.Mode.FLAME, 0.0, 12, 1.0)
	var base: float = _lit_width(code, 0.75)
	var tip: float = _lit_width(code, 0.3)
	assert_float(base).is_greater(tip)
	assert_float(_lit_width(code, 0.0)).is_less(base)  # Nothing at the very top.
	var jet: Color = FxShade.encode(FxShade.Mode.JET, 0.0, 12, 1.0)
	# The same flame turned: bright near u = 0 (its base, past its fading foot), gone at u = 1.
	var near: Color = FxShade.shade_local(jet, Color.BLACK, Vector2(0.4, 0.5), 0.0, LOOK)
	var far: Color = FxShade.shade_local(jet, Color.BLACK, Vector2(0.98, 0.5), 0.0, LOOK)
	assert_float(maxf(near.r, maxf(near.g, near.b))).is_greater(0.3)
	assert_float(maxf(far.r, maxf(far.g, far.b))).is_less(0.1)


func test_the_base_of_a_fresh_flame_fades_out_irregularly_with_no_bright_straight_edge() -> void:
	# The quad is cut at the anchor, so its lowest rows must not hold a bright band across the body.
	var worst_row: float = 0.0
	var longest: int = 0
	var core: float = 0.0
	for seed_byte: int in [3, 90, 177, 250]:
		var code: Color = FxShade.encode(FxShade.Mode.FLAME, 0.0, seed_byte, 1.0)
		for ms: float in [0.0, 400.0, 1234.0]:
			var run: int = 0
			for x: int in 64:
				var luv: Vector2 = Vector2((x + 0.5) / 64.0, 1.0 - 0.5 / 64.0)  # The bottom row.
				var out: Color = FxShade.shade_local(code, Color.BLACK, luv, ms, LOOK)
				var top: float = maxf(out.r, maxf(out.g, out.b))
				worst_row = maxf(worst_row, top)
				run = run + 1 if top > 0.5 else 0
				longest = maxi(longest, run)
			for y: int in 64:
				var mid: Color = FxShade.shade_local(
					code, Color.BLACK, Vector2(0.5, (y + 0.5) / 64.0), ms, LOOK
				)
				core = maxf(core, maxf(mid.r, maxf(mid.g, mid.b)))
	assert_float(core).is_greater(0.95)
	assert_float(worst_row).is_less(0.4)  # Well below the core's.
	assert_int(longest).is_less(4)  # Never a run of bright texels along the foot.


func test_the_glow_is_a_radial_ramp_in_the_looks_colour() -> void:
	var code: Color = FxShade.encode(FxShade.Mode.GLOW, 0.0, 0, 1.0)
	var centre: Color = FxShade.shade_local(code, Color.BLACK, Vector2(0.5, 0.5), 0.0, LOOK)
	assert_float(centre.r).is_equal_approx(LOOK.glow_color.r, 1e-6)
	assert_float(centre.g).is_equal_approx(LOOK.glow_color.g, 1e-6)
	assert_float(centre.a).is_equal(0.0)
	var half: Color = FxShade.shade_local(code, Color.BLACK, Vector2(0.75, 0.5), 0.0, LOOK)
	assert_float(half.r).is_equal_approx(LOOK.glow_color.r * 0.25, 1e-6)  # (1 - 0.5) squared.
	var rim: Color = FxShade.shade_local(code, Color.BLACK, Vector2(1.0, 0.5), 0.0, LOOK)
	assert_float(rim.r).is_equal(0.0)
	var dim: Color = FxShade.shade_local(
		FxShade.encode(FxShade.Mode.GLOW, 0.0, 0, 0.5), Color.BLACK, Vector2(0.5, 0.5), 0.0, LOOK
	)
	assert_float(dim.r).is_equal_approx(LOOK.glow_color.r * 128.0 / 255.0, 1e-6)
	# The glow reads no noise: the time changes nothing.
	var then: Color = FxShade.shade_local(code, Color.BLACK, Vector2(0.6, 0.4), 5000.0, LOOK)
	assert_that(then).is_equal(FxShade.shade_local(code, Color.BLACK, Vector2(0.6, 0.4), 0.0, LOOK))


func test_a_rendered_flame_is_mostly_outside_the_team_key_band_with_a_yellow_white_core() -> void:
	var lit: int = 0
	var in_band: int = 0
	var core: int = 0
	var core_ok: int = 0
	for seed_byte: int in [3, 90, 177, 250]:
		for age: float in [0.0, 0.3, 0.6]:
			for ms: float in [0.0, 400.0, 1234.0]:
				var code: Color = FxShade.encode(FxShade.Mode.FLAME, age, seed_byte, 1.0)
				for y: int in SIDE:
					for x: int in SIDE:
						var luv: Vector2 = Vector2((x + 0.5) / SIDE, (y + 0.5) / SIDE)
						var out: Color = FxShade.shade_local(code, Color.BLACK, luv, ms, LOOK)
						var top: float = maxf(out.r, maxf(out.g, out.b))
						if top < OPAQUE:
							continue
						lit += 1
						var colour: Color = Color(out.r / top, out.g / top, out.b / top)
						var hue: float = colour.h * 360.0
						var band: bool = (
							hue >= BAND_LOW and hue <= BAND_HIGH and colour.s >= MIN_SAT
						)
						in_band += 1 if band else 0
						if age == 0.0 and top >= 0.99:  # The core of a fresh flame.
							core += 1
							core_ok += 0 if band else 1
	print("flame colour rule: lit %d in band %d core %d core ok %d" % [lit, in_band, core, core_ok])
	assert_int(lit).is_greater(1000)
	(
		assert_float(float(in_band) / lit)
		. override_failure_message("%d of %d opaque texels in the band" % [in_band, lit])
		. is_less_equal(0.25)
	)
	assert_int(core).is_greater(100)
	assert_float(float(core_ok) / core).is_greater_equal(0.9)  # Yellow-white: hue 46 and up, or pale.


func test_the_shader_reads_no_time_and_no_screen_and_has_no_loops() -> void:
	var code: String = _without_comments(FileAccess.get_file_as_string(SHADER))
	for banned: String in ["TIME", "SCREEN_TEXTURE", "hint_screen_texture", "hint_depth_texture"]:
		assert_bool(_has_word(code, banned)).override_failure_message(banned).is_false()
	assert_bool(_has_word(code, "for")).is_false()  # The four octaves are unrolled.
	assert_bool(_has_word(code, "while")).is_false()
	assert_bool(_has_word(code, "discard")).is_false()
	assert_str(code).contains("highp")
	for banned: String in ["dFdx", "dFdy", "fwidth"]:
		assert_str(code).not_contains(banned)
	# The local UV comes from the cell (`tex.rg`), never from `UV` (page space) in a procedural mode.
	assert_str(code).contains("tex.rg")
	assert_int(code.count("UV")).is_equal(code.count("texture(TEXTURE, UV)"))


func test_the_twin_names_the_same_modes_octaves_and_constants_as_the_shader() -> void:
	var code: String = _without_comments(FileAccess.get_file_as_string(SHADER))
	assert_str(code).contains("mode == 4").contains("mode == 5").contains("mode == 6")
	assert_int(FxShade.Mode.FLAME).is_equal(4)
	assert_int(FxShade.Mode.GLOW).is_equal(5)
	assert_int(FxShade.Mode.JET).is_equal(6)
	assert_array(FxShade.OCTAVES).is_equal([0.0234375, 0.046875, 0.09375, 0.1875])
	for scale: String in ["0.0234375", "0.046875", "0.09375", "0.1875"]:
		assert_str(code).contains(scale)
	for shift: String in ["0.37, 0.61", "0.74, 0.22", "0.11, 0.83"]:
		assert_str(code).contains(shift)


func test_a_coded_kind_draws_nothing_in_draw_unless_it_uses_sprites() -> void:
	var ring: FxRing = FxRing.new()
	ring.setup([&"fire", &"glow", &"spark"] as Array[StringName], 3)
	ring.set_coded(0, FxShade.Mode.FLAME)
	ring.set_coded(1, FxShade.Mode.GLOW)
	ring.set_pass(1, FxRing.GLOW)
	ring.size_to(8)
	for style: int in 3:
		ring.set_style(style, style, 1000.0, 0.0, 0.0, Vector2.ONE, 1.0, 0.0)
		ring.add(style, Vector2(100.0, 100.0), 0.0, style)
	ring.plan(100.0)
	assert_int(ring.quad_count()).is_equal(3)
	var item: Painter = auto_free(Painter.new())
	add_child(item)
	var page: Texture2D = FxPage.shared().texture()
	assert_int(await _painted(ring, item, page)).is_equal(1)  # The spark only.
	await _coded(ring, item, page)
	assert_int(ring.drawn_coded()).is_equal(2)
	ring.use_sprites = true  # Reduced: the old sprites, no coded quad.
	assert_int(await _painted(ring, item, page)).is_equal(3)
	await _coded(ring, item, page)
	assert_int(ring.drawn_coded()).is_equal(0)


func test_a_coded_flames_box_is_cut_at_the_anchor_and_a_jets_at_its_base_edge() -> void:
	var ring: FxRing = FxRing.new()
	ring.setup([&"fire", &"jet", &"glow"] as Array[StringName], 3)
	ring.set_coded(0, FxShade.Mode.FLAME)
	ring.set_coded(1, FxShade.Mode.JET)
	ring.set_coded(2, FxShade.Mode.GLOW)
	ring.size_to(8)
	for style: int in 3:
		ring.set_style(style, style, 1000.0, 0.0, 0.0, Vector2.ONE, 1.0, 0.0)
	var spot: Vector2 = Vector2(300.0, 200.0)
	ring.add(0, spot, 0.0, 0)
	ring.add(1, spot, 0.0, 0, 0)
	ring.add(1, spot, 0.0, 0, 1)  # Mirrored.
	ring.add(2, spot, 0.0, 0)
	ring.plan(0.0)
	assert_int(ring.quad_count()).is_equal(4)
	for index: int in ring.quad_count():
		(
			assert_float(ring.quad_base(index).distance_to(spot))
			. override_failure_message("quad %d" % index)
			. is_less(0.01)
		)
	var fire: Rect2 = ring.coded_rect(0)
	assert_float(fire.end.y).is_equal_approx(spot.y, 0.01)
	assert_float(fire.size.y).is_less(ring.quad_rect(0).size.y)  # The 4 px under the anchor go.
	assert_float(ring.coded_rect(3).get_center().distance_to(spot)).is_less(0.01)


## Quads the three passes of `draw` paint, inside a real `_draw`.
func _painted(ring: FxRing, item: Painter, page: Texture2D) -> int:
	var painted: Array[int] = [0]
	item.action = func(host: CanvasItem) -> void:
		for pass_of: int in FxRing.PASSES:
			ring.draw(host, page, pass_of)
			painted[0] += ring.drawn(pass_of)
	item.queue_redraw()
	await await_idle_frame()
	return painted[0]


## `draw_coded` inside a real `_draw`.
func _coded(ring: FxRing, item: Painter, page: Texture2D) -> void:
	item.action = func(host: CanvasItem) -> void: ring.draw_coded(host, page)
	item.queue_redraw()
	await await_idle_frame()


## Runs `action` in its `_draw`.
class Painter:
	extends Node2D
	var action: Callable = Callable()

	func _draw() -> void:
		if action.is_valid():
			action.call(self)


## The brightness of a 16 by 16 grid over the flame's quad.
func _sum(code: Color, now_ms: float) -> float:
	var total: float = 0.0
	for y: int in 16:
		for x: int in 16:
			var luv: Vector2 = Vector2((x + 0.5) / 16.0, (y + 0.5) / 16.0)
			var out: Color = FxShade.shade_local(code, Color.BLACK, luv, now_ms, LOOK)
			total += out.r + out.g + out.b
	return total


func _lit_width(code: Color, v: float) -> float:
	var width: float = 0.0
	for x: int in 64:
		var luv: Vector2 = Vector2((x + 0.5) / 64.0, v)
		var out: Color = FxShade.shade_local(code, Color.BLACK, luv, 0.0, LOOK)
		width += 1.0 if maxf(out.r, maxf(out.g, out.b)) > 0.1 else 0.0
	return width


func _has_word(text: String, word: String) -> bool:
	var pattern: RegEx = RegEx.create_from_string("\\b" + word + "\\b")
	return pattern.search(text) != null


func _without_comments(text: String) -> String:
	var kept: PackedStringArray = PackedStringArray()
	for line: String in text.split("\n"):
		var cut: int = line.find("//")
		kept.append(line if cut < 0 else line.substr(0, cut))
	return "\n".join(kept)
