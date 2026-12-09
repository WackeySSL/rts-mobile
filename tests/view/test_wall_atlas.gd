extends GdUnitTestSuite
## The wall band of the sorted page (ADR 0053 amendment A5 and A6, plan P656d2): the pieces packed
## lit only (P742: dim is a draw colour) under every sheet's frames, within the row cap, with the
## placeholder pieces of `wall_rig.gd` (the real art is P656d4's).

const Rig: GDScript = preload("res://tests/view/support/wall_rig.gd")


func test_the_band_holds_every_piece_lit_only_within_the_row_cap() -> void:
	var atlas: IsoAtlas = IsoAtlas.build([], [], 1.0, true, Callable(), Rig.pieces())
	assert_int(atlas.wall_band_rows()).is_between(1, IsoAtlas.WALL_BAND_ROWS_MAX)
	assert_int(atlas.image().get_height()).is_less_equal(atlas.wall_band_rows())
	for key: StringName in WallKit.all_keys():
		var region: Rect2i = atlas.wall_region(key)
		assert_that(region.size).is_equal(TerrainKitDef.WALL_CANVAS)
		assert_bool(Rect2i(Vector2i.ZERO, atlas.image().get_size()).encloses(region)).is_true()
	assert_bool(atlas.wall_region(&"rock/wall_top/9").has_area()).is_false()


func test_a_lit_region_is_the_piece_and_the_page_holds_no_dim_key() -> void:
	var pieces: Dictionary[StringName, Image] = Rig.pieces()
	var key: StringName = WallKit.all_keys()[4]
	var want: Color = pieces[key].get_pixel(10, 10)
	var band: Dictionary[StringName, Image] = IsoAtlas.wall_band(pieces)
	assert_int(band.size()).is_equal(pieces.size())
	for name: StringName in band:
		assert_bool(String(name).begins_with("dim:")).override_failure_message(name).is_false()
		assert_bool(String(name).begins_with(IsoAtlas.WALL_LIT)).is_true()
	var atlas: IsoAtlas = IsoAtlas.build([], [], 1.0, true, Callable(), pieces)
	var lit: Rect2i = atlas.wall_region(key)
	assert_that(atlas.image().get_pixel(lit.position.x + 10, lit.position.y + 10)).is_equal(want)


func test_the_dim_colour_is_the_fogs_factor_on_red_green_and_blue_and_white_when_lit() -> void:
	for shade: int in [0, 1, 70, 140, 200, 255]:
		var k: float = 1.0 - shade / 255.0
		var dim: Color = IsoAtlas.state_colour(true, shade)
		assert_that(dim).is_equal(Color(k, k, k, 1.0))
		assert_that(IsoAtlas.state_colour(false, shade)).is_equal(Color.WHITE)
	assert_that(IsoAtlas.state_colour(true, 255)).is_equal(Color(0, 0, 0, 1))


func test_a_dim_wall_goes_toward_fog_rgb_and_a_lit_wall_does_not() -> void:
	var fog: Color = Color("1B2430")
	for shade: int in [70, 140, 255]:
		var a: float = shade / 255.0
		var dim: Color = IsoAtlas.state_colour(true, shade, fog)
		var plain: Color = IsoAtlas.state_colour(true, shade)
		assert_float(dim.r).is_equal_approx(1.0 - a + a * fog.r / 0.5, 0.0001)
		assert_float(dim.b).is_equal_approx(1.0 - a + a * fog.b / 0.5, 0.0001)
		assert_bool(dim.b > dim.r and dim.r > plain.r).is_true()  # Bluer, and lighter than black.
		assert_that(IsoAtlas.state_colour(false, shade, fog)).is_equal(Color.WHITE)


func test_the_band_shares_the_page_and_adds_no_more_than_its_own_rows() -> void:
	var sources: Dictionary[StringName, Image] = {}
	for name: String in ["a", "b", "c"]:
		sources[StringName(name)] = Image.create(
			300, 90 + name.unicode_at(0), false, Image.FORMAT_RGBA8
		)
	var plain: RuntimeAtlas = RuntimeAtlas.build_images(sources.duplicate(), 4096, true)
	var band: Dictionary[StringName, Image] = IsoAtlas.wall_band(Rig.pieces())
	var banded: RuntimeAtlas = RuntimeAtlas.build_images(sources.duplicate(), 4096, true, band)
	assert_int(banded.image().get_height()).is_less_equal(
		plain.image().get_height() + IsoAtlas.band_rows(band)
	)
	# Every region is its own picture, wherever the layout put it.
	var whole: Rect2i = Rect2i(Vector2i.ZERO, banded.image().get_size())
	for key: StringName in sources:
		assert_that(banded.region(key).size).is_equal(plain.region(key).size)
		assert_bool(whole.encloses(banded.region(key))).is_true()
	for key: StringName in band:
		assert_that(banded.region(key).size).is_equal(band[key].get_size())
		assert_bool(whole.encloses(banded.region(key))).is_true()


func test_a_page_that_leaves_no_room_for_the_band_lowers_the_scale() -> void:
	var canvases: Array[Vector2i] = []
	for at: int in 40:
		canvases.append(Vector2i(400, 400))
	var plain: float = IsoAtlas.fit_scale(canvases, 1.0)
	var reserved: float = IsoAtlas.fit_scale(canvases, 1.0, [], [], IsoAtlas.WALL_BAND_ROWS_MAX)
	assert_float(reserved).is_less_equal(plain)
	var page: Vector2i = IsoAtlas.page_size(canvases, reserved)
	assert_int(page.y + IsoAtlas.WALL_BAND_ROWS_MAX).is_less_equal(IsoAtlas.PAGE_MAX_PX)
