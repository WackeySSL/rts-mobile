extends GdUnitTestSuite
## The `--map` flag of the smoke run (P554), without playing a match: which scenario files a kind
## picks on Heron Fords (map_2) and Curlew Crags (map_3), the rotation of `all`, and the map of a
## scenario file. A new suite, because test_smoke_run.gd holds gdlint's 20 public methods. P696:
## `--landscape` and `--size`, a generated map from the match seed.

const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const RunSmoke: GDScript = preload("res://tests/smoke/run_sim_smoke.gd")
const Summary: GDScript = preload("res://tests/smoke/balance_summary.gd")


## The same four kinds on each map; every file exists and belongs to its map.
func test_the_map_picks_the_scenario_files_of_that_map() -> void:
	var stems: Dictionary[String, String] = {
		"heron": "skirmish_heron_fords",
		"curlew": "skirmish_curlew_crags",
	}
	for map: String in stems:
		var stem: String = "res://data/scenarios/%s" % stems[map]
		assert_str(Smoke.scenario_path("cross", 1, map)).is_equal(stem + ".tres")
		assert_str(Smoke.scenario_path("cross", 2, map)).is_equal(stem + "_mirrored.tres")
		assert_str(Smoke.scenario_path("derrick", 2, map)).is_equal(stem + ".tres")
		assert_str(Smoke.scenario_path("lumen", 1, map)).is_equal(stem + "_mirrored.tres")
		assert_str(Smoke.scenario_path("fossil-mirror", 1, map)).is_equal(
			stem + "_fossil_mirror.tres"
		)
		assert_str(Smoke.scenario_path("renew-mirror", 1, map)).is_equal(
			stem + "_renew_mirror.tres"
		)
		for kind: String in Smoke.KINDS:
			var path: String = Smoke.scenario_path(kind, 1, map)
			assert_bool(ResourceLoader.exists(path)).is_true()
			assert_str(Smoke.map_of_path(path)).is_equal(map)


## The default map is Kestrel Flats; `all` plays six seeds as three maps from both seats.
func test_the_default_map_is_kestrel_and_all_rotates_by_seed() -> void:
	assert_str(Smoke.scenario_path("cross", 1)).is_equal(Smoke.FLATS)
	assert_str(Smoke.scenario_path("cross", 1, "kestrel")).is_equal(Smoke.FLATS)
	assert_str(Smoke.map_of_path(Smoke.FLATS_MIRRORED)).is_equal("kestrel")
	assert_str(Smoke.map_of_path("res://data/scenarios/perf_ai.tres")).is_empty()
	var seen: Dictionary[String, bool] = {}
	var maps: Dictionary[String, bool] = {}
	for match_seed: int in range(1, 7):
		var path: String = Smoke.scenario_path("cross", match_seed, "all")
		seen[path] = true
		maps[Smoke.map_of_path(path)] = true
		assert_bool(ResourceLoader.exists(path)).is_true()
	assert_int(seen.size()).is_equal(6)
	assert_array(maps.keys()).contains_exactly_in_any_order(["kestrel", "heron", "curlew"])
	# The rotation itself: the map of seed n is MAPS[n mod 3], so a changed formula breaks this.
	assert_str(Smoke.map_of_seed("all", 1)).is_equal("heron")
	assert_str(Smoke.map_of_seed("all", 2)).is_equal("curlew")
	assert_str(Smoke.map_of_seed("all", 3)).is_equal("kestrel")
	assert_str(Smoke.map_of_seed("all", 4)).is_equal("heron")
	assert_str(Smoke.map_of_seed("all", 1002)).is_equal("kestrel")
	assert_str(Smoke.map_of_seed("curlew", 1)).is_equal("curlew")
	assert_array(Smoke.MAP_CHOICES).is_equal(["kestrel", "heron", "curlew", "all"])


