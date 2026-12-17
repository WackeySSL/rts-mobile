extends GdUnitTestSuite
## The relief kit (plan row P688, ADR 0055 sections 9 and 10), headless: every new key exists and
## is listed, the canvas and origin contract per kind, the light order on the crests, cheeks and
## ramps, the foam foot's sides, and the relief band's rows on the sorted page. The look is
## Michael's, not tested.

const Contract: GDScript = preload("res://tests/art/relief_contract.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const BIGGEST_PEBBLE_PATCH: int = 60  ## Texels; a wheel track is several hundred.
const RAMP_APART_GRASS: float = 0.08  ## the mean colour of a ramp piece from the grass's, at least.
const RAMP_APART_TOPS: float = 0.08  ## and from sand and scrub's.
const RAMP_FOOT_BELOW_GRASS: float = 0.09  ## the low-span plain pieces' mean value under the grass.
const BAND_ROWS_MAX: int = 640  ## ADR 0055 section 9: the relief band, walls included.
const FOAM: PackedStringArray = ["side_ne", "side_nw", "outer_n", "inner_n"]
const RIM: PackedStringArray = ["ne", "nw", "n", "inner_n"]
const SPAN_LIFT: Dictionary[String, Vector2] = {
	"low": Vector2(0.0, 0.5), "high": Vector2(0.5, 1.0), "whole": Vector2(0.0, 1.0)
}
const ASCENT: Dictionary[String, Vector2] = {
	"nw": Vector2(-1, 0), "se": Vector2(1, 0), "ne": Vector2(0, -1), "sw": Vector2(0, 1)
}

const D_MILLI: int = 2000  ## R4: the depth of every corner, milli-tiles.
const WALL_TEXELS: int = 64  ## the lift of a whole wall (`TerrainKitDef.RISE_MAX`).
const SEAM_MEAN_MAX: float = 2.5  ## texels: the mean gap on a shared edge (pieces overlap by 0.01).
const SEAM_ONE_MAX: float = 4.5  ## and the largest one.
## The screen vertices of a cell's diamond, in tile-local coordinates (x to the se, y to the sw) and
## as the rows over the origin: n, e, s, w.
const VERTICES: Array[Array] = [[-0.5, -0.5, -32], [0.5, -0.5, 0], [0.5, 0.5, 32], [-0.5, 0.5, 0]]

const OPPOSITE: Dictionary[String, String] = {"nw": "se", "se": "nw", "ne": "sw", "sw": "ne"}
## The columns a shared edge's far side sees it at (the neighbour stands half a canvas over).
const SHIFT: Dictionary[String, int] = {"nw": 64, "ne": -64, "se": -64, "sw": 64}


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
	assert_int(kit.masks[&"ramp"].size()).is_equal(28)  # 22 before B21 (the back wall pieces).
	assert_array(kit.masks[&"foam"]).is_equal(FOAM)
	for mask: String in Contract.ramp_masks():
		assert_bool(kit.has_piece(&"rock", &"ramp", StringName(mask))).is_true()
	# No whole_plain towards the camera: that ramp is edge-on, so it has no key.
	for dir: String in ["se", "sw"]:
		assert_bool(kit.has_piece(&"rock", &"ramp", StringName(dir + "_whole_plain"))).is_false()
	assert_array(kit.masks[&"ramp_corner"]).is_equal(Contract.corner_masks())
	assert_int(kit.masks[&"ramp_corner"].size()).is_equal(16)
	for mask: String in Contract.corner_masks():
		assert_bool(kit.has_piece(&"rock", &"ramp_corner", StringName(mask))).is_true()
	# The back corner s (P688d) is made like n, e and w: the four keys, so P686b needs no fallback.
	assert_int(Contract.CORNER_ARMS.size()).is_equal(4)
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
			# Top-aligned: the wall's origin and the head (24 rows since row 254).
			assert_int(o).is_equal(104 + TerrainKitDef.CREST_HEAD)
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
			var head: int = TerrainKitDef.CREST_HEAD
			var box: Rect2i = _image(terrain, &"wall_rim", mask).get_used_rect()
			# The content stays above the cut at 48 + the head.
			assert_int(box.end.y).is_between(head + 12, head + 44)
			assert_int(box.position.y).is_less_equal(head + 8)  # rises over the top's apex
		var n: Rect2i = _image(terrain, &"wall_rim", "n").get_used_rect()
		assert_int(n.size.x).is_greater_equal(120)  # both back edges, to the side corners


func test_the_light_order_of_the_cheeks_and_the_tops_is_the_faces() -> void:
	var lit: float = 0.0  # cheeks facing sw: the nw and se ramps
	var dark: float = 0.0  # facing se: the ne and sw ramps
	# The ramps that climb towards the camera (se, sw) have no cheek wall beside a ramp of two or more
	# cells (P688d: it only showed as a stub), so only their one-cell `whole` piece has a wall.
	for dir: String in ["nw", "se"]:
		for span: String in ["low", "high", "whole"] if dir == "nw" else ["whole"]:
			lit += _wall_mean(dir, span) / 4.0
	for dir: String in ["ne", "sw"]:
		for span: String in ["low", "high", "whole"] if dir == "ne" else ["whole"]:
			dark += _wall_mean(dir, span) / 4.0
	assert_float(lit).is_greater(dark + 0.04)
	assert_float(lit).is_between(0.26, 0.42)  # earth now, as dark as the slope it bounds
	assert_float(dark).is_between(0.18, 0.34)
	for terrain: StringName in Contract.TOPS:
		var top: float = _mean(_image(terrain, &"wall_top", "0"), -1)
		assert_float(top).is_greater(lit + 0.13)  # was 0.15: the lit wall is 0.38 now


## The mean value of the wall a cheek piece adds: the texels that differ from the plain piece of the
## same direction and span (all of them where there is no plain piece: a one-cell ramp towards the
## camera draws only its wall).
func _wall_mean(dir: String, span: String) -> float:
	var cheek: Image = _image(&"rock", &"ramp", "%s_%s_cheek" % [dir, span])
	var plain: Image = null
	if _kit().has_piece(&"rock", &"ramp", StringName("%s_%s_plain" % [dir, span])):
		plain = _image(&"rock", &"ramp", "%s_%s_plain" % [dir, span])
	var total: float = 0.0
	var count: int = 0
	for y: int in cheek.get_height():
		for x: int in cheek.get_width():
			var c: Color = cheek.get_pixel(x, y)
			if c.a < 0.9:
				continue
			var p: Color = plain.get_pixel(x, y) if plain != null else Color(0, 0, 0, 0)
			if p.a < 0.9 or absf(p.v - c.v) > 0.02 or absf(p.h - c.h) > 0.02:
				total += c.v
				count += 1
	assert_int(count).is_greater(100)
	return total / count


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
	# 22 ramp pieces before B21; row 254 adds the 12 crest shadows.
	assert_int(pieces.size()).is_equal(16 + 6 + 12 + 12 + 28 + 16)
	var band: Dictionary[StringName, Image] = IsoAtlas.wall_band(pieces)
	var rows: int = IsoAtlas.band_rows(band)
	# `wall_band` packs tallest first (P686, ADR 0055 amendment R5) and the band's skyline (B9)
	# fills the room under the shorter pieces: lit only (P742), 270 rows with the 16 corner pieces.
	assert_int(rows).is_between(1, BAND_ROWS_MAX)
	# Re-pinned for B21 (the ramps' back wall pieces), before: 270; and for row 254 (the crests'
	# 24 rows of head and their 12 shadow pieces), before: 302.
	assert_int(rows).is_equal(334)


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


func test_a_crest_rim_has_a_darker_underside_than_its_top() -> void:
	for terrain: StringName in Contract.TOPS:
		var top: float = _tone(_image(terrain, &"wall_top", "0"), 40.0).v
		var rim: Image = _image(terrain, &"wall_rim", "n")
		var darkest: float = 1.0
		for y: int in rim.get_height():
			for x: int in rim.get_width():
				if rim.get_pixel(x, y).a > 0.8:
					darkest = minf(darkest, rim.get_pixel(x, y).v)
		assert_float(darkest).is_less(top - 0.25)


## The track reads as a way up: it lightens from the foot to the top, along every direction. It has
## no wheel track (ADR 0055 R1, P688c): a ramp is up to 8 cells wide, and a rut in every cell would
## show six parallel tracks. A rut is a dark line the whole length of the cell, hundreds of
## connected dark texels; pebbles and their shadows are a few dozen at most, so the biggest dark
## patch of every
## plain and cheek piece must stay small.
func test_the_track_lightens_up_the_slope_and_has_no_wheel_track() -> void:
	for dir: String in Contract.RAMP_DIRS:
		var low: float = _mean(_image(&"rock", &"ramp", "%s_low_plain" % dir), 0)
		var high: float = _mean(_image(&"rock", &"ramp", "%s_high_plain" % dir), 0)
		assert_float(high).is_greater(low + 0.025)
	for mask: String in Contract.ramp_masks():
		if (
			mask.ends_with("_cheek")
			or mask.contains("_back")
			or mask.begins_with("se_")
			or mask.begins_with("sw_")
		):
			continue  # a cheek or back wall has dark crevices; the ramps that climb towards the camera have
			# their deliberate terrace lines and foot band (P688d, pinned apart below)
		var image: Image = _image(&"rock", &"ramp", mask)
		var biggest: int = _biggest_patch(image, 0.10)
		(
			assert_int(biggest)
			. override_failure_message(
				"%s: a dark patch of %d texels (a wheel track?)" % [mask, biggest]
			)
			. is_less(BIGGEST_PEBBLE_PATCH)
		)
	for mask: String in Contract.corner_masks():
		if mask.begins_with("s_"):
			continue  # the back corner has the same terrace lines and foot band as se and sw
		var image: Image = _image(&"rock", &"ramp_corner", mask)
		assert_int(_biggest_patch(image, 0.10)).is_less(BIGGEST_PEBBLE_PATCH)


## The texel count of the biggest 4-connected patch of opaque texels darker than the mean of their
## own row by `drop`. The track now lightens from the foot to the top, and the climb runs down the
## rows, so a row's mean is the local level: the gradient is no dark patch, a rut still is.
func _biggest_patch(image: Image, drop: float) -> int:
	var w: int = image.get_width()
	var below: PackedFloat32Array = _row_levels(image, drop)
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(w * image.get_height())
	var biggest: int = 0
	for start: int in seen.size():
		if seen[start] == 1 or not _is_dark(image, start % w, start / w, below):
			continue
		var size: int = 0
		var todo: PackedInt32Array = PackedInt32Array([start])
		seen[start] = 1
		while not todo.is_empty():
			var at: int = todo[todo.size() - 1]
			todo.remove_at(todo.size() - 1)
			size += 1
			for step: Vector2i in [
				Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)
			]:
				var x: int = at % w + step.x
				var y: int = at / w + step.y
				if x < 0 or y < 0 or x >= w or y >= image.get_height() or seen[y * w + x] == 1:
					continue
				if _is_dark(image, x, y, below):
					seen[y * w + x] = 1
					todo.append(y * w + x)
		biggest = maxi(biggest, size)
	return biggest


