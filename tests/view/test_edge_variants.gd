extends GdUnitTestSuite
## Edge variants by hash (plan row P656h, ADR 0053 section 7): a blend side, and a shore or rock
## edge side towards grass, sand or scrub, has a second piece `<mask>_1` (the band mirrored along
## its edge); `TerrainKit.edge_hash` picks one per edge, the same from the cells on both sides of
## it, so a long straight edge does not repeat one piece. Corners keep one piece, a call without a
## cell keeps variant 0, and the ground page with the variants stays within 512 rows.

const KIT: String = "res://assets/art/terrain/kit.tres"
const LOOK_KIT: String = "res://assets/art/terrain/looks/heron/kit.tres"
const CRAGS_KIT: String = "res://assets/art/terrain/looks/crags/kit.tres"
const MAP: String = "res://data/maps/kestrel_flats.tres"
const PAGE_ROWS_MAX: int = 512
## The ground page with the variants: 7 shelves of 68 rows (213 pieces, 31 a shelf), pinned so a
## new piece that needs another shelf is a decision, not a surprise. 408 before P656h.
const PAGE_ROWS: int = 476
const VARIANT_PIECES: int = 36  ## 4 sides x 3 blend terrains, x 3 neighbours for shores and edges.
const RUN_MAX: int = 6  ## The longest run of one variant along the 64-cell edges below.
## A variant 1 band covers the same ground as variant 0 within this share of its opaque texels.
const AREA_SLACK: float = 0.06
## Variant 0 and 1 differ in at least this share of variant 0's opaque texels (not a copy).
const DIFFER_MIN: float = 0.05


func test_the_edge_hash_is_the_same_from_the_cells_on_both_sides() -> void:
	for y: int in range(0, 40, 3):
		for x: int in range(0, 40, 7):
			var at: Vector2i = Vector2i(x, y)
			# ne of (x, y) is sw of (x, y - 1); nw of (x, y) is se of (x - 1, y).
			assert_int(TerrainKit.edge_hash(at, 0)).is_equal(
				TerrainKit.edge_hash(at + Vector2i(0, -1), 2)
			)
			assert_int(TerrainKit.edge_hash(at, 3)).is_equal(
				TerrainKit.edge_hash(at + Vector2i(-1, 0), 1)
			)
			# The four edges of a cell are four different edges.
			var seen: Dictionary[int, bool] = {}
			for edge: int in 4:
				seen[TerrainKit.edge_hash(at, edge)] = true
			assert_int(seen.size()).is_equal(4)


func test_a_long_straight_edge_mixes_both_variants_and_corners_keep_one_piece() -> void:
	var kit: TerrainKitDef = load(KIT) as TerrainKitDef
	var cases: Array[Array] = [
		# own terrain, the neighbour at the ne edge, the expected variant 0 key
		[&"water", &"sand", &"water/shore/sand_side_ne"],
		[&"rock", &"grass", &"rock/edge/grass_side_ne"],
		[&"grass", &"scrub", &"scrub/blend/side_ne"],
	]
	for case: Array in cases:
		var own: StringName = case[0]
		var edges: Array[StringName] = [case[1], own, own, own]
		var diagonals: Array[StringName] = [case[1], case[1], own, own]
		if own == &"grass":
			diagonals = [own, own, own, own]
		var keys: Dictionary[StringName, int] = {}
		var run: int = 0
		var longest: int = 0
		var last: StringName = &""
		for x: int in 64:
			var key: StringName = TerrainKit.edge_key(kit, own, edges, diagonals, Vector2i(x, 9))
			assert_str(String(key).trim_suffix("_1")).is_equal(String(case[2]))
			keys[key] = keys.get(key, 0) + 1
			run = run + 1 if key == last else 1
			longest = maxi(longest, run)
			last = key
		assert_int(keys.size()).override_failure_message(str(case)).is_equal(2)
		assert_int(longest).override_failure_message(str(case)).is_less_equal(RUN_MAX)
		# No cell: variant 0, as every caller had before P656h.
		assert_str(String(TerrainKit.edge_key(kit, own, edges, diagonals))).is_equal(
			String(case[2])
		)
	# A corner has one piece: an inner corner of water towards sand at the north diagonal.
	var water: Array[StringName] = [&"water", &"water", &"water", &"water"]
	var corner: Array[StringName] = [&"sand", &"water", &"water", &"water"]
	for x: int in 16:
		(
			assert_str(String(TerrainKit.edge_key(kit, &"water", water, corner, Vector2i(x, 3))))
			. is_equal("water/shore/sand_inner_n")
		)


