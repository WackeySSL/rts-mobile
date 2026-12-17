extends GdUnitTestSuite
## The back edge of a plateau and the ramps that climb towards the camera (plan row P688d, ADR 0055
## R5), measured on the baked PNGs of the standard kit.

const KIT: String = "res://assets/art/terrain/kit.tres"
const TOPS: Array[StringName] = [&"grass", &"sand", &"scrub"]


func _image(terrain: StringName, kind: StringName, mask: String) -> Image:
	var kit: TerrainKitDef = load(KIT) as TerrainKitDef
	var image: Image = Image.new()
	image.load_png_from_buffer(
		FileAccess.get_file_as_bytes(kit.path_of(terrain, kind, StringName(mask)))
	)
	return image


## The mean saturation and value of the top diamond of a wall canvas (20 % in from its edge).
func _tone(image: Image, centre_y: float) -> Color:
	var total: Vector3 = Vector3.ZERO
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			var edge: float = absf(x + 0.5 - 64.0) / 64.0 + absf(y + 0.5 - centre_y) / 32.0
			if c.a > 0.99 and edge < 0.8:
				total += Vector3(0.0, c.s, c.v)
				count += 1
	return Color.from_hsv(0.0, total.y / count, total.z / count)


## The value at fraction `at` (0 to 1) of the opaque texels, sorted dark to light.
func _percentile(image: Image, at: float) -> float:
	var values: PackedFloat32Array = PackedFloat32Array()
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.9:
				values.append(c.v)
	values.sort()
	return values[int(float(values.size() - 1) * at)]


## The back-edge crest reads as a cliff edge (P688d round 2): a light lip on the plateau's edge
## (texels lighter than the top), a dark drop line right beyond it (opaque, much darker than the
## top) and a soft cast shadow on the lower ground that FADES OUT: darkest next to the edge, then
## falling smoothly, at least 6 texels wide, never a hard band. Since row 254 the shadow is its own
## piece (`wall_rim_shade`, drawn with nearest filtering): the rim keeps the lip and the drop line.
func test_a_crest_rim_has_a_light_lip_a_drop_line_and_a_soft_fading_shadow() -> void:
	for terrain: StringName in TOPS:
		var top: Color = _tone(_image(terrain, &"wall_top", "0"), 40.0)
		for mask: String in ["n", "ne", "nw"]:
			var rim: Image = _image(terrain, &"wall_rim", mask)
			var lip: int = 0
			var drop: int = 0
			for y: int in rim.get_height():
				for x: int in rim.get_width():
					var c: Color = rim.get_pixel(x, y)
					lip += int(c.a > 0.99 and c.v > top.v + 0.05)
					drop += int(c.a > 0.8 and c.v < top.v - 0.25)
			(
				assert_int(lip)
				. override_failure_message("%s %s lip %d" % [terrain, mask, lip])
				. is_greater(150 if mask == "n" else 70)
			)
			(
				assert_int(drop)
				. override_failure_message("%s %s drop %d" % [terrain, mask, drop])
				. is_greater(50 if mask == "n" else 25)
			)  # The line alone since row 254, no shadow under.
			var shade: Image = _image(terrain, &"wall_rim_shade", mask)
			for east: bool in [true, false] if mask == "n" else [mask == "ne"]:
				_assert_fading_shadow(shade, east, "%s %s" % [terrain, mask])
				_assert_no_shadow_beyond_the_drop(rim, east, "%s %s" % [terrain, mask])


## The row of the edge in column `x` of a crest canvas: the top's apex is `CREST_HEAD` + 16 down.
func _edge_row(x: int, east: bool) -> int:
	var u: float = (float(x) + 0.5 - 64.0) / 64.0
	return int(40.0 + TerrainKitDef.CREST_HEAD + 32.0 * ((u - 1.0) if east else (-1.0 - u)))


## The alpha of a column above the edge, from the drop line out: strong first, then falling
## (never rising by more than 3 %), reaching nothing at least 6 texels out.
func _assert_fading_shadow(shade: Image, east: bool, label: String) -> void:
	var x: int = 96 if east else 32
	var alphas: Array[float] = []
	# From 3 texels over the edge: the texel by the drop line is only partly shadow (the line is
	# the rim's, row 254).
	for y: int in range(_edge_row(x, east) - 3, 0, -1):
		var a: float = shade.get_pixel(x, y).a
		if a <= 0.0:
			break
		alphas.append(a)
	(
		assert_int(alphas.size())
		. override_failure_message("%s: shadow %s" % [label, alphas])
		. is_greater(5)
	)
	assert_float(alphas[0]).is_greater(0.3)
	assert_float(alphas[-1]).is_less(0.12)
	for i: int in range(1, alphas.size()):
		assert_float(alphas[i]).override_failure_message("%s: shadow %s" % [label, alphas]).is_less(
			alphas[i - 1] + 0.03
		)


