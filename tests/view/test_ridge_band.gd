extends GdUnitTestSuite
## The wall band of a ridge look (plan row P656c2b, the ridge route): `WallLayer.load_pieces` in a
## match loads the relief pieces (ramps, corner ramps, crests) only for a map with relief, so a map
## without relief keeps the band's room for its own pieces; a relief map's band is what it was; and
## Curlew Crags' band (its ridge pieces and props) stays within its budget.

const Rig: GDScript = preload("res://tests/view/support/ground_rig.gd")
const RELIEF_MAP: String = "res://data/maps/walls_sandbox.tres"
const CRAGS_MAP: String = "res://data/maps/curlew_crags.tres"
const CRAGS_KIT: String = "res://assets/art/terrain/looks/crags/kit.tres"
## The budget for the Crags band (of `IsoAtlas.WALL_BAND_ROWS_MAX`, 640), raised for round 3.
const CRAGS_BAND_MAX: int = 580
## Round 3's band, pinned so a new piece that changes it is a decision, not a surprise.
const CRAGS_BAND_ROWS: int = 464


func after_test() -> void:
	CommandQueue.clear()


## A wall layer in a match on `map`, its runner set but not in the tree.
func _layer_on(map: String) -> WallLayer:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = load(map)
	scenario.rules = load(Rig.RULES)
	var layer: WallLayer = auto_free(WallLayer.new())
	layer.runner = auto_free(Rig.runner(scenario))
	layer.walls_enabled = true
	layer._walls_base = true
	return layer


func _band_rows(pieces: Dictionary[StringName, Image]) -> int:
	return IsoAtlas.band_rows(IsoAtlas.wall_band(pieces))


func test_a_relief_maps_band_is_what_it_was() -> void:
	var map: MapDef = load(RELIEF_MAP) as MapDef
	assert_bool(map.relief).is_true()
	var look: StringName = map.ground_look
	var in_match: Dictionary[StringName, Image] = _layer_on(RELIEF_MAP).load_pieces(look)
	var before: Dictionary[StringName, Image] = (
		(auto_free(WallLayer.new()) as WallLayer).load_pieces(look)
	)
	assert_array(in_match.keys()).contains_exactly_in_any_order(before.keys())
	assert_int(_band_rows(in_match)).is_equal(_band_rows(before))


func test_a_map_without_relief_loads_no_relief_piece() -> void:
	var map: MapDef = load(CRAGS_MAP) as MapDef
	assert_bool(map.relief).is_false()
	var pieces: Dictionary[StringName, Image] = _layer_on(CRAGS_MAP).load_pieces(map.ground_look)
	assert_bool(pieces.is_empty()).is_false()
	var kit: TerrainKitDef = load(CRAGS_KIT) as TerrainKitDef
	for key: StringName in WallKit.relief_keys(kit):
		assert_bool(pieces.has(key)).override_failure_message(key).is_false()


func test_the_crags_band_stays_within_its_budget() -> void:
	var map: MapDef = load(CRAGS_MAP) as MapDef
	var pieces: Dictionary[StringName, Image] = _layer_on(CRAGS_MAP).load_pieces(map.ground_look)
	var rows: int = _band_rows(pieces)
	print(
		(
			"crags wall band: %d rows of %d, %d pieces"
			% [rows, IsoAtlas.WALL_BAND_ROWS_MAX, pieces.size()]
		)
	)
	assert_int(rows).is_less_equal(CRAGS_BAND_MAX)
	assert_int(rows).is_equal(CRAGS_BAND_ROWS)


## ADR 0053 §7 (P656c2b): a ridge look never loads the relief pieces, so no relief map may use one
## (its band would be 702 rows with them, over the cap); and even without a runner (the relief
## assumption) a ridge look's band is its own raised rock and props.
func test_no_relief_map_uses_a_ridge_look() -> void:
	var checked: int = 0
	for file: String in DirAccess.get_files_at("res://data/maps"):
		if not file.ends_with(".tres"):
			continue
		var map: MapDef = load("res://data/maps/" + file) as MapDef
		if map == null or not map.relief:
			continue
		checked += 1
		var kit: TerrainKitDef = (auto_free(WallLayer.new()) as WallLayer).kit_for(map.ground_look)
		assert_bool(kit.raised_walls).override_failure_message(file).is_false()
	assert_int(checked).is_greater(0)
	var crags: MapDef = load(CRAGS_MAP) as MapDef
	var outside: Dictionary[StringName, Image] = (
		(auto_free(WallLayer.new()) as WallLayer).load_pieces(crags.ground_look)
	)
	assert_int(_band_rows(outside)).is_equal(CRAGS_BAND_ROWS)
