extends GdUnitTestSuite
## The PNG path of the atlas (ADR 0053 sections 4, 5 and 9; plan P644a2): a pre-rendered sheet
## (`IsoSheetDef.png`, the fixture building in `tests/art/fixtures/png_building/`) packs to the
## regions and offsets of an SVG sheet of the same canvases; each player has its own slot of a keyed
## part and the shadow is shared; the recolour runs once per player on a strip and lands in that
## player's slot; under the dummy renderer the keyed frames stay in the sentinel; below bake scale
## 1.0 a frame is resized with Lanczos, at 1.0 it is the PNG's own bytes. The push_error paths are
## not tested, for the reason `test_iso_atlas.gd` gives.

const ROOT: String = "res://tests/art/fixtures/png_building"
const ID: StringName = &"fixture_png_bld"
const KEY: PackedStringArray = ["#F07AF0", "#D234D2", "#9A1F9A"]  ## The sentinel key triad.
const SIGNAL: PackedStringArray = ["#FF9446", "#E8681F", "#B04B12"]
const KOBOLT: PackedStringArray = ["#62D6EE", "#1FA6C8", "#137C99"]
const CANVAS: Vector2i = Vector2i(96, 80)  ## Every part's canvas; `dmg2`'s PNG is 0.75 of it.
const PARTS: Array[StringName] = [&"hull", &"dmg2", &"shadow"]


func _sheet(png: bool) -> IsoSheetDef:
	var sheet: IsoSheetDef = IsoSheetDef.new()
	sheet.art_id = ID
	sheet.faction = &"fossil"
	sheet.category = &"bld"
	sheet.footprint = 1
	sheet.parts = PackedStringArray(["hull", "dmg2", "shadow"])
	sheet.counts = PackedInt32Array([1, 1, 1])
	sheet.sizes = PackedInt32Array([96, 80, 96, 80, 96, 80])
	sheet.anchors = PackedInt32Array([48, 20, 48, 20, 48, 20])
	sheet.root = ROOT
	sheet.png = png
	return sheet


func _arts() -> Array[IsoPlayerArt]:
	return [IsoPlayerArt.make(&"fossil", KEY, SIGNAL), IsoPlayerArt.make(&"fossil", KEY, KOBOLT)]


## SVG text of the same canvases: the key colour in the keyed parts, none in the shadow.
func _svg(path: String) -> String:
	var fill: String = "#202020" if path.contains("_shadow") else KEY[1]
	return (
		'<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">' % [CANVAS.x, CANVAS.y]
		+ '<rect x="8" y="8" width="80" height="64" fill="%s"/></svg>' % fill
	)


func _twin(strip: Image, player: int) -> Image:
	return TeamRecolour.recolour(strip, Color([SIGNAL, KOBOLT][player][1]))


func _region_image(atlas: IsoAtlas, part: StringName, player: int) -> Image:
	var page: Image = atlas.image(IsoAtlas.page_of(part))
	return page.get_region(atlas.region(ID, part, -1, player))


func test_the_fixture_is_its_sheets_canvases_at_each_parts_factor() -> void:
	var sheet: IsoSheetDef = _sheet(true)
	for part: StringName in PARTS:
		var image: Image = IsoAtlas.read_png(sheet.path(part, -1))
		assert_object(image).is_not_null()
		assert_that(image.get_size()).is_equal(
			IsoAtlas.raster_size(CANVAS, IsoAtlas.part_factor(part))
		)
	assert_str(sheet.path(&"hull", -1)).is_equal(ROOT.path_join("fixture_png_bld_hull.png"))


func test_a_png_sheet_packs_to_the_regions_and_offsets_of_an_svg_sheet_of_the_same_canvases(
) -> void:
	for scale: float in [1.0, 0.875]:
		var png: IsoAtlas = IsoAtlas.build([_sheet(true)], _arts(), scale)
		var svg: IsoAtlas = IsoAtlas.build([_sheet(false)], _arts(), scale, false, _svg)
		assert_float(png.bake_scale()).is_equal(scale)
		assert_str(png.pages_text()).is_equal(svg.pages_text())
		for player: int in 2:
			for part: StringName in PARTS:
				var at: int = png.base(ID, part, -1, player)
				var at_svg: int = svg.base(ID, part, -1, player)
				assert_bool(png.frame_region(at, 0).has_area()).is_true()
				assert_that(png.frame_region(at, 0)).is_equal(svg.frame_region(at_svg, 0))
				assert_that(png.frame_offset(at, 0)).is_equal(svg.frame_offset(at_svg, 0))
		var planned: Vector2i = IsoAtlas.planned_page([_sheet(true)], _arts(), scale)
		assert_that(planned).is_equal(IsoAtlas.planned_page([_sheet(false)], _arts(), scale, _svg))


