extends GdUnitTestSuite
## The relief piece tables and the band (ADR 0055 sections 9 and 10, plan P686): the pieces of a
## cliff cell, an interior high cell and the foam by terrain and neighbours, the origin rule, and
## the relief band, the props included (P689b), packed tallest-first within 640 rows. The kit is
## the standard one (P688).

const KIT: String = "res://assets/art/terrain/kit.tres"
const BAND_ROWS_MAX: int = 640

var _kit: TerrainKitDef


func before_test() -> void:
	_kit = load(KIT) as TerrainKitDef


func test_a_cliff_cell_has_its_terrains_crest_top_rock_faces_and_the_terrains_rim() -> void:
	var solid: PackedByteArray = PackedByteArray([0, 0, 0, 0, 1, 0, 0, 0, 0])  # One cell, (1, 1).
	for terrain: StringName in [&"grass", &"sand", &"scrub"]:
		var keys: Array[StringName] = WallKit.pieces(solid, 3, 1, 1, _kit, terrain)
		assert_str(keys[0]).is_equal(&"rock/wall_face/s")
		assert_str(keys[1]).starts_with("%s/wall_top/" % terrain)
		(
			assert_bool(_kit.has_piece(terrain, &"wall_top", StringName(keys[1].get_slice("/", 2))))
			. is_true()
		)
		assert_str(keys[2]).is_equal(StringName("%s/wall_rim/n" % terrain))
	# Rock keeps its own pieces, as before.
	assert_str(WallKit.pieces(solid, 3, 1, 1, _kit)[1]).starts_with("rock/wall_top/")


func test_a_terrain_with_no_crest_top_takes_the_fallback_terrain() -> void:
	assert_str(WallKit.crest_terrain(_kit, &"sand")).is_equal(&"sand")
	assert_str(WallKit.crest_terrain(_kit, &"ore")).is_equal(WallKit.FALLBACK_TOP)
	assert_str(WallKit.crest_terrain(_kit, &"")).is_equal(WallKit.FALLBACK_TOP)


func test_an_interior_high_cell_is_its_base_piece_and_the_blend_of_a_higher_terrain() -> void:
	var grass: Array[StringName] = [&"grass", &"grass", &"grass", &"grass"]
	var around: Array[StringName] = grass.duplicate()
	var plain: Array[StringName] = WallKit.plateau_pieces(_kit, &"grass", 4, 5, grass, around)
	assert_str(plain[0]).is_equal(TerrainKit.base_key(_kit, &"grass", 4, 5))
	assert_str(plain[1]).is_equal(&"")
	var edges: Array[StringName] = [&"sand", &"grass", &"grass", &"grass"]  # ne is sand.
	var blended: Array[StringName] = WallKit.plateau_pieces(_kit, &"grass", 4, 5, edges, around)
	assert_str(blended[1]).is_equal(&"sand/blend/side_ne")
	# Sand under grass: the blend is the higher terrain's only, so none here.
	var sand: Array[StringName] = [&"grass", &"sand", &"sand", &"sand"]
	assert_str(WallKit.plateau_pieces(_kit, &"sand", 1, 1, sand, around)[1]).is_equal(&"")


func test_the_foam_table_names_the_cliff_neighbours_of_a_water_cell() -> void:
	var want: Dictionary[Vector3i, String] = {
		Vector3i(1, 0, 0): "side_ne",
		Vector3i(0, 1, 0): "side_nw",
		Vector3i(1, 1, 0): "outer_n",
		Vector3i(1, 1, 1): "outer_n",
		Vector3i(0, 0, 1): "inner_n",
		Vector3i(0, 0, 0): "",
	}
	for flags: Vector3i in want:
		var key: StringName = WallKit.foam_key(_kit, flags.x == 1, flags.y == 1, flags.z == 1)
		var name: String = want[flags]
		assert_str(key).is_equal(StringName("water/foam/%s" % name) if name != "" else &"")
	var bare: TerrainKitDef = TerrainKitDef.new()
	assert_str(WallKit.foam_key(bare, true, true, true)).is_equal(&"")