func _is_dark(image: Image, x: int, y: int, below: PackedFloat32Array) -> bool:
	var c: Color = image.get_pixel(x, y)
	return c.a > 0.99 and c.s >= 0.16 and c.v < below[y]


## Per row, the mean value of the opaque, saturated texels minus `drop`.
func _row_levels(image: Image, drop: float) -> PackedFloat32Array:
	var levels: PackedFloat32Array = PackedFloat32Array()
	for y: int in image.get_height():
		var total: float = 0.0
		var count: int = 0
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.99 and c.s >= 0.16:
				total += c.v
				count += 1
		levels.append(total / maxi(count, 1) - drop)
	return levels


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


# ----- corner ramps (P688c, ADR 0055 R5) -----


## The corner square's cell `part` of a climb as (i, j), counted from the inner cell away from the
## plateau (R5): the side cell (0, 1) continues the arm that climbs along y (ne for a climb with
## y = -1), the side cell (1, 0) the one along x.
func _cell_of(climb: String, part: String) -> Vector2i:
	var c: Vector2i = Contract.CORNER_CLIMB[climb]
	var y_arm: String = "ne" if c.y < 0 else "sw"
	if part == "inner":
		return Vector2i(0, 0)
	if part == "outer":
		return Vector2i(1, 1)
	if part == "side_" + y_arm:
		return Vector2i(0, 1)
	return Vector2i(1, 0)


