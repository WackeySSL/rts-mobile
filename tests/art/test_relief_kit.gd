extends GdUnitTestSuite
## The relief kit (plan row P688, ADR 0055 sections 9 and 10), headless: every new key exists and
## is listed, the canvas and origin contract per kind, the light order on the crests, cheeks and
## ramps, the foam foot's sides, and the relief band's rows on the sorted page. The look is
## Michael's, not tested.

const Contract: GDScript = preload("res://tests/art/relief_contract.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const SHADE: int = 140
const BAND_ROWS_MAX: int = 640  ## ADR 0055 section 9: the relief band, walls included.
const FOAM: PackedStringArray = ["side_ne", "side_nw", "outer_n", "inner_n"]
const RIM: PackedStringArray = ["ne", "nw", "n", "inner_n"]
const SPAN_LIFT: Dictionary[String, Vector2] = {
	"low": Vector2(0.0, 0.5), "high": Vector2(0.5, 1.0), "whole": Vector2(0.0, 1.0)
}
const ASCENT: Dictionary[String, Vector2] = {
	"nw": Vector2(-1, 0), "se": Vector2(1, 0), "ne": Vector2(0, -1), "sw": Vector2(0, 1)
}


func _kit() -> TerrainKitDef:
	return load(KIT) as TerrainKitDef


func _image(kind_terrain: StringName, kind: StringName, mask: String) -> Image:
	var image: Image = Image.new()
	var path: String = _kit().path_of(kind_terrain, kind, StringName(mask))
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
	return image


## The mean value of the opaque texels that `grey` picks (a rock face: low saturation) or not.
func _mean(image: Image, grey: int) -> float:
	var total: float = 0.0
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.9 and (grey < 0 or (c.s < 0.16) == (grey == 1)):
				total += c.v
				count += 1
	return total / maxi(count, 1)


func _first_row(image: Image) -> int:
	return image.get_used_rect().position.y


func test_every_relief_key_is_listed_and_has_its_piece() -> void:
	var kit: TerrainKitDef = _kit()
	assert_array(kit.masks[&"ramp"]).is_equal(Contract.ramp_masks())
	assert_int(kit.masks[&"ramp"].size()).is_equal(22)
	assert_array(kit.masks[&"foam"]).is_equal(FOAM)
	for mask: String in Contract.ramp_masks():
		assert_bool(kit.has_piece(&"rock", &"ramp", StringName(mask))).is_true()
	# No whole_plain towards the camera: that ramp is edge-on, so it has no key.
	for dir: String in ["se", "sw"]:
		assert_bool(kit.has_piece(&"rock", &"ramp", StringName(dir + "_whole_plain"))).is_false()
	for terrain: StringName in Contract.TOPS:
		assert_array(kit.variants_of(terrain, &"wall_top")).is_equal(PackedInt32Array([0, 1]))
		assert_bool(kit.stone_variants.has(StringName("%s/wall_top" % terrain))).is_false()  # plain
		for mask: String in RIM:
			assert_bool(kit.has_piece(terrain, &"wall_rim", StringName(mask))).is_true()
	for mask: String in FOAM:
		assert_bool(kit.has_piece(&"water", &"foam", StringName(mask))).is_true()
	assert_array(kit.variants_of(&"rock", &"wall_top")).has_size(9)  # the stones stay on rock


## The lowest opaque row among the texels of the columns `x0` to `x1` (inclusive), -1 for none.
func _lowest_in_columns(image: Image, x0: int, x1: int) -> int:
	var found: int = -1
	for x: int in range(x0, x1 + 1):
		for y: int in image.get_height():
			if image.get_pixel(x, y).a > 0.0:
				found = maxi(found, y)
	return found


## Measured on the baked PNGs, not on the contract's constants: every piece has the size its kind
## states, and a top or a rim reaches the diamond's side vertex (x = 0 or 127, 64 texels over the
## ground centre) at the row the origin rule gives, so a wrong crop or origin fails here.
func test_the_canvas_and_origin_of_every_kind_follow_the_contract() -> void:
	var kit: TerrainKitDef = _kit()
	for terrain: StringName in Contract.TOPS:
		for variant: int in kit.variants_of(terrain, &"wall_top"):
			var top: Image = _image(terrain, &"wall_top", str(variant))
			assert_vector(Vector2(top.get_size())).is_equal(Vector2(TerrainKitDef.WALL_CANVAS))
			var o: int = Contract.origin_of(terrain, &"wall_top", str(variant)).y
			assert_int(_lowest_in_columns(top, 0, 1)).is_between(o - 64 - 3, o - 64 + 3)
		for mask: String in RIM:
			var rim: Image = _image(terrain, &"wall_rim", mask)
			assert_vector(Vector2(rim.get_size())).is_equal(Vector2(Contract.CREST_SIZE))
			var o: int = Contract.origin_of(terrain, &"wall_rim", mask).y
			assert_int(o).is_equal(104)  # top-aligned: the cut leaves the origin where it was
			if mask != "inner_n":  # the trims run out to the side vertices
				var side: int = 126 if mask == "ne" else 0
				var at: int = _lowest_in_columns(rim, side, side + 1)
				assert_int(at).is_between(o - 64 - 3, o - 64 + 3)
	for mask: String in FOAM:
		var size: Vector2i = _image(&"water", &"foam", mask).get_size()
		assert_vector(Vector2(size)).is_equal(Vector2(TerrainKitDef.TILE))
	for mask: String in Contract.ramp_masks():
		var ramp: Image = _image(&"rock", &"ramp", mask)
		assert_vector(Vector2(ramp.get_size())).is_equal(
			Vector2(Contract.size_of(&"rock", &"ramp", mask))
		)
		# The foot-aligned rule: the canvas is the wall canvas cut from its top by 136 - height.
		var origin: Vector2i = Contract.origin_of(&"rock", &"ramp", mask)
		assert_int(origin.y).is_equal(ramp.get_height() - 32)


## The topmost row a plain ramp must reach: its highest corner under the origin rule (64, H - 32),
## the four corners n, e, s, w at x = 64, 128, 64, 0 and y = origin - 32, +0, +32, +0, each lifted
## by the surface's height there (a wall is 64 rows).
func _expected_top(mask: String) -> float:
	var parts: PackedStringArray = mask.split("_")
	var up: Vector2 = ASCENT[parts[0]]
	var span: Vector2 = SPAN_LIFT[parts[1]]
	var origin: int = Contract.origin_of(&"rock", &"ramp", mask).y
	var top: float = 999.0
	for corner: Array in [[-0.5, -0.5, -32], [0.5, -0.5, 0], [0.5, 0.5, 32], [-0.5, 0.5, 0]]:
		var along: float = float(corner[0]) * up.x + float(corner[1]) * up.y
		var lift: float = (
			(span.x + (span.y - span.x) * (0.5 + along)) * float(TerrainKitDef.RISE_MAX)
		)
		top = minf(top, float(origin + int(corner[2])) - lift)
	return top


func test_a_plain_ramp_reaches_the_height_its_direction_and_span_say() -> void:
	for mask: String in Contract.ramp_masks():
		if not mask.ends_with("_plain"):
			continue
		var top: int = _first_row(_image(&"rock", &"ramp", mask))
		(
			assert_float(float(top))
			. override_failure_message(
				(
					"%s: the first row is %d, the origin rule says %.1f"
					% [mask, top, _expected_top(mask)]
				)
			)
			. is_equal_approx(_expected_top(mask), 2.5)
		)


func test_a_crest_rim_is_cut_under_the_top_and_keeps_the_walls_origin() -> void:
	for terrain: StringName in Contract.TOPS:
		for mask: String in RIM:
			var box: Rect2i = _image(terrain, &"wall_rim", mask).get_used_rect()
			assert_int(box.end.y).is_between(12, 44)  # content stays above the cut at 48
			assert_int(box.position.y).is_less_equal(8)  # rises over the top's apex (64, 8)
		var n: Rect2i = _image(terrain, &"wall_rim", "n").get_used_rect()
		assert_int(n.size.x).is_greater_equal(120)  # both back edges, to the side corners


func test_the_light_order_of_the_cheeks_and_the_tops_is_the_faces() -> void:
	var lit: float = 0.0  # cheeks facing sw: the nw and se ramps
	var dark: float = 0.0  # facing se: the ne and sw ramps
	for dir: String in ["nw", "se"]:
		for span: String in ["low", "high", "whole"]:
			lit += _mean(_image(&"rock", &"ramp", "%s_%s_cheek" % [dir, span]), 1) / 6.0
	for dir: String in ["ne", "sw"]:
		for span: String in ["low", "high", "whole"]:
			dark += _mean(_image(&"rock", &"ramp", "%s_%s_cheek" % [dir, span]), 1) / 6.0
	assert_float(lit).is_greater(dark + 0.04)
	assert_float(lit).is_between(0.36, 0.52)  # the faces' sw band, P653: 0.40 to 0.52
	assert_float(dark).is_between(0.28, 0.42)  # and se
	for terrain: StringName in Contract.TOPS:
		var top: float = _mean(_image(terrain, &"wall_top", "0"), -1)
		assert_float(top).is_greater(lit + 0.04)


func test_a_ramp_tilted_towards_the_light_is_brighter_than_one_tilted_away() -> void:
	var towards: float = 0.0  # ascent ne tilts the surface to the sw, se to the nw: both to the light
	var away: float = 0.0
	for span: String in ["low", "high"]:
		for dir: String in ["ne", "se"]:
			towards += _mean(_image(&"rock", &"ramp", "%s_%s_plain" % [dir, span]), 0) / 4.0
		for dir: String in ["nw", "sw"]:
			away += _mean(_image(&"rock", &"ramp", "%s_%s_plain" % [dir, span]), 0) / 4.0
	assert_float(towards).is_greater(away + 0.04)


func test_a_ramp_surface_is_earth_not_grey_rock() -> void:
	var plain: Image = _image(&"rock", &"ramp", "nw_high_plain")
	var warm: int = 0
	var count: int = 0
	for y: int in plain.get_height():
		for x: int in plain.get_width():
			var c: Color = plain.get_pixel(x, y)
			if c.a > 0.9:
				count += 1
				warm += 1 if c.s >= 0.2 and c.h * 360.0 > 15.0 and c.h * 360.0 < 50.0 else 0
	assert_float(float(warm) / maxi(count, 1)).is_greater(0.9)


## A foam piece lies towards the cliff: its opaque texels centre on the edge it is named for, and
## the north corner and the diagonal sit on the vertical axis.
func test_the_foam_foot_lies_towards_its_cliff() -> void:
	for mask: String in FOAM:
		var image: Image = _image(&"water", &"foam", mask)
		var sum: Vector2 = Vector2.ZERO
		var count: int = 0
		for y: int in 64:
			for x: int in 128:
				if image.get_pixel(x, y).a > 0.0:
					sum += Vector2(x, y)
					count += 1
		var mid: Vector2 = sum / maxi(count, 1)
		assert_int(count).is_greater(40)
		assert_float(mid.y).is_less(32.0)  # the north half of the diamond
		match mask:
			"side_ne":
				assert_float(mid.x).is_greater(80.0)
			"side_nw":
				assert_float(mid.x).is_less(48.0)
			_:
				assert_float(mid.x).is_equal_approx(64.0, 6.0)


## The relief band on the sorted page: every wall-kind piece of the kit (the rock walls, the
## crests, the ramps), each lit only (P742), packed by the atlas' own band layout.
func test_the_relief_band_packs_in_at_most_640_rows() -> void:
	var kit: TerrainKitDef = _kit()
	var pieces: Dictionary[StringName, Image] = {}
	for key: StringName in kit.pieces:
		var parts: PackedStringArray = String(key).split("/")
		if parts[1] in Contract.WALL_KINDS:
			pieces[key] = _image(StringName(parts[0]), StringName(parts[1]), parts[2])
	assert_int(pieces.size()).is_equal(16 + 6 + 12 + 22)
	var band: Dictionary[StringName, Image] = IsoAtlas.wall_band(pieces)
	var rows: int = IsoAtlas.band_rows(band)
	# `wall_band` packs tallest first (P686, ADR 0055 amendment R5) and the band's skyline (B9)
	# fills the room under the shorter pieces: lit only (P742), 280 rows.
	assert_int(rows).is_between(1, BAND_ROWS_MAX)
	assert_int(rows).is_equal(280)


## The ground tone of `image` (a ground piece, or a wall canvas whose top diamond is centred at
## (64, 40)): the median hue, saturation and value of the opaque texels inside the diamond, 20 % in
## from its edge. The median reads the ground itself, not the raised detail (shrubs, boulders) a
## flat base carries since P656c2s and a crest top does not.
func _tone(image: Image, centre_y: float) -> Color:
	var angle: Vector2 = Vector2.ZERO
	var texels: Array[Color] = []
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			var edge: float = absf(x + 0.5 - 64.0) / 64.0 + absf(y + 0.5 - centre_y) / 32.0
			if c.a > 0.99 and edge < 0.8:
				angle += Vector2.from_angle(c.h * TAU)
				texels.append(c)
	var mid: float = angle.angle() / TAU
	var hues: Array[float] = []
	var sats: Array[float] = []
	var values: Array[float] = []
	for c: Color in texels:
		hues.append(fposmod(c.h - mid + 0.5, 1.0) - 0.5)  # Around the mean hue: no wrap.
		sats.append(c.s)
		values.append(c.v)
	return Color.from_hsv(fposmod(mid + _median(hues), 1.0), _median(sats), _median(values))


func _median(values: Array[float]) -> float:
	values.sort()
	return values[values.size() / 2]


## The raised land is the same ground as the flat land (Michael: not another green): a crest top
## matches its terrain's flat base in hue (3 degrees), saturation and value (0.02), so the plateau
## is outlined by its rim and faces, not by a different material.
func test_a_crest_top_has_the_tone_of_its_flat_base() -> void:
	for terrain: StringName in Contract.TOPS:
		var flat: Color = _tone(_image(terrain, &"base", "0"), 32.0)
		for variant: int in [0, 1]:
			var top: Color = _tone(_image(terrain, &"wall_top", str(variant)), 40.0)
			var gap: float = absf(top.h - flat.h) * 360.0
			(
				assert_float(minf(gap, 360.0 - gap))
				. override_failure_message(
					"%s top %d hue is %.1f from the base" % [terrain, variant, gap]
				)
				. is_less_equal(3.0)
			)
			assert_float(top.s).is_equal_approx(flat.s, 0.02)
			assert_float(top.v).is_equal_approx(flat.v, 0.02)


func test_a_crest_rim_is_a_darker_outline_of_its_top() -> void:
	for terrain: StringName in Contract.TOPS:
		var top: float = _tone(_image(terrain, &"wall_top", "0"), 40.0).v
		var rim: Image = _image(terrain, &"wall_rim", "n")
		var total: float = 0.0
		var count: int = 0
		for y: int in rim.get_height():
			for x: int in rim.get_width():
				if rim.get_pixel(x, y).a > 0.99:
					total += rim.get_pixel(x, y).v
					count += 1
		assert_float(total / maxi(count, 1)).is_less(top - 0.05)


## The track reads as a way up: it lightens from the foot to the top, along every direction, and
## two ruts run along it (dark lines), also on the ramps that rise towards the camera.
func test_the_track_lightens_up_the_slope_and_has_ruts() -> void:
	for dir: String in Contract.RAMP_DIRS:
		var low: float = _mean(_image(&"rock", &"ramp", "%s_low_plain" % dir), 0)
		var high: float = _mean(_image(&"rock", &"ramp", "%s_high_plain" % dir), 0)
		assert_float(high).is_greater(low + 0.04)
		var plain: Image = _image(&"rock", &"ramp", "%s_high_plain" % dir)
		var dark: int = 0
		for y: int in plain.get_height():
			for x: int in plain.get_width():
				var c: Color = plain.get_pixel(x, y)
				dark += 1 if c.a > 0.99 and c.v < high - 0.10 else 0
		assert_int(dark).is_greater(150)  # the ruts, not just pebbles


## No tile-sized light or dark patch on a crest top: the mean value of every 16 x 16 block of its
## top diamond stays within 0.012 of the others, so the raised land shows no diamonds (the first
## variant 1 had tonal patches a third of a tile across: block means 0.02 apart on grass).
func test_a_crest_top_shows_no_tile_sized_patch() -> void:
	var kit: TerrainKitDef = _kit()
	for terrain: StringName in Contract.TOPS:
		for variant: int in kit.variants_of(terrain, &"wall_top"):
			var top: Image = _image(terrain, &"wall_top", str(variant))
			var low: float = 1.0
			var high: float = 0.0
			for by: int in range(0, top.get_height() - 16, 16):
				for bx: int in range(0, top.get_width() - 16, 16):
					var inside: bool = true
					for corner: Vector2i in [
						Vector2i(0, 0), Vector2i(15, 0), Vector2i(0, 15), Vector2i(15, 15)
					]:
						var at: Vector2i = Vector2i(bx, by) + corner
						var edge: float = (
							absf(at.x + 0.5 - 64.0) / 64.0 + absf(at.y + 0.5 - 40.0) / 32.0
						)
						inside = inside and edge < 0.8 and top.get_pixel(at.x, at.y).a > 0.99
					if not inside:
						continue
					var total: float = 0.0
					for y: int in 16:
						for x: int in 16:
							total += top.get_pixel(bx + x, by + y).v
					low = minf(low, total / 256.0)
					high = maxf(high, total / 256.0)
			(
				assert_float(high - low)
				. override_failure_message(
					"%s top %d: block means %.3f apart" % [terrain, variant, high - low]
				)
				. is_less_equal(0.012)
			)
