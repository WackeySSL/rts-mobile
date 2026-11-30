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


## The back-edge crest reads as an edge (P688d): a light lip on the plateau's edge (texels lighter
## than the top) and two dark cast-shadow bands just beyond it on the lower ground (texels much
## darker than the top), both in the terrain's own hue; the shadow bands are darker than the old
## 0.80 outline.
func test_a_crest_rim_has_a_light_lip_and_a_dark_shadow_band() -> void:
	for terrain: StringName in TOPS:
		var top: Color = _tone(_image(terrain, &"wall_top", "0"), 40.0)
		for mask: String in ["n", "ne", "nw"]:
			var rim: Image = _image(terrain, &"wall_rim", mask)
			var lip: int = 0
			var dark: int = 0
			for y: int in rim.get_height():
				for x: int in rim.get_width():
					var c: Color = rim.get_pixel(x, y)
					if c.a < 0.99:
						continue
					lip += int(c.v > top.v + 0.05)
					dark += int(c.v < top.v - 0.20)
			(
				assert_int(lip)
				. override_failure_message("%s rim %s: %d lip texels" % [terrain, mask, lip])
				. is_greater(150 if mask == "n" else 70)
			)
			(
				assert_int(dark)
				. override_failure_message("%s rim %s: %d shadow texels" % [terrain, mask, dark])
				. is_greater(150 if mask == "n" else 70)
			)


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