func _isqrt(n: int) -> int:
	var r: int = int(sqrt(float(n)))
	while r * r > n:
		r -= 1
	while (r + 1) * (r + 1) <= n:
		r += 1
	return r


## R4 as written, in integers: the lift, in texels, of the corner at the tile-local point (x, y) of
## cell (i, j). u and v are the offsets from the low edges of the arms that climb along y and x; the
## corner square is 2 x 2 tiles with the apex (the inner corner point) at its notch-side corner.
func _lift_texels(climb: String, cell: Vector2i, x: float, y: float) -> float:
	var c: Vector2i = Contract.CORNER_CLIMB[climb]
	# Position in the square, milli-tiles from the apex along each axis away from the plateau.
	var sx: int = roundi((float(cell.x) + 0.5 - float(c.x) * x) * 1000.0)
	var sy: int = roundi((float(cell.y) + 0.5 - float(c.y) * y) * 1000.0)
	var u: int = D_MILLI - sy  # from the y arm's low edge: the far side of the square
	var v: int = D_MILLI - sx
	var a: int = D_MILLI - mini(u, D_MILLI)
	var b: int = D_MILLI - mini(v, D_MILLI)
	var r: int = _isqrt(a * a + b * b)
	return WALL_TEXELS * float(D_MILLI - mini(r, D_MILLI)) / D_MILLI