func test_each_player_has_its_own_keyed_slot_and_the_shadow_is_shared() -> void:
	var atlas: IsoAtlas = IsoAtlas.build(
		[_sheet(true)], _arts(), 1.0, true, Callable(), {}, 0, _twin
	)
	for part: StringName in [&"hull", &"dmg2"]:
		assert_that(atlas.region(ID, part, -1, 0)).is_not_equal(atlas.region(ID, part, -1, 1))
	assert_that(atlas.region(ID, &"shadow", -1, 0)).is_equal(atlas.region(ID, &"shadow", -1, 1))
	# Each slot holds the twin's recolour of the PNG in that player's mid, and nothing else.
	for player: int in 2:
		for part: StringName in [&"hull", &"dmg2"]:
			var source: Image = IsoAtlas.read_png(_sheet(true).path(part, -1))
			var want: Image = _twin(source, player)
			assert_that(_region_image(atlas, part, player).get_data()).is_equal(want.get_data())
	var shadow: Image = IsoAtlas.read_png(_sheet(true).path(&"shadow", -1))
	assert_that(_region_image(atlas, &"shadow", 0).get_data()).is_equal(shadow.get_data())


func test_under_the_dummy_renderer_the_keyed_frames_stay_in_the_sentinel() -> void:
	assert_bool(TeamRecolourPass.available()).is_false()
	var pass_node: TeamRecolourPass = TeamRecolourPass.new()
	var recolour: Callable = func(strip: Image, player: int) -> Image:
		return pass_node.recolour(strip, Color([SIGNAL, KOBOLT][player][1]))
	var atlas: IsoAtlas = IsoAtlas.build(
		[_sheet(true)], _arts(), 1.0, true, Callable(), {}, 0, recolour
	)
	assert_bool(pass_node.used_gpu).is_false()
	for player: int in 2:
		var source: Image = IsoAtlas.read_png(_sheet(true).path(&"hull", -1))
		assert_that(_region_image(atlas, &"hull", player).get_data()).is_equal(source.get_data())
		assert_float(TeamRecolour.coverage(_region_image(atlas, &"hull", player))).is_greater(0.0)


func test_world_sort_owns_the_pass_and_recolours_through_it() -> void:
	var sort: WorldSort = auto_free(WorldSort.new())
	assert_object(sort.recolour_pass).is_not_null()
	assert_int(sort.get_child_count()).is_equal(0)  # The y-sort's children stay the sprites.


func test_below_scale_one_a_frame_is_resized_with_lanczos_and_at_one_it_is_the_png() -> void:
	var at_one: IsoAtlas = IsoAtlas.build([_sheet(true)], _arts(), 1.0, true)
	var shadow: Image = IsoAtlas.read_png(_sheet(true).path(&"shadow", -1))
	assert_that(_region_image(at_one, &"shadow", 0).get_data()).is_equal(shadow.get_data())
	var scale: float = 0.875
	var low: IsoAtlas = IsoAtlas.build([_sheet(true)], _arts(), scale, true)
	for part: StringName in PARTS:
		var raster: Vector2i = IsoAtlas.raster_size(CANVAS, scale * IsoAtlas.part_factor(part))
		assert_that(low.region(ID, part, -1, 0).size).is_equal(raster)
	var raster_shadow: Vector2i = IsoAtlas.raster_size(CANVAS, scale)
	var want: Image = ArtResize.lanczos(shadow, raster_shadow)
	assert_that(_region_image(low, &"shadow", 0).get_data()).is_equal(want.get_data())