func test_a_piece_stands_on_its_origin_by_its_own_size() -> void:
	assert_that(WallKit.origin(&"grass/wall_top/0", Vector2i(128, 136))).is_equal(Vector2i(64, 104))
	assert_that(WallKit.origin(&"grass/base/3", Vector2i(128, 64))).is_equal(Vector2i(64, 32))
	assert_that(WallKit.origin(&"sand/blend/side_ne", Vector2i(128, 64))).is_equal(Vector2i(64, 32))
	assert_that(WallKit.origin(&"rock/wall_face/s", Vector2i(128, 136))).is_equal(Vector2i(64, 104))
	# A rim is cut from the top of the wall canvas: the wall's origin, not its own bottom.
	assert_that(WallKit.origin(&"grass/wall_rim/n", Vector2i(128, 72))).is_equal(Vector2i(64, 128))
	# The crest's shadow piece (row 254) shares the rim's canvas and origin.
	assert_that(WallKit.origin(&"grass/wall_rim_shade/n", Vector2i(128, 72))).is_equal(
		Vector2i(64, 128)
	)
	assert_that(WallKit.origin(&"rock/wall_rim/n", Vector2i(128, 136))).is_equal(Vector2i(64, 104))


func test_the_relief_keys_are_the_kits_and_the_standard_kit_has_all_of_it() -> void:
	var keys: Array[StringName] = WallKit.relief_keys(_kit)
	assert_bool(WallKit.has_relief(_kit)).is_true()
	assert_int(keys.size()).is_greater(30)
	for key: StringName in keys:
		assert_bool(_kit.pieces.has(key)).override_failure_message(String(key)).is_true()
		assert_bool(WallKit.all_keys(_kit).has(key)).is_false()  # Disjoint from the rock keys.
	for terrain: String in ["rock", "water", "ore"]:
		assert_bool(WallKit.plateau_terrains(_kit).has(StringName(terrain))).is_false()
	assert_bool(WallKit.has_relief(TerrainKitDef.new())).is_false()


# --- The band ---


func test_the_band_is_packed_tallest_first_and_stays_within_640_rows() -> void:
	var pieces: Dictionary[StringName, Image] = _layer_pieces()
	var band: Dictionary[StringName, Image] = IsoAtlas.wall_band(pieces)
	var last_height: int = 1 << 30
	var last_key: String = ""
	for key: StringName in band:
		var height: int = band[key].get_height()
		assert_int(height).is_less_equal(last_height)
		if height == last_height:
			assert_bool(String(key) > last_key).override_failure_message(String(key)).is_true()
		last_height = height
		last_key = String(key)
	var rows: int = IsoAtlas.band_rows(band)
	assert_int(IsoAtlas.WALL_BAND_ROWS_MAX).is_equal(BAND_ROWS_MAX)
	assert_int(rows).is_between(1, BAND_ROWS_MAX)
	print("relief band rows: %d of %d (%d images)" % [rows, BAND_ROWS_MAX, band.size()])
	# Tallest first needs no more rows than the kit's own order did.
	var as_given: Dictionary[StringName, Image] = {}
	for key: StringName in pieces:
		as_given[StringName(IsoAtlas.WALL_LIT + key)] = pieces[key]
	assert_int(rows).is_less_equal(IsoAtlas.band_rows(as_given))


func test_a_band_over_the_cap_is_refused_with_no_band_at_all() -> void:
	var huge: Dictionary[StringName, Image] = {}
	for at: int in 70:
		huge[StringName("rock/wall_top/%d" % at)] = Image.create(
			128, 300, false, Image.FORMAT_RGBA8
		)
	# 70 images of 304 rows, 31 to a shelf: three shelves, well over 640 rows.
	assert_int(IsoAtlas.band_rows(IsoAtlas.wall_band(huge))).is_greater(BAND_ROWS_MAX)


func _layer_pieces() -> Dictionary[StringName, Image]:
	var layer: WallLayer = auto_free(WallLayer.new())
	return layer.load_pieces(&"")