## Measured on the baked PNGs: every corner piece has its canvas, and its lowest and its highest row
## are where R4's surface puts the diamond's vertices (the origin rule (64, height - 32)).
func test_every_corner_canvas_and_origin_follows_the_contract_and_the_surface() -> void:
	for mask: String in Contract.corner_masks():
		var image: Image = _image(&"rock", &"ramp_corner", mask)
		var size: Vector2i = Contract.size_of(&"rock", &"ramp_corner", mask)
		assert_vector(Vector2(image.get_size())).is_equal(Vector2(size))
		assert_int(size.y).is_equal(Contract.RELIEF_HEIGHT["ramp_corner/" + mask])
		var origin: Vector2i = Contract.origin_of(&"rock", &"ramp_corner", mask)
		assert_vector(Vector2(origin)).is_equal(Vector2(64, size.y - 32))
		var parts: PackedStringArray = mask.split("_", true, 1)
		var cell: Vector2i = _cell_of(parts[0], parts[1])
		var low: float = -999.0  # the lowest boundary of the surface over the vertices
		var high: float = 999.0
		for v: Array in VERTICES:
			var row: float = (
				float(origin.y) + float(v[2]) - _lift_texels(parts[0], cell, v[0], v[1])
			)
			low = maxf(low, row)
			high = minf(high, row)
		var box: Rect2i = image.get_used_rect()
		(
			assert_float(float(box.end.y))
			. override_failure_message(
				"%s: the last row ends at %d, R4 says %.1f" % [mask, box.end.y, low]
			)
			. is_equal_approx(low, 3.0)
		)
		(
			assert_float(float(box.position.y))
			. override_failure_message(
				"%s: the first row is %d, R4 says %.1f" % [mask, box.position.y, high]
			)
			. is_equal_approx(high, 4.0)
		)


## The lift, in texels, that `image` shows along its diamond's edge at column `x`: the edge's own
## row over the surface's. The back edges (nw, ne) show as the first opaque row of the column, the
## front edges (se, sw) as the last: nothing of the cell lies above a back edge or below a front
## one.
func _edge_lift(image: Image, edge: String, x: int) -> float:
	var origin: float = float(image.get_height() - 32)
	var at: float = float(x) + 0.5
	var edge_row: float = origin
	match edge:
		"nw":
			edge_row -= at / 2.0
		"ne":
			edge_row += -32.0 + (at - 64.0) / 2.0
		"se":
			edge_row += (128.0 - at) / 2.0
		"sw":
			edge_row += at / 2.0
	var back: bool = edge == "nw" or edge == "ne"
	for step: int in image.get_height():
		var y: int = step if back else image.get_height() - 1 - step
		if image.get_pixel(x, y).a > 0.5:
			return edge_row - (float(y) if back else float(y + 1))
	return -99.0


## The edge of a cell towards the grid step `d`.
func _edge_towards(d: Vector2i) -> String:
	if d.x != 0:
		return "nw" if d.x < 0 else "se"
	return "ne" if d.y < 0 else "sw"


