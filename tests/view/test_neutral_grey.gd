extends GdUnitTestSuite
## Neutral units wear a neutral grey team look until they are claimed (B36, Michael 2026-12-02).
## A mission's neutral spawn draws its sheet with a grey art of its faction
## (`WorldSort.neutral_arts`, the `neutral_triad` of `data/team_look.tres`), an atlas player
## after the owners' that bakes only the neutral types (`cross_players`). A CLAIM brings the unit
## back with its id and the seat as owner in one tick, and `UnitLayer` dresses its rig again in
## the owner's art. A skirmish has no mission, so no grey art and the same page
## (`test_page_classes.gd` pins it).

const RULES: String = "res://data/rules.tres"
const LOOK: String = "res://data/team_look.tres"
const FACET: String = "res://data/factions/renew.tres"
const IRONWARD: String = "res://data/factions/fossil.tres"
const RIG: String = "res://data/units/light_tank.tres"  ## Ironward art (fossil).
const FACET_HQ: String = "res://data/units/renew_hq.tres"
const SKIRMISH: String = "res://data/scenarios/skirmish_kestrel_flats.tres"


func after_test() -> void:
	CommandQueue.clear()


func test_the_neutral_triad_is_data_and_grey() -> void:
	var look: TeamLookDef = load(LOOK) as TeamLookDef
	assert_array(Array(look.neutral_triad)).is_equal(["#C9CDD1", "#9AA0A6", "#6B7178"])
	for colour: String in look.neutral_triad:
		var grey: Color = Color(colour)
		(
			assert_float(maxf(grey.r, maxf(grey.g, grey.b)) - minf(grey.r, minf(grey.g, grey.b)))
			. is_less(0.06)
		)


func test_a_missions_neutral_vehicle_draws_with_its_factions_grey_art() -> void:
	var sort: WorldSort = _sort()
	var scenario: ScenarioDef = _facet_mission()
	var atlas: IsoAtlas = sort.bake(scenario)
	var sheet: IsoSheetDef = sort.sheet(&"light_tank")
	assert_int(sort.art_count()).is_equal(2)  # Owners only: the grey art is no owner's.
	assert_int(sort.slot_of(9)).is_equal(1)  # An owner past the ends: the last owner, not grey.
	var grey: IsoPlayerArt = WorldSort.neutral_arts([&"fossil"])[0]
	var fossil: FactionDef = load(IRONWARD) as FactionDef
	assert_array(Array(grey.key)).is_equal(Array(fossil.key_triad))
	assert_array(Array(grey.triad)).is_equal(Array((load(LOOK) as TeamLookDef).neutral_triad))
	assert_str(String(grey.faction)).is_not_equal("fossil")  # It bakes the neutral types only.
	for dir: int in sheet.directions(&"hull"):
		var neutral: int = sort.base_of(sheet, &"hull", dir, 0)
		assert_int(neutral).is_equal(atlas.base(&"light_tank", &"hull", dir, 2))
		assert_int(neutral).is_not_equal(-1)
		assert_int(sort.base_of(sheet, &"hull", dir, 1)).is_equal(
			atlas.base(&"light_tank", &"hull", dir, 0)
		)
		assert_int(sort.base_of(sheet, &"hull", dir, 1)).is_not_equal(neutral)
	# The grey art holds the neutral types and no other Ironward sheet.
	assert_int(atlas.base(&"heavy_tank", &"hull", 0, 2)).is_equal(-1)


