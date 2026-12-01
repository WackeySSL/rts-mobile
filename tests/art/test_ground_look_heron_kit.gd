extends GdUnitTestSuite
## The Heron Fords look's kit (plan row P656c2a, ADR 0053 section 7): `looks/heron/kit.tres` is the
## standard kit with Heron's own grass, sand and water ground pieces (bases, blends, shores, foam),
## grass and sand roads, and rock and scrub bases with boulders and shrubs (Michael, 2026-11-29),
## baked by `tools/prerender` from `models/terrain/looks/heron/`. Every
## other piece is the standard art. Its ground page stays within 512 rows, and Heron Fords draws
## its ground and its roads from it in the game.

const Rig: GDScript = preload("res://tests/view/support/ground_rig.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const LOOK_KIT: String = "res://assets/art/terrain/looks/heron/kit.tres"
const DECOR: String = "res://assets/art/terrain/looks/heron/decor.tres"
const MAP: String = "res://data/maps/heron_fords.tres"
const OWN: String = "looks/heron/heron_"
const PAGE_ROWS: int = 512
const GRASS_BASES: int = 4  ## ADR 0053: at most 4 variants of a terrain a look replaces.
## Heron's own pieces: 4 grass, 4 sand and 4 water bases, 8 sand blends, 12 shores, 4 foam pieces
## 6 roads each on grass and sand, 4 rock and 4 scrub bases, P656g's 36 shores and 36 rock edges
## by neighbour, and P656h's second side pieces: 4 sand blends, 12 shores and 12 rock edges.
const OWN_PIECES: int = 4 + 4 + 4 + 8 + 12 + 4 + 12 + 4 + 4 + 36 + 36 + 4 + 12 + 12


func after_test() -> void:
	CommandQueue.clear()


func test_the_look_kit_is_the_standard_one_with_herons_own_ground_and_roads() -> void:
	var standard: TerrainKitDef = load(KIT) as TerrainKitDef
	var look: TerrainKitDef = load(LOOK_KIT) as TerrainKitDef
	var own: int = 0
	for key: StringName in look.pieces:
		var file: String = look.pieces[key]
		(
			assert_bool(ResourceLoader.exists(look.dir.path_join(file)))
			. override_failure_message(file)
			. is_true()
		)
		var parts: PackedStringArray = String(key).split("/")
		var replaced: bool = (
			(
				parts[0] in ["grass", "sand", "water"]
				and parts[1] in ["base", "blend", "shore", "foam", "road"]
			)
			or parts[0] in ["rock", "scrub"] and parts[1] == "base"
			or parts[0] == "rock" and parts[1] == "edge"
		)
		if replaced:
			own += 1
			assert_str(file).override_failure_message(key).starts_with(OWN)
			assert_str(file).is_equal(OWN + standard.pieces[key])
		else:
			assert_str(file).override_failure_message(key).is_equal(standard.pieces[key])
	assert_int(own).is_equal(OWN_PIECES)
	for key: StringName in standard.pieces:
		if not (String(key).begins_with("grass/base/") or String(key).begins_with("rock/base/")):
			assert_bool(look.pieces.has(key)).override_failure_message(key).is_true()
	assert_int(look.variants_of(&"grass", &"base").size()).is_equal(GRASS_BASES)
	assert_array(Array(look.stone_variants[&"grass/base"])).is_equal([2, 3])
	assert_int(look.variants_of(&"rock", &"base").size()).is_equal(4)
	assert_bool(look.stone_variants.has(&"rock/base")).is_false()  # Every rock base has boulders.


func test_every_own_piece_is_a_flat_diamond_and_herons_tones_differ_from_the_standard() -> void:
	var standard: TerrainKitDef = load(KIT) as TerrainKitDef
	var look: TerrainKitDef = load(LOOK_KIT) as TerrainKitDef
	for key: StringName in look.pieces:
		if not String(look.pieces[key]).begins_with(OWN):
			continue
		var image: Image = (load(look.dir.path_join(look.pieces[key])) as Texture2D).get_image()
		assert_that(Vector2i(image.get_size())).override_failure_message(key).is_equal(
			TerrainKitDef.TILE
		)
	# Meadow grass is greener, shingle sand greyer and river water bluer than the standard look.
	var grass: Color = _mean(look, &"grass/base/0")
	assert_float(grass.g - grass.r).is_greater(
		_mean(standard, &"grass/base/0").g - _mean(standard, &"grass/base/0").r
	)
	var sand: Color = _mean(look, &"sand/base/0")
	assert_float(sand.s).is_less(_mean(standard, &"sand/base/0").s)
	var water: Color = _mean(look, &"water/base/0")
	assert_float(water.b - water.g).is_greater(
		_mean(standard, &"water/base/0").b - _mean(standard, &"water/base/0").g
	)


func test_the_looks_ground_page_holds_every_piece_within_512_rows() -> void:
	var look: TerrainKitDef = load(LOOK_KIT) as TerrainKitDef
	var map: MapDef = load(MAP) as MapDef
	var ids: Array[StringName] = []
	for def: TerrainDef in map.terrain.terrains:
		ids.append(def.id)
	var art: GroundAtlas = GroundAtlas.build(ids, &"heron", GroundAtlas.LOOK_ROOT, look)
	var page: Image = art.kit_image()
	assert_int(page.get_height()).is_between(1, PAGE_ROWS)
	print("heron ground page: %d rows of %d" % [page.get_height(), page.get_width()])
	for key: StringName in look.pieces:
		if String(look.pieces[key]).begins_with(OWN):
			assert_that(art.kit_coords(key)).override_failure_message(key).is_not_equal(
				Vector2i(-1, -1)
			)


func test_heron_fords_draws_its_looks_ground_and_its_roads_in_the_game() -> void:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = load(MAP)
	scenario.rules = load(Rig.RULES)
	var runner: MatchRunner = auto_free(Rig.runner(scenario))
	var ground: GroundLayer = auto_free(GroundLayer.new())
	ground.runner = runner
	ground.kit = load(KIT) as TerrainKitDef
	add_child(ground)
	await await_idle_frame()
	assert_bool(ground.covers_map()).is_true()
	assert_int(ground.get_used_cells().size()).is_equal(0)  # No SVG diamond: the look's kit draws.
	var look: TerrainKitDef = load(LOOK_KIT) as TerrainKitDef
	var decor: LookDecorDef = load(DECOR) as LookDecorDef
	var drawn: int = 0
	for cell: Vector2i in decor.roads:
		var coords: Vector2i = ground.base_layer().get_cell_atlas_coords(cell)
		var symbol: String = (scenario.map as MapDef).rows[cell.y][cell.x]
		var terrain: StringName = &"grass" if symbol == "." else &"sand"
		var key: StringName = TerrainKit.road_key(look, terrain, decor.roads[cell])
		assert_that(coords).override_failure_message(str(cell)).is_equal(
			ground.atlas().kit_coords(key)
		)
		drawn += 1
	assert_int(drawn).is_equal(decor.roads.size())


func _mean(kit: TerrainKitDef, key: StringName) -> Color:
	var image: Image = (load(kit.dir.path_join(kit.pieces[key])) as Texture2D).get_image()
	var sum: Vector3 = Vector3.ZERO
	var count: int = 0
	for y: int in range(0, image.get_height(), 2):
		for x: int in range(0, image.get_width(), 2):
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.9:
				sum += Vector3(c.r, c.g, c.b)
				count += 1
	sum /= maxf(1.0, float(count))
	return Color(sum.x, sum.y, sum.z)


## Rock and scrub read as blocked ground (Michael, 2026-11-29): every Heron rock and scrub base has
## raised detail (boulders, shrubs), seen as texels far from the base's own mean tone, as the
## standard ones have since P656c2s (`test_ground_kit_blocked.gd`); the water's current lines are
## detail the flat standard water base has not.
func test_rock_and_scrub_bases_carry_boulders_and_shrubs_and_water_its_current_lines() -> void:
	var standard: TerrainKitDef = load(KIT) as TerrainKitDef
	var look: TerrainKitDef = load(LOOK_KIT) as TerrainKitDef
	for terrain: String in ["rock", "scrub", "water"]:
		for number: int in 4:
			var key: StringName = StringName("%s/base/%d" % [terrain, number])
			var own: float = _detail(look, key)
			assert_float(own).override_failure_message(key).is_greater(0.04)
			if terrain == "water":
				assert_float(own).override_failure_message(key).is_greater(
					_detail(standard, &"water/base/0") * 2.0
				)


## The share of opaque texels more than 0.12 away (summed RGB) from the piece's mean.
func _detail(kit: TerrainKitDef, key: StringName) -> float:
	var image: Image = (load(kit.dir.path_join(kit.pieces[key])) as Texture2D).get_image()
	var mean: Color = _mean(kit, key)
	var far: int = 0
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.9:
				count += 1
				far += int(absf(c.r - mean.r) + absf(c.g - mean.g) + absf(c.b - mean.b) > 0.12)
	return float(far) / maxf(1.0, float(count))