## The seams of every corner piece against what touches it, measured on the PNGs: the lifts the two
## pieces show along their shared edge agree (a corner's cells with each other, and its side and
## inner cells with the straight plain pieces of the arms next to them), so no step or gap breaks
## the
## slope. A cone that is too high or low at its edge, or tilted the wrong way, fails here.
func test_a_corner_piece_meets_its_neighbours_at_the_same_height() -> void:
	var seams: int = 0
	for climb: String in Contract.CORNER_ARMS:
		var c: Vector2i = Contract.CORNER_CLIMB[climb]
		var y_arm: String = "ne" if c.y < 0 else "sw"
		var x_arm: String = "nw" if c.x < 0 else "se"
		var cells: Dictionary[String, String] = {
			"inner": "%s_inner" % climb,
			"outer": "%s_outer" % climb,
			"y": "%s_side_%s" % [climb, y_arm],
			"x": "%s_side_%s" % [climb, x_arm],
		}
		var step_i: Vector2i = Vector2i(-c.x, 0)  # one cell on in i (away from the plateau)
		var step_j: Vector2i = Vector2i(0, -c.y)
		# [piece, grid step to the neighbour, the neighbour's mask (rock/ramp_corner or rock/ramp)]
		var pairs: Array = [
			[cells["inner"], step_j, &"ramp_corner", cells["y"]],
			[cells["inner"], step_i, &"ramp_corner", cells["x"]],
			[cells["y"], step_i, &"ramp_corner", cells["outer"]],
			[cells["x"], step_j, &"ramp_corner", cells["outer"]],
			[cells["inner"], -step_i, &"ramp", "%s_high_plain" % y_arm],
			[cells["inner"], -step_j, &"ramp", "%s_high_plain" % x_arm],
			[cells["y"], -step_i, &"ramp", "%s_low_plain" % y_arm],
			[cells["x"], -step_j, &"ramp", "%s_low_plain" % x_arm],
		]
		for pair: Array in pairs:
			var here: Image = _image(&"rock", &"ramp_corner", pair[0])
			var there: Image = _image(&"rock", pair[2], pair[3])
			var edge: String = _edge_towards(pair[1])
			var other: String = OPPOSITE[edge]
			var x0: int = 0 if edge == "nw" or edge == "sw" else 64
			var total: float = 0.0
			var worst: float = 0.0
			var count: int = 0
			for x: int in range(x0 + 6, x0 + 58, 3):
				var gap: float = absf(
					_edge_lift(here, edge, x) - _edge_lift(there, other, x + SHIFT[edge])
				)
				total += gap
				worst = maxf(worst, gap)
				count += 1
			(
				assert_float(total / count)
				. override_failure_message(
					(
						"%s | %s %s: the lifts differ by %.1f texels on average"
						% [pair[0], edge, pair[3], total / count]
					)
				)
				. is_less_equal(SEAM_MEAN_MAX)
			)
			assert_float(worst).is_less_equal(SEAM_ONE_MAX)
			seams += 1
	assert_int(seams).is_equal(32)


## Beside the square the cone is the arm's own plane, exactly (R4: continuous across every shared
## edge): the production cone function (`BakeShapes.cone_lift`, what the bake meshes) against P688's
## straight ramp rule (`SPAN_LIFT` along `ASCENT`) at every point of the arm's two cells next to it.
func test_the_cone_lift_is_the_arms_plane_in_the_cells_beside_the_square() -> void:
	for climb: String in Contract.CORNER_ARMS:
		var c: Vector2i = Contract.CORNER_CLIMB[climb]
		var y_arm: String = "ne" if c.y < 0 else "sw"
		var x_arm: String = "nw" if c.x < 0 else "se"
		for k: int in 2:  # 0 the high cell of the arm, 1 the low cell
			var span: Vector2 = SPAN_LIFT["high" if k == 0 else "low"]
			for at: Vector2 in [
				Vector2(-0.5, -0.5),
				Vector2(0.5, -0.5),
				Vector2(0.0, 0.0),
				Vector2(-0.25, 0.4),
				Vector2(0.5, 0.5)
			]:
				# the y arm's cell at i = -1, j = k: the apex lies at (-0.5 c.x, (k + 0.5) c.y) from its centre
				var apex_y: Vector2 = Vector2(-0.5 * c.x, (k + 0.5) * c.y)
				var plane_y: float = span.x + (span.y - span.x) * (0.5 + at.dot(ASCENT[y_arm]))
				(
					assert_float(BakeShapes.cone_lift(apex_y, Vector2(c), 2.0, at.x, at.y))
					. is_equal_approx(plane_y, 1e-5)
				)
				var apex_x: Vector2 = Vector2((k + 0.5) * c.x, -0.5 * c.y)
				var plane_x: float = span.x + (span.y - span.x) * (0.5 + at.dot(ASCENT[x_arm]))
				(
					assert_float(BakeShapes.cone_lift(apex_x, Vector2(c), 2.0, at.x, at.y))
					. is_equal_approx(plane_x, 1e-5)
				)


