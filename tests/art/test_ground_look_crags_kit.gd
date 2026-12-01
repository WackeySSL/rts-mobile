extends GdUnitTestSuite
## The Curlew Crags look's kit (plan row P656c2b, ADR 0053 section 7): `looks/crags/kit.tres` is the
## standard kit with Crags' own grass, sand, scrub and rock ground pieces (bases, blends, the grass
## and sand roads, the rock edges by neighbour), baked by `tools/prerender` from
## `models/terrain/looks/crags/`: upland turf with grey stones, pass floors with cracks and plates,
## thorn heath, banded grey cliff rock with low boulders. The ridge route adds its own raised rock
## (`raised_walls`: the ridge's faces, tops and rims, which replace the standard rock walls) and its
## own conifers, and the ridge's cast shadow on the ground. Every other piece (water, ore, crests,
## ramps, the other props) is the standard art.
## Its ground page stays within 512 rows, and Curlew Crags draws its ground and its roads from it
## in the game.

const Rig: GDScript = preload("res://tests/view/support/ground_rig.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const LOOK_KIT: String = "res://assets/art/terrain/looks/crags/kit.tres"
const HERON_KIT: String = "res://assets/art/terrain/looks/heron/kit.tres"
const DECOR: String = "res://assets/art/terrain/looks/crags/decor.tres"
const MAP: String = "res://data/maps/curlew_crags.tres"
const OWN: String = "looks/crags/crags_"
const PAGE_ROWS: int = 512
const BASES: int = 4  ## ADR 0053: at most 4 variants of a terrain a look replaces.
## Crags' own pieces: 4 bases each of grass, sand, scrub and rock, 8 blends each of sand and scrub,
## 6 roads each on grass and sand, and the 36 rock edges by neighbour.
const OWN_PIECES: int = 4 * 4 + 8 + 8 + 6 + 6 + 36
const RIDGE_PIECES: int = 105  ## Round 3: faces per drop and corner, tops, corner fills, rims.
const TREES: int = 6
const SHADOWS: int = 2  ## The ridge's cast shadow at its foot, `rock/shadow/<nw|nw_w>`.
## Two looks differ in a terrain when their base 0 means are this far apart (summed RGB).
const DIFFER: float = 0.05


func after_test() -> void:
	CommandQueue.clear()


func test_the_look_kit_is_the_standard_one_with_crags_own_ground_and_roads() -> void:
	var standard: TerrainKitDef = load(KIT) as TerrainKitDef
	var look: TerrainKitDef = load(LOOK_KIT) as TerrainKitDef
	var own: int = 0
	var ridge: int = 0
	var trees: int = 0
	var shadows: int = 0
	for key: StringName in look.pieces:
		var file: String = look.pieces[key]
		(
			assert_bool(ResourceLoader.exists(look.dir.path_join(file)))
			. override_failure_message(file)
			. is_true()
		)
		var parts: PackedStringArray = String(key).split("/")
		var replaced: bool = (
			parts[0] in ["grass", "sand", "scrub"] and parts[1] in ["base", "blend", "road"]
			or parts[0] == "rock" and parts[1] in ["base", "edge"]
		)
		if _ridge(key) or String(key).begins_with("scrub/tree/") or _shadow(key):
			ridge += int(_ridge(key))
			trees += int(String(key).begins_with("scrub/tree/"))
			shadows += int(_shadow(key))
			assert_str(file).override_failure_message(key).starts_with(OWN)
		elif replaced:
			own += 1
			assert_str(file).is_equal(OWN + standard.pieces[key])
		else:
			assert_str(file).override_failure_message(key).is_equal(standard.pieces[key])
	assert_int(own).is_equal(OWN_PIECES)
	assert_int(ridge).is_equal(RIDGE_PIECES)
	assert_int(trees).is_equal(TREES)
	assert_int(shadows).is_equal(SHADOWS)
	assert_bool(look.raised_walls).is_true()
	for key: StringName in standard.pieces:
		if not (
			String(key).begins_with("grass/base/")
			or String(key).begins_with("rock/base/")
			or _ridge(key)
			or _own_variant(key)
		):
			assert_bool(look.pieces.has(key)).override_failure_message(key).is_true()
	# P656h's edge variants of Crags' own ground: none baked yet, so one piece a side.
	for key: StringName in look.pieces:
		assert_bool(_own_variant(key)).override_failure_message(key).is_false()
	for terrain: StringName in [&"grass", &"sand", &"scrub", &"rock"]:
		assert_int(look.variants_of(terrain, &"base").size()).is_equal(BASES)
	# No loose stones on the open ground (Michael, 2026-11-30); every rock base has its boulders.
	assert_bool(look.stone_variants.has(&"grass/base")).is_false()
	assert_bool(look.stone_variants.has(&"rock/base")).is_false()


func test_every_own_piece_is_a_flat_diamond_and_crags_tones_differ_from_the_others() -> void:
	var standard: TerrainKitDef = load(KIT) as TerrainKitDef
	var heron: TerrainKitDef = load(HERON_KIT) as TerrainKitDef
	var look: TerrainKitDef = load(LOOK_KIT) as TerrainKitDef
	for key: StringName in look.pieces:
		if not _own_ground(look, key):
			continue
		var image: Image = (load(look.dir.path_join(look.pieces[key])) as Texture2D).get_image()
		assert_that(Vector2i(image.get_size())).override_failure_message(key).is_equal(
			TerrainKitDef.TILE
		)
	# Cliff rock is greyer, heath darker, upland turf less yellow and the pass floor redder than the
	# standard look; grass and sand differ from Heron's too.
	assert_float(_mean(look, &"rock/base/0").s).is_less(_mean(standard, &"rock/base/0").s)
	assert_float(_mean(look, &"scrub/base/0").v).is_less(_mean(standard, &"scrub/base/0").v)
	var grass: Color = _mean(look, &"grass/base/0")
	var old: Color = _mean(standard, &"grass/base/0")
	assert_float(grass.g - grass.r).is_greater(old.g - old.r)
	var sand: Color = _mean(look, &"sand/base/0")
	old = _mean(standard, &"sand/base/0")
	assert_float(sand.r - sand.g).is_greater(old.r - old.g)
	for terrain: String in ["grass", "sand"]:
		var key: StringName = StringName("%s/base/0" % terrain)
		var a: Color = _mean(look, key)
		var b: Color = _mean(heron, key)
		var gap: float = absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
		assert_float(gap).override_failure_message(terrain).is_greater(DIFFER)


func test_the_looks_ground_page_holds_every_piece_within_512_rows() -> void:
	var look: TerrainKitDef = load(LOOK_KIT) as TerrainKitDef
	var map: MapDef = load(MAP) as MapDef
	var ids: Array[StringName] = []
	for def: TerrainDef in map.terrain.terrains:
		ids.append(def.id)
	var art: GroundAtlas = GroundAtlas.build(ids, &"crags", GroundAtlas.LOOK_ROOT, look)
	var page: Image = art.kit_image()
	assert_int(page.get_height()).is_between(1, PAGE_ROWS)
	print("crags ground page: %d rows of %d" % [page.get_height(), page.get_width()])
	for key: StringName in look.pieces:
		if _own_ground(look, key):
			assert_that(art.kit_coords(key)).override_failure_message(key).is_not_equal(
				Vector2i(-1, -1)
			)


func test_curlew_crags_draws_its_looks_ground_and_its_roads_in_the_game() -> void:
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
		assert_str(String(look.pieces[key])).starts_with(OWN)
		assert_that(coords).override_failure_message(str(cell)).is_equal(
			ground.atlas().kit_coords(key)
		)
		drawn += 1
	assert_int(drawn).is_equal(decor.roads.size())


## Rock and scrub read as blocked ground (P656c2s): every Crags rock and scrub base has raised
## detail (boulders and strata, thorn bushes), seen as texels far from the base's own mean tone.
func test_rock_and_scrub_bases_carry_boulders_and_thorn_bushes() -> void:
	var look: TerrainKitDef = load(LOOK_KIT) as TerrainKitDef
	for terrain: String in ["rock", "scrub"]:
		for number: int in BASES:
			var key: StringName = StringName("%s/base/%d" % [terrain, number])
			assert_float(_detail(look, key)).override_failure_message(key).is_greater(0.04)


## Whether `key` is a P656h edge variant (`<mask>_1`) of a kind Crags replaces with its own ground.
func _own_variant(key: StringName) -> bool:
	var parts: PackedStringArray = String(key).split("/")
	var replaced: bool = (
		parts[0] in ["grass", "sand", "scrub"] and parts[1] in ["base", "blend", "road"]
		or parts[0] == "rock" and parts[1] in ["base", "edge"]
	)
	return replaced and parts[2].ends_with("_1")


## Whether `key` is the ridge's cast shadow on the ground.
func _shadow(key: StringName) -> bool:
	return String(key).begins_with("rock/%s/" % WallKit.SHADOW)


## Whether `key` is a raised rock piece (face, top or rim), the ridge's in the look kit.
func _ridge(key: StringName) -> bool:
	return String(key).begins_with("rock/wall_")


## Whether `key` is one of the look's own ground pieces (not its ridge pieces or conifers).
func _own_ground(kit: TerrainKitDef, key: StringName) -> bool:
	return (
		String(kit.pieces[key]).begins_with(OWN)
		and not _ridge(key)
		and not String(key).begins_with("scrub/tree/")
	)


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
