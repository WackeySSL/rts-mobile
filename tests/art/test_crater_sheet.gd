extends GdUnitTestSuite
## The baked crater sheet (plan row P761, ADR 0059): its size and rects, the pixel pins of each
## variant's ground circle on its anchor (the ink stops at the 2:1 ellipse of its radius round the
## anchor, within a texel or two), no ink on a rect's edge, no team-key texel, and its manifest
## line with the four models as its sources. Drawn at `CraterRegions.draw_scale`, a crater covers
## the ground `crater.svg` covers, and no texel outside the rects has ink.

const SLACK: float = 2.5  ## Texels: the circle's fade and the box filter's reach.


func _sheet() -> Image:
	var image: Image = Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(CraterRegions.PATH))
	return image


func test_the_sheet_is_its_table_s_size_and_the_rects_tile_it_without_overlap() -> void:
	var sheet: Image = _sheet()
	assert_vector(Vector2(sheet.get_size())).is_equal(Vector2(CraterRegions.SIZE))
	var rects: Array = CraterRegions.RECTS.values()
	for i: int in rects.size():
		var rect: Rect2i = rects[i]
		assert_bool(Rect2i(Vector2i.ZERO, CraterRegions.SIZE).encloses(rect)).is_true()
		for j: int in range(i + 1, rects.size()):
			assert_bool(rect.intersects(rects[j])).is_false()
	assert_int(CraterRegions.RECTS.size()).is_equal(4)


func test_each_ground_circle_lies_on_its_anchor() -> void:
	var sheet: Image = _sheet()
	for id: StringName in CraterRegions.RECTS:
		var rect: Rect2i = CraterRegions.region(id)
		var at: Vector2 = Vector2(rect.position) + CraterRegions.anchor(id)
		var half: Vector2 = IsoProjection.ellipse_px(CraterRegions.GROUND[id]) / WorldSort.ART_SCALE
		var ink: Rect2 = _ink(sheet, rect)
		var msg: String = "%s: ink %s, circle %s" % [id, ink, Rect2(at - half, half * 2.0)]
		# Left, right and bottom: the ground circle (the rim and debris rise above it, so not the top).
		assert_float(ink.position.x).override_failure_message(msg).is_equal_approx(
			at.x - half.x, SLACK
		)
		assert_float(ink.end.x).override_failure_message(msg).is_equal_approx(at.x + half.x, SLACK)
		assert_float(ink.end.y).override_failure_message(msg).is_equal_approx(at.y + half.y, SLACK)
		assert_float(ink.position.y).override_failure_message(msg).is_less_equal(
			at.y - half.y + SLACK
		)
		# The pit is solid at the anchor.
		assert_float(sheet.get_pixelv(Vector2i(at)).a).override_failure_message(msg).is_equal(1.0)


