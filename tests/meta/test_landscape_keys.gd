extends GdUnitTestSuite
## The catalog's three ids are the landscape types (ADR 0055 section 13, plan P695b) and stay the
## keys of the trophies, the career stats, the rank unlocks and the summary: no save migration.

const IDS: Array[StringName] = [&"kestrel_flats", &"map_2", &"map_3"]
const NAMES: Array[String] = ["Open Plains", "River Valley", "High Ground"]


func before_test() -> void:
	GeneratedMatch.skirmish_enabled = true  # The app default since P698; a test may turn it off.


func after_test() -> void:
	GeneratedMatch.skirmish_enabled = true


func _catalog() -> MapCatalog:
	return load(MapCatalog.DEFAULT_PATH) as MapCatalog


func test_the_catalog_ids_are_the_landscape_types() -> void:
	var catalog: MapCatalog = _catalog()
	assert_array(catalog.map_ids()).is_equal(IDS)
	for index: int in IDS.size():
		# Since P698 the catalog shows the landscape names, the presets' titles.
		var preset: MapGenPresetDef = GeneratedMatch.preset_of(IDS[index])
		assert_object(preset).is_not_null()
		assert_str(preset.title).is_equal(NAMES[index])
		assert_str(catalog.title(IDS[index])).is_equal(NAMES[index])
		assert_str(String(preset.id)).is_equal(String(IDS[index]))
		var spec: MapSpec = GeneratedMatch.default_spec(IDS[index], 7)
		assert_int(spec.size).is_equal(56)
		assert_bool(preset.sizes.has(spec.size)).is_true()
		assert_bool(GeneratedMatch.problems(spec).is_empty()).is_true()
		# Every side pairing is still a template file.
		assert_str(catalog.scenario_path(IDS[index], &"fossil", &"renew")).is_not_empty()


func test_the_trophy_grid_uses_the_same_three_ids() -> void:
	var by_map: Array[StringName] = []
	for trophy: TrophyDef in TrophyCatalog.load_default().trophies:
		if trophy.kind != TrophyDef.Kind.WIN_GRID or trophy.map_ids.is_empty():
			continue
		by_map.append(trophy.id)
		assert_array(trophy.map_ids).is_equal(IDS)
	assert_array(by_map).is_equal([&"flats_fords_crags", &"no_easy_ground"])


func test_the_rank_unlocks_use_the_same_ids() -> void:
	var def: ProgressionDef = load("res://data/meta/progression.tres") as ProgressionDef
	var unlocked: Dictionary[StringName, int] = {}
	for row: Dictionary in def.unlocks:
		if row[&"kind"] == &"map":
			unlocked[row[&"id"] as StringName] = int(row[&"rank"])
	assert_dict(unlocked).is_equal({&"map_2": 2, &"map_3": 4})
	for id: StringName in unlocked:
		assert_array(IDS).contains([id])


func test_a_win_on_a_landscape_counts_under_the_catalog_id_not_the_code() -> void:
	var spec: MapSpec = GeneratedMatch.default_spec(&"map_2", 31)
	var code: String = MapCode.encode(spec)
	var summary: MatchSummary = MatchSummary.new()
	summary.outcome = MatchSummary.OUTCOME_WIN
	summary.map_id = &"map_2"
	summary.level = &"hard"
	summary.ticks = 3000
	var stats: CareerStats = CareerStats.new()
	stats.record(summary, func(_text: String) -> void: pass)
	assert_array(stats.wins_grid.keys()).is_equal(["map_2"])
	assert_int(stats.wins_on(&"map_2", &"hard")).is_equal(1)
	assert_str(String(summary.map_id)).is_not_equal(code)
	# The setup a menu start builds keeps the catalog id beside the spec.
	var setup: MatchSetup = MatchSetup.new()
	setup.map_id = &"map_2"
	setup.map_spec = spec
	assert_str(String(MatchSetup.from_dict(_with_scenario(setup)).map_id)).is_equal("map_2")


func _with_scenario(setup: MatchSetup) -> Dictionary:
	setup.scenario_path = _catalog().scenario_path(&"map_2", &"fossil", &"renew")
	return setup.to_dict()