## P696: `--landscape` names the generated types by `--map`'s ids; seeds 2k-1 and 2k share map k,
## and `all` rotates by the map seed, so both seats of a map play one type.
func test_the_landscape_names_the_types_and_pairs_the_seeds() -> void:
	assert_str(Smoke.landscape_type("kestrel", 1)).is_equal("kestrel_flats")
	assert_str(Smoke.landscape_type("heron", 5)).is_equal("map_2")
	assert_str(Smoke.landscape_type("curlew", 8)).is_equal("map_3")
	assert_int(Smoke.map_seed_of(1)).is_equal(1)
	assert_int(Smoke.map_seed_of(2)).is_equal(1)
	assert_int(Smoke.map_seed_of(3)).is_equal(2)
	assert_int(Smoke.map_seed_of(20)).is_equal(10)
	var types: Dictionary[String, bool] = {}
	for pair: int in range(1, 4):
		var odd: String = Smoke.landscape_type("all", 2 * pair - 1)
		assert_str(Smoke.landscape_type("all", 2 * pair)).is_equal(odd)
		types[odd] = true
	assert_int(types.size()).is_equal(3)
	assert_array(Smoke.LANDSCAPE_TYPES.keys()).is_equal(Smoke.MAPS)


## `--map` and `--landscape` never combine, `--size` needs a landscape and must be a preset's size.
func test_the_landscape_flags_refuse_a_bad_combination() -> void:
	assert_str(RunSmoke._landscape_problem(true, "kestrel", 0)).contains("cannot be combined")
	assert_str(RunSmoke._landscape_problem(false, "", 56)).contains("needs --landscape")
	assert_str(RunSmoke._landscape_problem(false, "all", 50)).contains("not a size")
	assert_str(RunSmoke._landscape_problem(false, "all", 0)).is_empty()
	assert_str(RunSmoke._landscape_problem(false, "heron", 64)).is_empty()
	assert_str(RunSmoke._landscape_problem(true, "", 0)).is_empty()


## A landscape match plays the generated map of its spec on the kind's Kestrel template, the two
## seeds of one map from both seats; the report names the landscape and size and no map, a fixed
## map's report is as before, and shards of two sizes never merge.
func test_a_landscape_match_plays_one_generated_map_from_both_seats() -> void:
	var records: Array[Dictionary] = []
	var drops: Dictionary[int, int] = {}
	for match_seed: int in [1, 2]:
		var record: Dictionary = Smoke.play(
			match_seed,
			15,
			Smoke.KIND_CROSS,
			Smoke.DEFAULT_LEVELS,
			drops,
			Smoke.MAP_KESTREL,
			"heron",
			48
		)
		assert_dict(record["map_spec"]).is_equal({"type": "map_2", "map_seed": 1, "size": 48})
		records.append(record)
	assert_str(records[0]["scenario"]).is_equal(Smoke.FLATS)
	assert_str(records[1]["scenario"]).is_equal(Smoke.FLATS_MIRRORED)
	assert_str(records[0]["players"][0]["faction"]).is_equal(records[1]["players"][1]["faction"])
	var report: Dictionary = Smoke.report(
		records, 2, 15, 1, Smoke.DEFAULT_LEVELS, Smoke.KIND_CROSS, Smoke.MAP_KESTREL, "heron", 48
	)
	assert_str(report["map"]).is_empty()
	assert_str(report["landscape"]).is_equal("heron")
	assert_int(report["size"]).is_equal(48)
	var none: Array[Dictionary] = []
	var fixed: Dictionary = Smoke.report(none, 0)
	assert_bool(fixed.has("landscape") or fixed.has("size")).is_false()
	assert_str(fixed["map"]).is_equal(Smoke.MAP_KESTREL)
	var other: Dictionary = report.duplicate()
	other["size"] = 56
	var names: Array[String] = ["a", "b"]
	var differ: Array[Dictionary] = [report, other]
	var same: Array[Dictionary] = [report, report.duplicate()]
	assert_str(Summary._refusal(differ, names)).contains("'size'")
	assert_str(Summary._refusal(same, names)).is_empty()