func test_drawn_at_its_draw_scale_a_crater_covers_the_ground_crater_svg_covers() -> void:
	# On screen, at radius 1500: crater.svg at DecalLayer's scale (1500 / 1500, imported at 0.5)
	# and each baked crater at `CraterRegions.draw_scale`. Their ink spans the same ground: the
	# same front edge below the anchor (2 px), the same centre (3 px) and the same width (6 px:
	# the SVG's soot reaches a little past its circle, the bake's fades out at it).
	var svg: Image = DecalLayer.crater_art().get_image()
	var svg_ink: Rect2 = _ink(svg, Rect2i(Vector2i.ZERO, svg.get_size()))
	var svg_at: Vector2 = Vector2(svg.get_size()) / 2.0  # A Sprite2D's texture is centred.
	var sheet: Image = _sheet()
	for id: StringName in [&"crater_a", &"crater_b", &"crater_c"]:
		var scale: float = CraterRegions.draw_scale(id, DecalLayer.CRATER_ART_RADIUS_MILLI)
		var rect: Rect2i = CraterRegions.region(id)
		var ink: Rect2 = _ink(sheet, rect)
		var at: Vector2 = Vector2(rect.position) + CraterRegions.anchor(id)
		var msg: String = "%s: sheet ink %s x %.2f, svg ink %s" % [id, ink, scale, svg_ink]
		assert_float(ink.size.x * scale).override_failure_message(msg).is_equal_approx(
			svg_ink.size.x, 6.0
		)
		(
			assert_float((ink.get_center().x - at.x) * scale)
			. override_failure_message(msg)
			. is_equal_approx(svg_ink.get_center().x - svg_at.x, 3.0)
		)
		assert_float((ink.end.y - at.y) * scale).override_failure_message(msg).is_equal_approx(
			svg_ink.end.y - svg_at.y, 2.0
		)
	assert_float(CraterRegions.ART_SCALE).is_equal(WorldSort.ART_SCALE)
	# The ground circle at radius GROUND is the view's ellipse for it, for every id.
	for id: StringName in CraterRegions.RECTS:
		var half: Vector2 = IsoProjection.ellipse_px(CraterRegions.GROUND[id]) / WorldSort.ART_SCALE
		var drawn: Vector2 = half * CraterRegions.draw_scale(id, CraterRegions.GROUND[id])
		assert_vector(drawn).is_equal_approx(
			IsoProjection.ellipse_px(CraterRegions.GROUND[id]), Vector2(0.01, 0.01)
		)


func test_no_texel_outside_the_rects_has_ink() -> void:
	var sheet: Image = _sheet()
	var outside: int = 0
	for y: int in sheet.get_height():
		for x: int in sheet.get_width():
			if sheet.get_pixel(x, y).a == 0.0:
				continue
			var inside: bool = false
			for rect: Rect2i in CraterRegions.RECTS.values():
				inside = inside or rect.has_point(Vector2i(x, y))
			outside += 0 if inside else 1
	assert_int(outside).is_equal(0)


func test_no_rect_has_ink_on_its_edge_and_no_texel_is_in_the_team_key_band() -> void:
	var sheet: Image = _sheet()
	for id: StringName in CraterRegions.RECTS:
		var rect: Rect2i = CraterRegions.region(id)
		var inked: int = 0
		for x: int in range(rect.position.x, rect.end.x):
			for y: int in [rect.position.y, rect.end.y - 1]:
				inked += 1 if sheet.get_pixel(x, y).a > 0.0 else 0
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in [rect.position.x, rect.end.x - 1]:
				inked += 1 if sheet.get_pixel(x, y).a > 0.0 else 0
		assert_int(inked).override_failure_message(String(id)).is_equal(0)
	var keyed: int = 0
	for y: int in sheet.get_height():
		for x: int in sheet.get_width():
			var c: Color = sheet.get_pixel(x, y)
			if (
				c.a > 0.5
				and c.s >= ArtPalette.BAND_SATURATION
				and absf(c.h * 360.0 - 300.0) <= ArtPalette.BAND_DEGREES
			):
				keyed += 1
	assert_int(keyed).is_equal(0)


func test_the_manifest_lists_the_sheet_with_the_four_models_as_its_sources() -> void:
	var line: String = ""
	for entry: String in ArtManifest.read().entries:
		if entry.begins_with(CraterRegions.PATH + "|"):
			line = entry
	assert_str(line).is_not_empty()
	var sources: PackedStringArray = line.split("|")[4].split(";")
	assert_int(sources.size()).is_equal(4)
	for model: BakeCraterModel in BakeCraterModel.read_all("res://assets/art/models/fx/craters"):
		assert_str(line).contains("craters/%s.tres=" % model.crater_id)
	assert_bool(ArtManifest.OWNED.has(CraterRegions.PATH.get_base_dir())).is_true()


## The bounding box of the texels with alpha in `rect`, sheet texels (end exclusive).
func _ink(sheet: Image, rect: Rect2i) -> Rect2:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if sheet.get_pixel(x, y).a > 0.0:
				low = Vector2(minf(low.x, x), minf(low.y, y))
				high = Vector2(maxf(high.x, x + 1), maxf(high.y, y + 1))
	return Rect2(low, high - low)