func test_a_claimed_vehicle_is_dressed_again_in_the_owners_art() -> void:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = _facet_mission()
	runner.start()
	var layer: UnitLayer = auto_free(UnitLayer.new())
	layer.runner = runner
	add_child(layer)
	layer.set_process(false)
	layer.sync_rows()
	var snap: MatchSnapshot = runner.snapshot
	var row: int = snap.owner.find(0)
	assert_int(row).is_greater_equal(0)
	var sheet: IsoSheetDef = layer.world_sort.sheet(&"light_tank")
	assert_that(_hull_region(layer, row)).is_equal(_region(layer, sheet, 0, UnitLayer.D_EAST))
	# Turned away from d06 (a new rig's frame) before the claim, so the claim must keep the turn.
	layer._heading[row] = PI / 2.0
	layer._aim[row] = PI / 2.0
	layer._show_hull(row, 0)
	var dir: int = UnitLayer.frame_of(PI / 2.0, sheet.counts[UnitLayer.HULL])
	assert_int(dir).is_not_equal(UnitLayer.D_EAST)
	assert_that(_hull_region(layer, row)).is_equal(_region(layer, sheet, 0, dir))
	var made: int = layer.rigs_made()
	snap.owner[row] = 1  # The CLAIM: the same id, the seat's now (`Mission.CLAIMED`).
	snap.rows_version += 1
	layer.sync_rows()
	assert_that(_hull_region(layer, row)).is_equal(_region(layer, sheet, 1, dir))
	assert_that(_hull_region(layer, row)).is_not_equal(_region(layer, sheet, 0, dir))
	assert_float(layer.heading(row)).is_equal(PI / 2.0)
	assert_int(layer.rigs_made()).is_equal(made)  # The rig came back out of the pool.


func test_a_skirmish_has_no_grey_art() -> void:
	var scenario: ScenarioDef = load(SKIRMISH) as ScenarioDef
	var sheets: Array[IsoSheetDef] = IsoAtlas.load_sheets()
	assert_array(WorldSort.neutral_factions(scenario, sheets)).is_empty()
	var sort: WorldSort = _sort()
	sort.bake(scenario)
	assert_int(sort.art_count()).is_equal(2)
	assert_str(sort._cache_key()).not_contains("neutral_")


# --- Helpers ---


## A Facet mission (Facet player 1 and the seat, Ironward player 2) with a neutral Ironward-art
## light tank.
func _facet_mission() -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(16, 16)
	scenario.rules = load(RULES)
	scenario.local_player = 1
	scenario.factions.assign([null, load(FACET) as FactionDef, load(IRONWARD) as FactionDef])
	scenario.mission = MissionRulesDef.new()
	scenario.spawns.assign([_spawn(1, FACET_HQ, Vector2i(3, 3)), _spawn(0, RIG, Vector2i(8, 8))])
	return scenario


func _spawn(owner: int, path: String, tile: Vector2i) -> SpawnDef:
	var spawn: SpawnDef = SpawnDef.new()
	spawn.owner = owner
	spawn.unit = load(path) as UnitDef
	spawn.count = 1
	spawn.origin_tile = tile
	return spawn


func _sort() -> WorldSort:
	var sort: WorldSort = auto_free(WorldSort.new())
	add_child(sort)
	return sort


## The hull sprite's region of row `row`'s rig.
func _hull_region(layer: UnitLayer, row: int) -> Rect2:
	var rig: UnitRig = layer.rig(row) as UnitRig
	return rig.sprites[UnitLayer.HULL].region_rect


## The region the hull of `sheet` shows at frame `dir` for `owner`.
func _region(layer: UnitLayer, sheet: IsoSheetDef, owner: int, dir: int) -> Rect2:
	var base: int = layer.world_sort.base_of(sheet, &"hull", dir, owner)
	return Rect2(layer.world_sort.atlas.frame_region(base, 0))


func test_a_neutral_markers_stand_in_colour_is_the_grey_and_an_owners_is_its_own() -> void:
	var sort: WorldSort = _sort()
	sort.bake(_facet_mission())
	assert_that(sort.mid_colour(0)).is_equal(Color((load(LOOK) as TeamLookDef).neutral_triad[1]))
	assert_that(sort.mid_colour(1)).is_equal(Color(sort.art_of(1).triad[1]))
	assert_that(sort.mid_colour(0)).is_not_equal(sort.mid_colour(1))