## The cone is lit like the surface it is: it brightens where it tilts towards the light (the sw and
## nw, as the straight ramps do), so on a climb n the side cell that continues the arm that climbs
## ne is brighter than the one that continues nw, and the corner that climbs e (both arms tilt to
## the
## light) is brighter than n (one), and n brighter than w (none).
func test_the_corner_cone_is_lit_from_the_left_like_the_straight_ramps() -> void:
	var mean: Dictionary[String, float] = {}
	for mask: String in Contract.corner_masks():
		mean[mask] = _mean(_image(&"rock", &"ramp_corner", mask), 0)
	assert_float(mean["n_side_ne"]).is_greater(mean["n_side_nw"] + 0.02)
	var whole: Dictionary[String, float] = {}
	for climb: String in Contract.CORNER_ARMS:
		var total: float = 0.0
		for part: String in [
			"outer",
			"inner",
			"side_" + Contract.CORNER_ARMS[climb][0],
			"side_" + Contract.CORNER_ARMS[climb][1]
		]:
			total += mean["%s_%s" % [climb, part]] / 4.0
		whole[climb] = total
	assert_float(whole["e"]).is_greater(whole["n"] + 0.04)
	assert_float(whole["n"]).is_greater(whole["w"] + 0.01)
	# And no tone seam against the straight pieces of the arms: a side cell is about as bright as the
	# low plain piece it continues.
	for climb: String in Contract.CORNER_ARMS:
		for arm: String in Contract.CORNER_ARMS[climb]:
			var straight: float = _mean(_image(&"rock", &"ramp", "%s_low_plain" % arm), 0)
			# The back corner's side cells hold only the lowest 16 of the 64 tone steps, where the foot
			# band (P688d, a function of the step) is darker than the whole low straight piece.
			var slack: float = 0.12 if climb == "s" else 0.05
			assert_float(mean["%s_side_%s" % [climb, arm]]).is_equal_approx(straight, slack)


# ----- round 2 (P688c): a darker earth, earth-coloured edges -----


## Every ramp piece of the kit, straight and corner, cheeks included.
func _ramp_pieces() -> Dictionary[String, Image]:
	var found: Dictionary[String, Image] = {}
	for mask: String in Contract.ramp_masks():
		found["ramp/" + mask] = _image(&"rock", &"ramp", mask)
	for mask: String in Contract.corner_masks():
		found["ramp_corner/" + mask] = _image(&"rock", &"ramp_corner", mask)
	return found


## Michael's look check (2026-11-29, eased on 2026-11-30 when the slope light came back): the ramp
## must stand apart from BOTH levels, the grass of the low land and of the plateau (the crest top).
## The slope now lightens from a dark foot to a pale top, so its value is no longer under the
## grass's everywhere; it stands apart by colour (the mean colour of every piece is at least 0.08
## away from the grass's, 0.08 away from sand and scrub's) and its foot stays darker than the low
## land: the low-span plain pieces are at least 0.09 under the grass's mean value.
func test_a_ramp_stands_apart_from_the_grass_of_both_levels() -> void:
	var grass: Array[Color] = [
		_mean_colour(_image(&"grass", &"base", "0")),
		_mean_colour(_image(&"grass", &"wall_top", "0")),
	]
	var others: Array[Color] = [
		_mean_colour(_image(&"sand", &"base", "0")), _mean_colour(_image(&"scrub", &"base", "0"))
	]
	var pieces: Dictionary[String, Image] = _ramp_pieces()
	assert_int(pieces.size()).is_equal(28 + 16)  # 22 + 16 before B21.
	for key: String in pieces:
		var colour: Color = _mean_colour(pieces[key])
		for level: Color in grass:
			(
				assert_float(_colour_gap(colour, level))
				. override_failure_message(
					(
						"%s: mean colour %s is %.3f from the grass"
						% [key, colour, _colour_gap(colour, level)]
					)
				)
				. is_greater_equal(RAMP_APART_GRASS)
			)
		for level: Color in others:
			assert_float(_colour_gap(colour, level)).is_greater_equal(RAMP_APART_TOPS)
	var mean_grass: float = minf(
		_mean(_image(&"grass", &"base", "0"), -1), _mean(_image(&"grass", &"wall_top", "0"), -1)
	)
	for dir: String in Contract.RAMP_DIRS:
		var foot: float = _mean(_image(&"rock", &"ramp", "%s_low_plain" % dir), -1)
		(
			assert_float(foot)
			. override_failure_message(
				"%s foot: mean value %.3f, grass %.3f" % [dir, foot, mean_grass]
			)
			. is_less_equal(mean_grass - RAMP_FOOT_BELOW_GRASS)
		)


