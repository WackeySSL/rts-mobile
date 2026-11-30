extends GdUnitTestSuite
## The mission map freezer (plan row P713, tools/missions/MapFreeze.gd): a map code frozen into a
## `MapDef` is the map the skirmish screen makes from the same code, it survives a save and a load
## unchanged, the frozen map validates, and a refused code freezes nothing.

const MapFreeze: GDScript = preload("res://tools/missions/MapFreeze.gd")
const TEMPLATE: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const OUT: String = "user://test_map_freeze.tres"


func after_test() -> void:
	if FileAccess.file_exists(OUT):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT))


func _same(a: MapDef, b: MapDef) -> void:
	assert_array(Array(a.rows)).is_equal(Array(b.rows))
	assert_array(Array(a.heights)).is_equal(Array(b.heights))
	assert_array(Array(a.field_kinds)).is_equal(Array(b.field_kinds))
	assert_int(a.symmetry).is_equal(b.symmetry)
	assert_bool(a.relief).is_equal(b.relief)


func test_a_frozen_map_is_the_generated_one_and_survives_a_save_and_a_load() -> void:
	var frozen: MapDef = MapFreeze.freeze(&"kestrel_flats", 1234, 48)
	assert_object(frozen).is_not_null()
	var spec: MapSpec = MapGen.spec_for(1234, &"kestrel_flats", 48)
	var played: ScenarioDef = GeneratedMatch.scenario_for(load(TEMPLATE) as ScenarioDef, spec)
	_same(frozen, played.map)
	assert_int(frozen.rows.size()).is_equal(48)
	assert_int(MapFreeze.save(frozen, OUT)).is_equal(OK)
	var loaded: MapDef = ResourceLoader.load(OUT, "", ResourceLoader.CACHE_MODE_IGNORE) as MapDef
	_same(loaded, frozen)
	assert_array(loaded.validate(load(MapFreeze.RULES_PATH) as RulesDef)).is_empty()


func test_a_refused_map_code_freezes_nothing() -> void:
	assert_object(MapFreeze.freeze(&"kestrel_flats", 1234, 50)).is_null()  # Not a preset size.
	assert_object(MapFreeze.freeze(&"no_such_land", 1234, 48)).is_null()