func test_every_variant_is_listed_baked_and_a_mirrored_band_of_its_first_piece() -> void:
	for path: String in [KIT, LOOK_KIT, CRAGS_KIT]:
		var kit: TerrainKitDef = load(path) as TerrainKitDef
		var found: int = 0
		for key: StringName in kit.pieces:
			if not String(key).ends_with("_1") or String(key).begins_with("bridge/"):
				continue
			found += 1
			var first: StringName = StringName(String(key).trim_suffix("_1"))
			assert_bool(kit.pieces.has(first)).override_failure_message(key).is_true()
			var parts: PackedStringArray = String(key).split("/")
			assert_bool(kit.masks[StringName(parts[1])].has(parts[2])).is_true()
			var a: Image = _image(kit, first)
			var b: Image = _image(kit, key)
			assert_that(Vector2i(b.get_size())).is_equal(TerrainKitDef.TILE)
			var area_a: int = _opaque(a)
			var area_b: int = _opaque(b)
			(
				assert_float(absf(area_b - area_a) / maxf(area_a, 1.0))
				. override_failure_message("%s %d %d" % [key, area_a, area_b])
				. is_less_equal(AREA_SLACK)
			)
			(
				assert_float(_differing(a, b) / maxf(area_a, 1.0))
				. override_failure_message(key)
				. is_greater(DIFFER_MIN)
			)
		assert_int(found).override_failure_message(path).is_equal(VARIANT_PIECES)


func test_the_ground_page_with_the_variants_stays_within_512_rows() -> void:
	var map: MapDef = load(MAP) as MapDef
	var ids: Array[StringName] = []
	for def: TerrainDef in map.terrain.terrains:
		ids.append(def.id)
	for path: String in [KIT, LOOK_KIT, CRAGS_KIT]:
		var kit: TerrainKitDef = load(path) as TerrainKitDef
		var look: StringName = &"heron" if path == LOOK_KIT else &""
		if path == CRAGS_KIT:
			look = &"crags"
		var art: GroundAtlas = GroundAtlas.build(ids, look, GroundAtlas.LOOK_ROOT, kit)
		var rows: int = art.kit_image().get_height()
		print("%s ground page: %d rows" % [path, rows])
		assert_int(rows).override_failure_message(path).is_less_equal(PAGE_ROWS_MAX)
		assert_int(rows).override_failure_message(path).is_equal(PAGE_ROWS)
		for key: StringName in kit.pieces:
			if String(key).ends_with("_1") and not String(key).begins_with("bridge/"):
				assert_that(art.kit_coords(key)).override_failure_message(key).is_not_equal(
					Vector2i(-1, -1)
				)


func _image(kit: TerrainKitDef, key: StringName) -> Image:
	return (load(kit.dir.path_join(kit.pieces[key])) as Texture2D).get_image()


func _opaque(image: Image) -> int:
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			count += int(image.get_pixel(x, y).a > 0.5)
	return count


## The number of texels whose alpha differs by more than a half between `a` and `b`.
func _differing(a: Image, b: Image) -> int:
	var count: int = 0
	for y: int in a.get_height():
		for x: int in a.get_width():
			count += int(absf(a.get_pixel(x, y).a - b.get_pixel(x, y).a) > 0.5)
	return count
