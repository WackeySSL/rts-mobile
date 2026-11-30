extends GdUnitTestSuite
## The wall band of the sorted page (ADR 0053 amendment A5 and A6, plan P656d2): the pieces packed
## lit only (P742: dim is a draw colour) under every sheet's frames, within the row cap, with the
## placeholder pieces of `wall_rig.gd` (the real art is P656d4's).

const Rig: GDScript = preload("res://tests/view/support/wall_rig.gd")
const SHADE: int = 140


func test_the_band_holds_every_piece_lit_only_within_the_row_cap() -> void:
	var atlas: IsoAtlas = IsoAtlas.build([], [], 1.0, true, Callable(), Rig.pieces())
	assert_int(atlas.wall_band_rows()).is_between(1, IsoAtlas.WALL_BAND_ROWS_MAX)
	assert_int(atlas.image().get_height()).is_equal(atlas.wall_band_rows())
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


func test_the_band_sits_under_the_sources_and_moves_none_of_their_regions() -> void:
	var sources: Dictionary[StringName, Image] = {}
	for name: String in ["a", "b", "c"]:
		sources[StringName(name)] = Image.create(
			300, 90 + name.unicode_at(0), false, Image.FORMAT_RGBA8
		)
	var plain: RuntimeAtlas = RuntimeAtlas.build_images(sources.duplicate(), 4096, true)
	var band: Dictionary[StringName, Image] = IsoAtlas.wall_band(Rig.pieces())
	var banded: RuntimeAtlas = RuntimeAtlas.build_images(sources.duplicate(), 4096, true, band)
	var below: int = plain.image().get_height()
	for key: StringName in sources:
		assert_that(banded.region(key)).is_equal(plain.region(key))
	for key: StringName in band:
		assert_int(banded.region(key).position.y).is_greater_equal(below)
	assert_int(banded.image().get_height() - below).is_equal(IsoAtlas.band_rows(band))


func test_a_page_that_leaves_no_room_for_the_band_lowers_the_scale() -> void:
	var canvases: Array[Vector2i] = []
	for at: int in 40:
		canvases.append(Vector2i(400, 400))
	var plain: float = IsoAtlas.fit_scale(canvases, 1.0)
	var reserved: float = IsoAtlas.fit_scale(canvases, 1.0, [], [], IsoAtlas.WALL_BAND_ROWS_MAX)
	assert_float(reserved).is_less_equal(plain)
	var page: Vector2i = IsoAtlas.page_size(canvases, reserved)
	assert_int(page.y + IsoAtlas.WALL_BAND_ROWS_MAX).is_less_equal(IsoAtlas.PAGE_MAX_PX)


func test_the_cross_faction_page_and_the_band_stay_inside_the_budget() -> void:
	var cross: int = 2865  # `test_iso_atlas_budget.gd`'s TODAY_CROSS (UF2's ticks, P857's Spudder).
	assert_int(cross + IsoAtlas.WALL_BAND_ROWS_MAX).is_less_equal(3584)
	# 2865 + the lit-only band's cap of 640 (P742; 768 before) is 3505.
	assert_int(IsoAtlas.WALL_BAND_ROWS_MAX).is_equal(640)
	assert_int(cross + IsoAtlas.WALL_BAND_ROWS_MAX).is_equal(3505)