func test_the_iso_gallery_shows_a_png_frame_at_its_size_in_the_sentinel_headless() -> void:
	var page: Control = auto_free(load("res://game/view/art_gallery_iso.gd").new())
	var path: String = _sheet(true).path(&"hull", -1)
	var shown: Image = page.call("_png_frame", path, Vector2(CANVAS) * 0.5, 1)
	assert_that(shown.get_size()).is_equal(CANVAS / 2)
	assert_float(TeamRecolour.coverage(shown)).is_greater(0.0)


func test_a_mission_only_png_sheet_is_left_out_unless_included_and_then_packs_as_the_png() -> void:
	# P728's filter and this PNG path together: `include` decides whether the sheet is on the page,
	# the PNG path how its frames get there (each player's keyed slot, one shadow).
	var sheet: IsoSheetDef = _sheet(true)
	sheet.mission_only = true
	var left_out: IsoAtlas = IsoAtlas.build([sheet], _arts(), 1.0)
	assert_bool(left_out.is_empty()).is_true()
	assert_int(left_out.base(ID, &"hull", -1)).is_equal(-1)
	var include: Array[StringName] = [ID]
	var packed: IsoAtlas = IsoAtlas.build(
		[sheet], _arts(), 1.0, false, Callable(), {}, 0, Callable(), include
	)
	var plain: IsoAtlas = IsoAtlas.build([_sheet(true)], _arts(), 1.0)
	assert_str(packed.pages_text()).is_equal(plain.pages_text())
	for player: int in 2:
		for part: StringName in PARTS:
			var at: int = packed.base(ID, part, -1, player)
			assert_that(packed.frame_region(at, 0)).is_equal(
				plain.frame_region(plain.base(ID, part, -1, player), 0)
			)
	assert_that(packed.frame_region(packed.base(ID, &"hull", -1, 1), 0)).is_not_equal(
		packed.frame_region(packed.base(ID, &"hull", -1, 0), 0)
	)
	assert_that(packed.frame_region(packed.base(ID, &"shadow", -1, 1), 0)).is_equal(
		packed.frame_region(packed.base(ID, &"shadow", -1, 0), 0)
	)


## B14: below bake scale 1.0 a pre-rendered frame is resized on premultiplied alpha, so its edge
## is no darker than the premultiplied reference; a plain Lanczos pulls the clear texels' black
## into the edge (on the refinery's hull, most edge texels by over 0.1 of luminance).
func test_a_resized_png_frame_has_no_dark_rim_at_its_edge() -> void:
	var sheet: IsoSheetDef = (load(IsoIndex.PATH) as IsoIndex).sheet(&"refinery")
	assert_bool(sheet.png).is_true()
	var source: Image = IsoAtlas.read_png(sheet.path(&"hull", -1))
	var canvas: Vector2i = sheet.frame_size(&"hull")
	for scale: float in [IsoAtlas.MIN_SCALE, 0.5]:
		var atlas: IsoAtlas = IsoAtlas.build([sheet], _arts(), scale, true)
		var got: Image = atlas.image(IsoAtlas.page_of(&"hull")).get_region(
			atlas.region(&"refinery", &"hull", -1, 0)
		)
		var raster: Vector2i = IsoAtlas.raster_size(canvas, scale)
		var crop: Rect2i = IsoAtlas.trim_rect(canvas, sheet.frame_box(&"hull", -1, 0), scale)
		var want: Image = ArtResize.lanczos(source, raster).get_region(crop)
		var plain: Image = source.duplicate()
		plain.resize(raster.x, raster.y, Image.INTERPOLATE_LANCZOS)
		plain = plain.get_region(crop)
		assert_that(got.get_size()).is_equal(want.get_size())
		var edge: int = 0
		var dark_plain: int = 0
		for y: int in want.get_height():
			for x: int in want.get_width():
				var reference: Color = want.get_pixel(x, y)
				if reference.a8 < 8 or reference.a8 > 200:
					continue
				edge += 1
				var drop: float = reference.get_luminance() - got.get_pixel(x, y).get_luminance()
				(
					assert_float(drop)
					. override_failure_message("scale %s (%d, %d)" % [scale, x, y])
					. is_less_equal(0.1)
				)
				if reference.get_luminance() - plain.get_pixel(x, y).get_luminance() > 0.1:
					dark_plain += 1
		assert_int(edge).is_greater(100)
		# The case has teeth: the plain resize darkens a good share of the same edge.
		assert_int(dark_plain).override_failure_message(str(scale)).is_greater(edge / 3)