## The split (row 254): the rim carries no shadow beyond its drop line, so nothing of the long
## shadow is drawn with linear filtering.
func _assert_no_shadow_beyond_the_drop(rim: Image, east: bool, label: String) -> void:
	var x: int = 96 if east else 32
	for y: int in range(_edge_row(x, east) - 4, -1, -1):
		(
			assert_float(rim.get_pixel(x, y).a)
			. override_failure_message("%s: rim texel (%d, %d) over its drop" % [label, x, y])
			. is_equal(0.0)
		)


## The split (row 254): a shadow piece is the shadow alone, no texel lighter than the ground under
## it, so no part of the lip is drawn with nearest filtering.
func test_a_crest_shadow_piece_holds_no_lip() -> void:
	for terrain: StringName in TOPS:
		var top: Color = _tone(_image(terrain, &"wall_top", "0"), 40.0)
		for mask: String in ["n", "ne", "nw", "inner_n"]:
			var shade: Image = _image(terrain, &"wall_rim_shade", mask)
			var used: int = 0
			for y: int in shade.get_height():
				for x: int in shade.get_width():
					var c: Color = shade.get_pixel(x, y)
					if c.a > 0.0:
						used += 1
						(
							assert_float(c.v)
							. override_failure_message(
								(
									"%s %s shade (%d, %d) is lighter than the ground"
									% [terrain, mask, x, y]
								)
							)
							. is_less(top.v)
						)
			assert_int(used).is_greater(100)


## Neighbouring crest cells join with no break (round 1 showed a dashed line: the bands' sheared
## ends were cut at the canvas side). The `ne` shadow's last column and the next cell's first
## column (a cell to the se is 64 texels over and 32 down) carry the same alpha within 0.25, and
## the same for the `nw` shadow against the cell to the sw.
func test_neighbouring_crest_cells_join_without_a_break() -> void:
	var head: int = TerrainKitDef.CREST_HEAD
	for terrain: StringName in TOPS:
		var ne: Image = _image(terrain, &"wall_rim_shade", "ne")
		var nw: Image = _image(terrain, &"wall_rim_shade", "nw")
		var checked: int = 0
		for y: int in range(head + 24, head + 37):
			var here: float = ne.get_pixel(127, y).a
			var next: float = ne.get_pixel(64, y - 32).a
			(
				assert_float(absf(here - next))
				. override_failure_message(
					"%s ne joint row %d: %.2f against %.2f" % [terrain, y, here, next]
				)
				. is_less(0.25)
			)
			var west: float = nw.get_pixel(0, y).a
			var next_west: float = nw.get_pixel(63, y - 32).a
			(
				assert_float(absf(west - next_west))
				. override_failure_message(
					"%s nw joint row %d: %.2f against %.2f" % [terrain, y, west, next_west]
				)
				. is_less(0.25)
			)
			checked += int(here > 0.02 or west > 0.02)
		assert_int(checked).is_greater(8)


## The ramps that climb towards the camera (se, sw, the back corner s) are seen across the fall line
## and carry the drop cues of P688d: a dark band at the foot and terrace lines (a dark riser and a
## lit tread every 16 of the 64 tone steps), each a function of the height only, so the colour is
## the same slope colour as the ne and nw pieces (the same hue) and no seam shows at a joint.
## Measured:
## the tone spread of the upper pieces is wider than the camera-facing ones', the foot of the low
## piece is darker than its middle, and the hue matches the ne and nw pieces' within 3 degrees.
func test_the_ramps_that_climb_towards_the_camera_carry_terrace_lines_and_a_foot_band() -> void:
	var facing: float = 0.0
	for dir: String in ["ne", "nw"]:
		var image: Image = _image(&"rock", &"ramp", "%s_high_plain" % dir)
		facing = maxf(facing, _percentile(image, 0.95) - _percentile(image, 0.05))
	for dir: String in ["se", "sw"]:
		var high: Image = _image(&"rock", &"ramp", "%s_high_plain" % dir)
		assert_float(_percentile(high, 0.95) - _percentile(high, 0.05)).is_greater(facing + 0.03)
		var low: Image = _image(&"rock", &"ramp", "%s_low_plain" % dir)
		assert_float(_percentile(low, 0.02)).is_less(_percentile(low, 0.5) * 0.65)
		for other: String in ["ne", "nw"]:
			var gap: float = absf(
				_mean_hue(low) - _mean_hue(_image(&"rock", &"ramp", "%s_low_plain" % other))
			)
			assert_float(minf(gap, 360.0 - gap)).is_less(3.0)
	var inner: Image = _image(&"rock", &"ramp_corner", "s_inner")
	var north: Image = _image(&"rock", &"ramp_corner", "n_inner")
	assert_float(_percentile(inner, 0.95) - _percentile(inner, 0.05)).is_greater(0.12)
	var gap: float = absf(_mean_hue(inner) - _mean_hue(north))
	assert_float(minf(gap, 360.0 - gap)).is_less(3.0)


## The mean hue, degrees, of the opaque texels (a circular mean).
func _mean_hue(image: Image) -> float:
	var angle: Vector2 = Vector2.ZERO
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.9 and c.v >= 0.25:
				angle += Vector2.from_angle(c.h * TAU)
	return fposmod(rad_to_deg(angle.angle()), 360.0)