## The mean colour of the opaque texels.
func _mean_colour(image: Image) -> Color:
	var sum: Vector3 = Vector3.ZERO
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.9:
				sum += Vector3(c.r, c.g, c.b)
				count += 1
	sum /= float(maxi(count, 1))
	return Color(sum.x, sum.y, sum.z)


func _colour_gap(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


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


## The edges are the slope's earth, not grey rock (Michael, 2026-11-29): the cheeks at an arm's far
## end and the top lip, so the ramp is one bounded earth shape. Every opaque texel of every ramp
## piece, cheeks included, is warm (hue 15 to 50, saturation at least 0.2) except the darkest
## crevices of a wall, so a grey rock cheek (saturation under 0.16) fails at once.
func test_the_ramp_edges_are_earth_coloured_not_grey_rock() -> void:
	var pieces: Dictionary[String, Image] = _ramp_pieces()
	for key: String in pieces:
		var image: Image = pieces[key]
		var warm: int = 0
		var count: int = 0
		var grey: int = 0
		for y: int in image.get_height():
			for x: int in image.get_width():
				var c: Color = image.get_pixel(x, y)
				if c.a > 0.9 and c.v >= 0.25:  # near-black (a foot line, a crevice) has no colour to judge
					count += 1
					warm += 1 if c.s >= 0.2 and c.h * 360.0 > 15.0 and c.h * 360.0 < 50.0 else 0
					grey += 1 if c.s < 0.16 else 0
		(
			assert_float(float(warm) / maxi(count, 1))
			. override_failure_message("%s: only %d of %d texels are earth" % [key, warm, count])
			. is_greater(0.9)
		)
		assert_float(float(grey) / maxi(count, 1)).is_less(0.03)
	# The top lip (pale again, 2026-11-30): the plateau end of a high plain piece is a pale earth
	# cap, lighter than the piece's own mean, and still no white or grey line: its 99th percentile
	# stays under 0.95 (the earth test above holds its hue).
	for dir: String in Contract.RAMP_DIRS:
		var high: Image = _image(&"rock", &"ramp", "%s_high_plain" % dir)
		assert_float(_percentile(high, 0.99)).is_greater(_mean(high, 0) + 0.08)
		assert_float(_percentile(high, 0.99)).is_less(0.95)


## No headroom (P688c): every ramp and corner piece is trimmed from the top to one empty row over
## its art, so its height is 32 + the rows over the ground centre, per key (`RELIEF_HEIGHT`);
## with the
## surface tests above (the first opaque row is where the geometry puts the highest vertex) this
## pins every key's height. A piece with spare rows over its art fails here.
func test_every_ramp_piece_is_trimmed_to_one_row_over_its_art() -> void:
	var pieces: Dictionary[String, Image] = _ramp_pieces()
	for key: String in pieces:
		var image: Image = pieces[key]
		var kind: String = key.split("/")[0]
		var mask: String = key.split("/")[1]
		(
			assert_int(image.get_used_rect().position.y)
			. override_failure_message(
				"%s: %d empty rows over the art" % [key, image.get_used_rect().position.y]
			)
			. is_equal(1)
		)
		assert_int(image.get_height()).is_equal(Contract.RELIEF_HEIGHT["%s/%s" % [kind, mask]])
		assert_int(image.get_width()).is_equal(128)
	assert_int(Contract.RELIEF_HEIGHT.size()).is_equal(28 + 16)  # 22 + 16 before B21.
