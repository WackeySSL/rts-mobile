extends GdUnitTestSuite
## The match behind scripts/run-sim-smoke.sh (plan row P186, ADR 0031 sections 1 to 3): full
## AI-vs-AI matches on the scenario kinds, the cap and its "timeout", AUTO with the implementation
## recorded, the counting from events and `flow_full_ticks`, and the report of schema 2. Pinned
## here: a seed played twice gives the same record, report text and checkpoint at every 15th tick;
## the counting changes no state hash; the report keeps every schema 1 key (the top-level
## `scenario` moved into each match) and holds only ints; a dropped Command fails the run and a
## timeout does not. The shell script's flags and exit codes are in `test_run_sim_smoke_script.gd`.
##
## The matches are short (`TICKS` below): the opponent AI of Phase 4 is built slot by slot, so what
## a long match holds is the balance run's business (GitHub Actions); this suite pins the harness.

const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const Impls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const SmokeCount: GDScript = preload("res://tests/smoke/smoke_count.gd")
const TICKS: int = 900
## 900 ticks hold 60 checkpoints: one every 15th tick from tick 15.
const CHECKPOINTS: int = 60
const REPORT_KEYS: Array[String] = [
	"commit",
	"impl",
	"levels",
	"map",
	"matches",
	"matches_requested",
	"scenarios",
	"schema",
	"seed_start",
	"status",
	"ticks_per_match",
]
## The keys of a schema 1 report that schema 2 keeps with their meaning (`scenario` moved).
const SCHEMA_1_REPORT_KEYS: Array[String] = [
	"matches", "matches_requested", "schema", "status", "ticks_per_match"
]
const MATCH_KEYS: Array[String] = [
	"dropped_commands",
	"end",
	"flow_full_keys",
	"flow_full_ticks",
	"match_end_tick",
	"players",
	"scenario",
	"seed",
	"spawn_refused",
	"state_hash",
	"ticks",
	"winner",
]
const SCHEMA_1_MATCH_KEYS: Array[String] = [
	"dropped_commands",
	"match_end_tick",
	"players",
	"seed",
	"spawn_refused",
	"state_hash",
	"ticks",
	"winner",
]
const PLAYER_KEYS: Array[String] = [
	"ai",
	"blackout_building_ticks",
	"buildings",
	"built",
	"closeout",
	"commands",
	"credits",
	"crushes",
	"defeated_tick",
	"dusk_fires_radar_chosen",
	"dusk_fires_radar_coverable",
	"dusk_fires_radar_known",
	"end_value",
	"faction",
	"free",
	"harvested",
	"healed",
	"kills",
	"kills_by_layer",
	"level",
	"lost",
	"lost_buildings",
	"lost_units",
	"mine_kills",
	"player",
	"produced",
	"radar_dark_ticks",
	"refinery_ticks",
	"research",
	"retreats",
	"reveals",
	"scouts",
	"seat",
	"sight_cells_lost",
	"sight_cut_building_ticks",
	"spent",
	"strike_damage_enemy",
	"strike_damage_own",
	"strike_fires_blackout",
	"strike_fires_rupture",
	"strike_kills_buildings",
	"strike_kills_own",
	"strike_kills_units",
	"strikes",
	"structures",
	"think_work_max",
	"units",
	"waves",
]
const SCHEMA_1_PLAYER_KEYS: Array[String] = [
	"ai",
	"buildings",
	"built",
	"credits",
	"defeated_tick",
	"harvested",
	"lost_buildings",
	"lost_units",
	"player",
	"units",
]
const NORMAL: Array[String] = ["normal", "normal"]
const DUMMIES: Array[String] = ["dummy", "dummy"]

## Seed 1 as the harness plays it: Normal against Normal, `cross`, 900 ticks, twice, with the loops.
var _records: Array[Dictionary] = []
var _loops: Array[MatchLoop] = []
## Seed 1 with the dummies, with the counter (the record) and without it (the hash).
var _dummy_record: Dictionary = {}
var _uncounted_hash: String = ""


func before() -> void:
	for _again: int in 2:
		var setup: Dictionary = Smoke.start(1, "cross", NORMAL)
		var world: World = setup["world"]
		var controllers: Array[AiController] = setup["controllers"]
		Smoke.run(world, setup["loop"], controllers, TICKS, setup["counter"])
		_records.append(
			Smoke.record_of(world, 1, setup["path"], setup["seats"], controllers, setup["counter"])
		)
		_loops.append(setup["loop"])
	var path: String = Smoke.scenario_path("cross", 1)
	_dummy_record = Smoke.play(1, TICKS, "cross", DUMMIES)
	var bare: World = Smoke.world_of(1, path)
	Smoke.attach_impl(bare)
	Smoke.run(bare, Smoke.loop_of(bare, 1, path), Smoke.controllers_of(1, path, DUMMIES), TICKS)
	_uncounted_hash = World.hash_hex(bare.state_hash())


func test_a_seed_played_twice_gives_the_same_record_report_and_checkpoints() -> void:
	assert_str(JSON.stringify(_records[1])).is_equal(JSON.stringify(_records[0]))
	var again: Array[Dictionary] = [_records[1]]
	var first_run: Array[Dictionary] = [_records[0]]
	assert_str(Smoke.report_text(Smoke.report(again, 1, TICKS))).is_equal(
		Smoke.report_text(Smoke.report(first_run, 1, TICKS))
	)
	var first: Replay = _loops[0].replay
	var second: Replay = _loops[1].replay
	assert_int(first.checkpoint_ticks.size()).is_equal(CHECKPOINTS)
	assert_array(Array(first.checkpoint_ticks)).is_equal(Array(second.checkpoint_ticks))
	assert_array(Array(first.checkpoint_hashes)).is_equal(Array(second.checkpoint_hashes))


func test_the_scenario_kinds_and_the_cross_alternation() -> void:
	for match_seed: int in [1, 3, 99]:
		assert_str(Smoke.scenario_path("cross", match_seed)).is_equal(Smoke.FLATS)
	for match_seed: int in [2, 4, 100]:
		assert_str(Smoke.scenario_path("cross", match_seed)).is_equal(Smoke.FLATS_MIRRORED)
	# The other kinds ignore the seed.
	for match_seed: int in [1, 2]:
		assert_str(Smoke.scenario_path("derrick", match_seed)).is_equal(Smoke.FLATS)
		assert_str(Smoke.scenario_path("lumen", match_seed)).is_equal(Smoke.FLATS_MIRRORED)
		assert_str(Smoke.scenario_path("fossil-mirror", match_seed)).is_equal(Smoke.FOSSIL_MIRROR)
		assert_str(Smoke.scenario_path("renew-mirror", match_seed)).is_equal(Smoke.RENEW_MIRROR)
	for kind: String in Smoke.KINDS:
		assert_bool(ResourceLoader.exists(Smoke.scenario_path(kind, 1))).is_true()
	# Each faction holds each seat in half of the cross matches; player 1 is always the top seat.
	var factions: Dictionary[String, int] = {}
	for match_seed: int in [1, 2, 3, 4]:
		var seats: Array[Dictionary] = Smoke.seats_of(
			Smoke.scenario_path("cross", match_seed), NORMAL
		)
		assert_array([seats[0]["seat"], seats[1]["seat"]]).is_equal(["top", "bottom"])
		factions[seats[0]["faction"]] = int(factions.get(seats[0]["faction"], 0)) + 1
	assert_array([factions["fossil"], factions["renew"]]).is_equal([2, 2])


func test_the_seats_name_faction_ai_and_level() -> void:
	var cases: Dictionary[String, Array] = {
		"derrick": [["fossil", "opponent_fossil"], ["renew", "opponent_renew"]],
		"lumen": [["renew", "opponent_renew"], ["fossil", "opponent_fossil"]],
		"fossil-mirror": [["fossil", "opponent_fossil"], ["fossil", "opponent_fossil"]],
		"renew-mirror": [["renew", "opponent_renew"], ["renew", "opponent_renew"]],
	}
	for kind: String in cases:
		var seats: Array[Dictionary] = Smoke.seats_of(Smoke.scenario_path(kind, 1), NORMAL)
		for index: int in 2:
			assert_array([seats[index]["faction"], seats[index]["ai"]]).is_equal(cases[kind][index])
			assert_array([seats[index]["player"], seats[index]["level"]]).is_equal(
				[index + 1, "normal"]
			)
	var dummies: Array[Dictionary] = Smoke.seats_of(Smoke.FLATS, DUMMIES)
	assert_array([dummies[0]["ai"], dummies[1]["ai"]]).is_equal(["dummy_fossil", "dummy_renew"])


func test_each_controller_is_built_as_match_runner_builds_it() -> void:
	for match_seed: int in [1, 2]:
		var path: String = Smoke.scenario_path("cross", match_seed)
		var controllers: Array[AiController] = Smoke.controllers_of(match_seed, path, NORMAL)
		assert_int(controllers.size()).is_equal(2)
		for index: int in controllers.size():
			var player: int = index + 1
			var controller: AiController = controllers[index]
			assert_str((controller.get_script() as Script).get_global_name()).is_equal("OpponentAi")
			assert_int(controller.player_id).is_equal(player)
			# The stream of the player and the match seed, never the sim's and never another seed's.
			var stream: DetRandom = DetRandom.create(match_seed, DetRandom.STREAM_AI_BASE + player)
			assert_array(Array(controller.rng.state())).is_equal(Array(stream.state()))
		# One seed gives two players two streams and two think rhythms.
		assert_array(Array(controllers[1].rng.state())).is_not_equal(
			Array(controllers[0].rng.state())
		)
		assert_int(controllers[1].think_offset).is_not_equal(controllers[0].think_offset)
	var one: Array[AiController] = Smoke.controllers_of(1, Smoke.FLATS, NORMAL)
	var two: Array[AiController] = Smoke.controllers_of(2, Smoke.FLATS, NORMAL)
	assert_array(Array(two[0].rng.state())).is_not_equal(Array(one[0].rng.state()))


func test_a_level_picks_the_difficulty_and_dummy_picks_the_dummy() -> void:
	var easy_hard: Array[String] = ["easy", "hard"]
	var hard_easy: Array[String] = ["hard", "easy"]
	var easy: OpponentAi = Smoke.controllers_of(1, Smoke.FLATS, easy_hard)[0] as OpponentAi
	var hard: OpponentAi = Smoke.controllers_of(1, Smoke.FLATS, hard_easy)[0] as OpponentAi
	assert_object(easy).is_not_null()
	assert_str(String(easy.level_id)).is_equal("easy")
	assert_str(String(hard.level_id)).is_equal("hard")
	assert_int(easy.tier).is_not_equal(hard.tier)
	var dummy_normal: Array[String] = ["dummy", "normal"]
	var mixed: Array[AiController] = Smoke.controllers_of(1, Smoke.FLATS, dummy_normal)
	assert_str((mixed[0].get_script() as Script).get_global_name()).is_equal("DummyAi")
	assert_str((mixed[1].get_script() as Script).get_global_name()).is_equal("OpponentAi")
	assert_str(Smoke.def_path("renew", "dummy")).is_equal("res://data/ai/dummy_renew.tres")
	assert_str(Smoke.def_path("renew", "hard")).is_equal("res://data/ai/opponent_renew.tres")


func test_the_cap_ends_a_running_match_as_a_timeout() -> void:
	var record: Dictionary = Smoke.play(2, 45, "derrick", NORMAL)
	(
		assert_array([record["ticks"], record["match_end_tick"], record["winner"], record["end"]])
		. is_equal([45, 0, 0, "timeout"])
	)
	assert_str(record["scenario"]).is_equal(Smoke.FLATS)
	for kind: String in Smoke.KINDS:
		var other: Dictionary = Smoke.play(1, 15, kind, NORMAL)
		assert_str(other["scenario"]).is_equal(Smoke.scenario_path(kind, 1))
		assert_int(other["ticks"]).is_equal(15)
	# A timeout is no failure.
	var records: Array[Dictionary] = [record]
	assert_array(Array(Smoke.failures(records))).is_empty()
	assert_str(Smoke.summary(records, 45, "gdscript", Smoke.failures(records))).is_equal(
		(
			"run-sim-smoke: OK, 1 matches of at most 45 ticks, impl gdscript, 1 timeouts, "
			+ "stale drops within the bound"
		)
	)


func test_a_match_that_ends_is_a_victory_or_a_draw() -> void:
	var setup: Dictionary = Smoke.start(1, "derrick", NORMAL)
	var world: World = setup["world"]
	for row: int in world.unit_count():
		if world.owner[row] == 2 and world.type_foot_w[world.type_index[row]] > 0:
			world.hp[row] = 0
	var controllers: Array[AiController] = setup["controllers"]
	Smoke.run(world, setup["loop"], controllers, 100, setup["counter"])
	assert_int(world.match_end_tick).is_greater(0)
	assert_int(world.tick).is_equal(world.match_end_tick)
	assert_int(world.winner).is_equal(1)
	var record: Dictionary = Smoke.record_of(
		world, 1, setup["path"], setup["seats"], controllers, setup["counter"]
	)
	(
		assert_array([record["ticks"], record["match_end_tick"], record["winner"], record["end"]])
		. is_equal([world.tick, world.match_end_tick, 1, "victory"])
	)
	assert_int(record["players"][1]["defeated_tick"]).is_greater(0)
	assert_bool(Smoke.line(record, 1, 1).contains("victory, winner 1, hash")).is_true()
	# The losses of the dead buildings were counted from the events.
	(
		assert_int(
			record["players"][1]["lost"].values().reduce(
				func(a: int, b: int) -> int: return a + b, 0
			)
		)
		. is_greater(0)
	)
	# An end with no winner is a draw.
	world.winner = 0
	assert_str(Smoke.end_of(world)).is_equal("draw")
	world.match_end_tick = 0
	assert_str(Smoke.end_of(world)).is_equal("timeout")


func test_auto_picks_native_when_the_library_loads_and_records_it() -> void:
	var native: bool = ClassDB.class_exists(&"SimKernels")
	assert_str(Smoke.impl_name()).is_equal("native" if native else "gdscript")
	assert_array(Smoke.impl_problems()).is_empty()
	var world: World = Smoke.world_of(1, Smoke.FLATS)
	assert_array(Smoke.attach_impl(world)).is_empty()
	assert_bool(world.kernels != null).is_equal(native)
	# The match itself runs on it: play() and the entry both go through start().
	var started: World = Smoke.start(1, "cross", NORMAL)["world"]
	assert_int(started.native_phases).is_equal(Impls.expected_mask() if native else 0)
	assert_bool(started.kernels != null).is_equal(native)
	var report: Dictionary = Smoke.report(_records, 2, TICKS)
	assert_str(report["impl"]).is_equal("native" if native else "gdscript")


func test_the_counting_changes_no_state_hash() -> void:
	assert_str(_dummy_record["state_hash"]).is_equal(_uncounted_hash)
	# The dummies build and harvest, so the counts are not trivially empty.
	var first: Dictionary = _dummy_record["players"][0]
	assert_int(first["structures"].size()).is_greater(0)
	assert_int(first["free"].size()).is_greater(0)
	assert_int(first["commands"]).is_greater(0)


func test_the_counting_reads_spawns_and_free_units_from_events() -> void:
	var world: World = Smoke.world_of(1, Smoke.FLATS)
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(world)
	# The scenario's rows are free; nothing else is counted at tick 0.
	assert_int(counter.gifts[1]["headquarters"]).is_equal(1)
	assert_int(counter.gifts[2]["renew_hq"]).is_equal(1)
	assert_array(counter.produced[1].keys()).is_empty()
	var refinery: int = world.type_ids.find(&"refinery")
	var harvester: int = world.type_ids.find(&"harvester")
	var rifle: int = world.type_ids.find(&"rifle_squad")
	var turret: int = world.type_ids.find(&"defence_turret")
	# Tick 1: a refinery is placed, its free harvester comes, a second harvester and a rifle squad
	# are produced, an unrelated building is placed.
	world.tick = 1
	world.events = _events(
		[
			_spawned(901, refinery, 1),
			_spawned(902, harvester, 1),
			_spawned(903, harvester, 1),
			_spawned(904, rifle, 1),
			_spawned(905, turret, 2),
		]
	)
	counter.after_step(world)
	assert_dict(counter.structures[1]).is_equal({"refinery": 1})
	assert_dict(counter.structures[2]).is_equal({"defence_turret": 1})
	assert_int(counter.gifts[1]["harvester"]).is_equal(1)
	assert_dict(counter.produced[1]).is_equal({"harvester": 1, "rifle_squad": 1})
	# Tick 2: a harvester alone is produced (the refinery's gift was owed in tick 1 only).
	world.tick = 2
	world.events = _events([_spawned(906, harvester, 1)])
	counter.after_step(world)
	assert_dict(counter.produced[1]).is_equal({"harvester": 2, "rifle_squad": 1})
	assert_int(counter.gifts[1]["harvester"]).is_equal(1)
	# Spent is produced times the type's cost.
	var counts: Dictionary = counter.player_counts(world, 1)
	assert_dict(counts["spent"]).is_equal(
		{"harvester": 2 * world.type_cost[harvester], "rifle_squad": world.type_cost[rifle]}
	)
	(
		assert_array(counts.keys())
		. contains_exactly_in_any_order(
			(
				[
					"produced",
					"free",
					"lost",
					"kills",
					"spent",
					"structures",
					"kills_by_layer",
					"reveals",
					"research",
					"mine_kills",
					"healed",
					"crushes",
					"refinery_ticks",
				]
				+ SmokeCount.STRIKE_KEYS
			)
		)
	)


func test_the_counting_credits_kills_to_the_last_shooter_and_the_strike() -> void:
	var world: World = Smoke.world_of(1, Smoke.FLATS)
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(world)
	var rifle: int = world.type_ids.find(&"rifle_squad")
	var tank: int = world.type_ids.find(&"light_tank")
	var turret: int = world.type_ids.find(&"defence_turret")
	var strike: int = world.type_ids.find(&"fossil_strike")
	world.tick = 1
	world.events = _events(
		[
			_spawned(11, rifle, 1),
			_spawned(12, tank, 1),
			_spawned(21, rifle, 2),
			_spawned(22, rifle, 2),
			_spawned(23, rifle, 2),
			_spawned(24, turret, 1),
			_spawned(25, strike, 1),
		]
	)
	counter.after_step(world)
	# Tick 2: the rifle (11) shoots 21, then the tank (12) shoots 21; 21 dies: the tank's kill. The
	# turret (24) shoots 22 and a shell of 11 is still in flight at 23.
	world.tick = 2
	world.events = _events(
		[
			_record(World.Event.SHOT, 11, 0, 0, 21),
			_record(World.Event.SHOT, 12, 0, 0, 21),
			_record(World.Event.SHOT, 24, 0, 0, 22),
			_record(World.Event.SHOT, 11, 0, 0, 23),
			_record(World.Event.DIED, 21, 0, 0, rifle, 2),
		]
	)
	counter.after_step(world)
	assert_dict(counter.kills[1]).is_equal({"light_tank": 1})
	assert_dict(counter.lost[2]).is_equal({"rifle_squad": 1})
	# Tick 3: 22 dies with no shot this tick: its last shooter was the turret; 23 too: the rifle's.
	world.tick = 3
	world.events = _events(
		[
			_record(World.Event.DIED, 22, 0, 0, rifle, 2),
			_record(World.Event.DIED, 23, 0, 0, rifle, 2),
		]
	)
	counter.after_step(world)
	assert_dict(counter.kills[1]).is_equal({"light_tank": 1, "defence_turret": 1, "rifle_squad": 1})
	assert_dict(counter.lost[2]).is_equal({"rifle_squad": 3})
	# A death nobody shot at is a loss and no kill; a cancelled site is neither.
	world.tick = 4
	world.events = _events(
		[
			_spawned(31, rifle, 2),
			_spawned(32, turret, 2),
			_record(World.Event.DIED, 31, 0, 0, rifle, 2),
			_record(World.Event.DIED, 32, 0, 0, turret, 2, 1),
		]
	)
	counter.after_step(world)
	assert_dict(counter.lost[2]).is_equal({"rifle_squad": 4})
	assert_int(_total(counter.kills[1])).is_equal(3)
	# A rupture lands in tick 8 (the STRIKE record names the landing tick): a row that dies then
	# with no shot at it is the strike building's kill; one that was shot that tick is the
	# shooter's.
	world.tick = 5
	world.events = _events(
		[
			_spawned(41, rifle, 2),
			_spawned(42, rifle, 2),
			_spawned(43, rifle, 1),
			_record(World.Event.STRIKE, 25, 0, 0, 1, 1, 8),
		]
	)
	counter.after_step(world)
	world.tick = 8
	world.events = _events(
		[
			_record(World.Event.SHOT, 11, 0, 0, 42),
			_record(World.Event.DIED, 41, 0, 0, rifle, 2),
			_record(World.Event.DIED, 42, 0, 0, rifle, 2),
			_record(World.Event.DIED, 43, 0, 0, rifle, 1),
		]
	)
	counter.after_step(world)
	assert_dict(counter.kills[1]).is_equal(
		{"light_tank": 1, "defence_turret": 1, "rifle_squad": 2, "fossil_strike": 1}
	)
	# The strike's own player's row that dies then is a loss and no kill.
	assert_dict(counter.lost[1]).is_equal({"rifle_squad": 1})


func test_flow_full_ticks_count_the_steps_after_which_every_slot_is_referenced() -> void:
	var world: World = Smoke.world_of(1, Smoke.FLATS)
	var counter: SmokeCount = SmokeCount.new(2)
	world.events = PackedInt32Array()
	counter.after_step(world)
	# The shipped rules' size (exception 20's Skirmish list), whatever a tuning row sets.
	assert_int(world.flow.ref_count.size()).is_equal(world.flow_cache_size)
	assert_int(counter.flow_full_ticks).is_equal(0)
	world.flow.ref_count.fill(1)
	counter.after_step(world)
	counter.after_step(world)
	assert_int(counter.flow_full_ticks).is_equal(2)
	world.flow.ref_count[3] = 0
	counter.after_step(world)
	assert_int(counter.flow_full_ticks).is_equal(2)


func test_the_report_has_schema_2_and_keeps_every_schema_1_key() -> void:
	var report: Dictionary = Smoke.report(_records, 2, TICKS, 1, NORMAL, "cross")
	assert_array(_sorted_keys(report)).is_equal(REPORT_KEYS)
	for key: String in SCHEMA_1_REPORT_KEYS:
		assert_bool(report.has(key)).is_true()
	# The top-level `scenario` moved into each match.
	assert_bool(report.has("scenario")).is_false()
	assert_array([report["schema"], report["status"], report["matches_requested"]]).is_equal(
		[2, "ok", 2]
	)
	assert_array([report["ticks_per_match"], report["seed_start"], report["scenarios"]]).is_equal(
		[TICKS, 1, "cross"]
	)
	assert_array(report["levels"]).is_equal(["normal", "normal"])
	assert_str(report["commit"]).is_equal(
		"local" if OS.get_environment("GITHUB_SHA").is_empty() else OS.get_environment("GITHUB_SHA")
	)
	var matches: Array = report["matches"]
	assert_int(matches.size()).is_equal(2)
	for record: Dictionary in matches:
		assert_array(_sorted_keys(record)).is_equal(MATCH_KEYS)
		for key: String in SCHEMA_1_MATCH_KEYS:
			assert_bool(record.has(key)).is_true()
		assert_str(record["scenario"]).is_equal(Smoke.FLATS)
		assert_bool(String(record["state_hash"]).length() == 16).is_true()
		assert_bool(String(record["state_hash"]).is_valid_hex_number()).is_true()
		assert_int(record["players"].size()).is_equal(2)
		for player: Dictionary in record["players"]:
			assert_array(_sorted_keys(player)).is_equal(PLAYER_KEYS)
			for key: String in SCHEMA_1_PLAYER_KEYS:
				assert_bool(player.has(key)).is_true()
	var first: Dictionary = matches[0]["players"][0]
	assert_array([first["faction"], first["seat"], first["ai"], first["level"]]).is_equal(
		["fossil", "top", "opponent_fossil", "normal"]
	)


func test_every_number_in_the_report_is_an_int() -> void:
	var bad: Array[String] = []
	var both: Array[Dictionary] = [_records[0], _dummy_record]
	_find_floats(Smoke.report(both, 2, TICKS), "report", bad)
	assert_array(bad).is_empty()
	assert_bool(Smoke.report_text(Smoke.report(_records, 2, TICKS)).contains(".0")).is_false()


func test_the_controllers_counters_reach_the_player_entry() -> void:
	var path: String = Smoke.FLATS
	var world: World = Smoke.world_of(1, path)
	var counter: SmokeCount = SmokeCount.new(2)
	var controllers: Array[AiController] = Smoke.controllers_of(1, path, NORMAL)
	controllers[1].waves = 3
	controllers[1].retreats = 2
	controllers[1].scouts = 5
	controllers[1].strikes = 1
	controllers[1].commands = 77
	controllers[1].work_max = 4
	counter.flow_full_ticks = 5
	var record: Dictionary = Smoke.record_of(
		world, 1, path, Smoke.seats_of(path, NORMAL), controllers, counter
	)
	assert_int(record["flow_full_ticks"]).is_equal(5)
	var second: Dictionary = record["players"][1]
	(
		assert_array(
			[
				second["waves"],
				second["retreats"],
				second["scouts"],
				second["strikes"],
				second["commands"],
				second["think_work_max"]
			]
		)
		. is_equal([3, 2, 5, 1, 77, 4])
	)
	assert_int(record["players"][0]["waves"]).is_equal(0)
	# A dummy fills `commands` only.
	assert_int(_dummy_record["players"][0]["commands"]).is_greater(0)
	(
		assert_array(
			[
				_dummy_record["players"][0]["waves"],
				_dummy_record["players"][0]["scouts"],
				_dummy_record["players"][0]["think_work_max"]
			]
		)
		. is_equal([0, 0, 0])
	)


func test_the_report_file_holds_the_report_text() -> void:
	var report: Dictionary = Smoke.report(_records, 2, TICKS)
	var folder: DirAccess = DirAccess.create_temp("smoke_report_")
	var path: String = folder.get_current_dir().path_join("deep/report.json")
	assert_int(DirAccess.make_dir_recursive_absolute(path.get_base_dir())).is_equal(OK)
	assert_bool(Smoke.write_report(path, report)).is_true()
	var text: String = FileAccess.get_file_as_string(path)
	assert_str(text).is_equal(Smoke.report_text(report))
	assert_bool(text.ends_with("}\n")).is_true()
	var parsed: Dictionary = JSON.parse_string(text)
	assert_array(_sorted_keys(parsed)).is_equal(REPORT_KEYS)
	assert_str(parsed["matches"][1]["state_hash"]).is_equal(_records[1]["state_hash"])
	# A path in a folder that does not exist cannot be opened.
	var missing: String = folder.get_current_dir().path_join("none/r.json")
	assert_bool(Smoke.write_report(missing, report)).is_false()


func test_a_match_line_names_the_seed_the_end_the_hash_and_both_players() -> void:
	var record: Dictionary = _records[0]
	var line: String = Smoke.line(record, 1, 3)
	var head: String = (
		"run-sim-smoke: match 1 of 3: seed 1, skirmish_kestrel_flats, 900 ticks, "
		+ "timeout, winner none, hash %s, "
	)
	(
		assert_bool(
			line.begins_with((head + "dropped 0, expired 0, flow full 0") % record["state_hash"])
		)
		. is_true()
	)
	assert_bool(line.contains("; player 1 opponent_fossil normal: ")).is_true()
	assert_bool(line.contains("; player 2 opponent_renew normal: ")).is_true()


func test_stale_drops_over_the_bound_fail_the_run_and_the_report() -> void:
	var broken: Dictionary = _records[1].duplicate(true)
	broken["dropped_commands"] = 2
	broken["seed"] = 2
	for player: Dictionary in broken["players"]:
		player["commands"] = 7
	var records: Array[Dictionary] = [_records[0], broken]
	var drops: Dictionary[int, int] = {2: 412}
	# 14 Commands allow no drop (1 percent, integer division).
	assert_int(Smoke.drop_limit(broken)).is_equal(0)
	var failures: PackedStringArray = Smoke.failures(records, drops)
	assert_array(Array(failures)).is_equal(["seed 2: stale drops 2 of 14, the first in tick 412"])
	(
		assert_bool(
			Smoke.line(broken, 2, 2, drops).contains(
				"dropped 2, expired 0, the first in tick 412, flow"
			)
		)
		. is_true()
	)
	assert_bool(Smoke.line(broken, 2, 2).contains("dropped 2, expired 0, flow full")).is_true()
	assert_str(Smoke.report(records, 2, TICKS)["status"]).is_equal("failed")
	assert_str(Smoke.summary(records, TICKS, "gdscript", failures)).is_equal(
		"run-sim-smoke: FAILED, seed 2: stale drops 2 of 14, the first in tick 412"
	)
	# 300 Commands allow 3 drops: 3 pass, 4 fail.
	for player: Dictionary in broken["players"]:
		player["commands"] = 150
	broken["dropped_commands"] = 3
	assert_int(Smoke.drop_limit(broken)).is_equal(3)
	assert_array(Array(Smoke.failures(records, drops))).is_empty()
	broken["dropped_commands"] = 4
	assert_int(Smoke.failures(records, drops).size()).is_equal(1)
	# Expired drops (the subject or the target died in the lag tick) do not count.
	broken["expired_commands"] = 1
	assert_array(Array(Smoke.failures(records, drops))).is_empty()
	assert_int(Smoke.stale_drops(broken)).is_equal(3)


## The fixed-seed pins of the stale drops (ADR 0038 section 6, the lead's note of 2026-11-14): the
## full matches of the smoke's seeds 1 and 2 at Hard and seed 1 at Normal, [dropped, expired,
## Commands sent]. Every expired drop is a unit order whose units died or an ATTACK whose target
## died in the lag tick; the stale rest is an ATTACK no unit can hit any more or has left sight
## (P580 took the PLACE drops out: the AI leaves a slot a unit can reach in the lag tick). P279
## rostered the repair buildings, so Normal and Hard now build one (P283's
## `AiEconomy._add_repair_building`): the pins moved from [8, 8, 595], [1, 0, 543] and [0, 0, 443].
## P280 rostered the medic squads, so `AiProduction` now queues them (P283's `medic_per_squads`) and
## `AiRepair` (run after `AiArmy`) sends them with the waves; P295 has Normal and Hard queue a
## minelayer and send LAY_MINE and MOVE orders (a layer may be gone in the lag tick). Both moved the
## Commands sent and the stale drops.
func test_the_stale_and_expired_drops_of_the_fixed_seeds_are_pinned() -> void:
	var hard: Array[String] = ["hard", "hard"]
	# Re-pinned by P250, P250b, P300 (from [8, 7, 475], [10, 8, 515], [1, 1, 366]), P279 ([2, 2,
	# 500], [6, 4, 527], [0, 0, 432]), P295 alone ([9, 8, 585], [2, 2, 586], [0, 0, 452]), P280
	# alone ([4, 3, 604], [2, 2, 580], [0, 0, 454]) and the two together (the lead, wave 21).
	# P580 (a PLACE slot a unit can reach in the lag tick is left for the next think) took the PLACE
	# drop out and moved the matches on: [4, 3, 631], [3, 3, 565] and [0, 0, 445] before. Every
	# drop left is expired (a unit or an ATTACK target that died in the lag tick). P796 (plan
	# exception 32: vehicles roll out of their gate, 11-20 ticks later) moved the matches on from
	# [5, 5, 661], [3, 3, 629] and [0, 0, 408]; every drop is still expired. AI1 (FlowCache
	# invalidate keeps its queue and finishes the integration in progress, so units get fresh fields
	# sooner) moved P796's [2, 2, 648], [6, 6, 659] and [0, 0, 453]. AI1a (retreats, wave cap, no air
	# or space tech, the all-in 3 min earlier) moved AI1b's [4, 4, 724], [2, 2, 689], [0, 0, 434].
	# P812 (exception 31, mixed harvest: each tanker takes only its own kind, ore at 40) moved them
	# from [5, 5, 661], [3, 3, 629] and [0, 0, 408].
	# Re-pinned again for P812 (exception 31) on the tree with the P701 merge and the AI mine-reserve
	# fix. Before: [2, 1, 628], [5, 5, 528] and [1, 0, 444]. Seed 2 keeps 2 stale drops that are not
	# expired, both the lag tick's doing: an ATTACK on a unit that left the player's sight
	# (Sim._enemy_target, tick 9182) and a MEND on a building that is gone (Mend.apply_mend, tick
	# 10771; MEND is no unit order, so it is not counted as expired).
	# Re-pinned for P812 (exception 31, ADR 0061) on the tree with P796 and P843. Before: [2, 2, 648],
	# [6, 6, 659] and [0, 0, 453]. Every drop is expired again (seed 2 has no non-expired one now).
	# Re-pinned for P812 (exception 31, ADR 0061) on the tree with AI1's FlowCache. Before:
	# [4, 4, 724], [2, 2, 689] and [0, 0, 434]. Seed 2 has one stale drop that is not expired.
	# Re-pinned for P812 (exception 31, ADR 0061) on the tree with ECO1s2 and V1. Before: [1, 1, 570],
	# [1, 1, 555] and [0, 0, 405]. Seeds 1 and 2 each have one stale drop that is not expired.
	# SEAT1 (every seat keeps one think-slot order, a tick apart) moved [1, 1, 570], [1, 1, 555] and
	# [0, 0, 405]; seed 1 at Hard now has one stale drop that is not expired, inside the limit.
	# Re-pinned for P812 (exception 31, ADR 0061) on the tree with SEAT1. Before: [3, 2, 612],
	# [0, 0, 599] and [0, 0, 491]. Every drop is expired.
	# ECO2a (Facet data: the Linemen's own rifle hits 15, Torque 600 hp) moved main's to [0, 0, 589],
	# [1, 1, 502] and [0, 0, 393]. Re-pinned for P812 (exception 31, ADR 0061) on the tree with
	# ECO2a. Before: [3, 3, 638], [6, 6, 680] and [0, 0, 373]. Seed 2 at Hard has one stale drop
	# that is not expired.
	# P814 (ADR 0061 section 5: the AI orients its base by its own kind) moved them on the tree with
	# P812. Before: [2, 2, 676], [5, 4, 697] and [0, 0, 484]. Every drop is expired.
	# SEAT2 (ADR 0065, plan exception 35: the seats of a slot read one view and land together)
	# moved P814's [0, 0, 363], [1, 1, 390] and [0, 0, 379]; taken on the tree with both. Seed 2 at
	# Hard has two stale drops that are not expired (2 of 461 sent), inside the limit.
	# Re-pinned for P814b (the ore fallback of `_orient`: the fossil AI aims its refinery at the ore
	# again). Before: [2, 2, 388], [5, 3, 461] and [0, 0, 364]. Hard seed 1 has 2 stale drops that
	# are not expired and Normal seed 1 has 1, inside the limit.
	# SEAT2-4 (ADR 0065 section 12, exception 35: a waiting seat is checked against the World of its
	# view, not of its think) moved the expired column only: [2, 0, 538] -> [2, 1, 538] and
	# [1, 0, 352] -> [1, 1, 352]; Hard seed 1 keeps 1 stale drop and Normal seed 1 none.
	# P809s (the east and west depth of the factories' door: a factory facing EAST or WEST births its
	# unit at its own wall) moved Normal seed 1's last column only: [1, 1, 352] -> [1, 1, 381]; the
	# Hard seeds are unchanged.
	# AI2a (the wave's assembly out of the defences' reach, and the press, with Normal's
	# collapse_percent 30) moved P809s' [2, 1, 538], [0, 0, 753] and [1, 1, 381]. Every drop is
	# expired. Taken after #979's review (the clearance along the line, the timeout from the first
	# arrival, the press after the recall read; reach 3, sight margin 1800).
	# AI2b (the wave's siege of the buildings that hold it off) moved AI2a's [1, 1, 423],
	# [2, 2, 669] and [1, 1, 407]. Every drop is expired.
	# P825 (exception 36, whole fields: a field is the nearer seat's kind) moved AI2b's
	# [1, 1, 426], [1, 1, 712] and [1, 1, 421]. Hard seed 1 has 1 stale drop that is not expired,
	# inside the limit.
	# AI2d on P825 (Hard opens like Normal, its spend priority, its first wave at 7000 from tick
	# 4500) moved Hard's [6, 5, 721] and [3, 3, 550]. Hard seed 1 has 1 stale drop that is not
	# expired, inside the limit.
	# The wall slide order (2026-12-09: a unit at a convex corner keeps the axis crossed first, an
	# exact tie stays) moved Hard seed 1 from [12, 11, 551] to [6, 5, 456] and Normal seed 1's last
	# column from 416 to 419; Hard seed 2 is unchanged.
	# Row 99 (FlowCache serves every working field an equal share of the slice; ADR 0008 section 3's
	# note) moved those on top of the wall slide order: [6, 5, 456], [4, 4, 519] and [0, 0, 419]. Hard
	# seed 1 has 1 stale drop that is not expired, inside the limit.
	# Row 125 (the line checks of every unit moved to `(tick + stagger) % period`; STATE_FORMAT 13,
	# line-check phase) moved Row 99's [4, 3, 473], [5, 5, 480] and [0, 0, 431] to [2, 2, 582],
	# [7, 7, 585] and [0, 0, 487]. Every drop is expired.
	# Row 132 (retarget phase: the scan turn is `(tick + stagger) % period`, not the id) moved Row
	# 125's [2, 2, 582], [7, 7, 585] and [0, 0, 487] to [2, 2, 441], [2, 2, 732] and [0, 0, 515].
	# Every drop is expired.
	# Row 143 (Hard's all_in_tick 7200 -> 8100, as Normal; Michael 2026-12-09) moved the two Hard
	# seeds only: [2, 2, 441] -> [3, 2, 505] and [2, 2, 732] -> [8, 8, 564]; Normal seed 1 is
	# unchanged. Row 136 (Harvest and Mend turns on the stagger, not the id; it moved the row 132
	# pins to [1, 0, 591], [4, 3, 710] and [0, 0, 435] on its own) on top of row 143: Hard seed 1
	# [3, 2, 505] -> [3, 3, 697], Hard seed 2 [8, 8, 564] -> [11, 11, 544], Normal seed 1 [0, 0,
	# 515] -> [0, 0, 435]. Every stale drop is expired, inside the limit.
	# Row 100 (a pushed DIRECT unit checks its line again before it gives up) on top of row 136:
	# the rule fires once in Hard seed 2 (tick 10634) and twice in Normal seed 1 (ticks 6940 and
	# 9702), so a unit takes a field instead of going IDLE. Hard seed 2 [11, 11, 544] ->
	# [11, 11, 545], Normal seed 1 [0, 0, 435] -> [0, 0, 417]; Hard seed 1 is unchanged (no firing).
	# Every stale drop is expired, inside the limit.
	# Row 144 (the repair turn is the rank among the owner's repairers, `repair_rank`, not the index
	# in the global `repair_rows`) moved row 100's [3, 3, 697], [11, 11, 545] and [0, 0, 417] to
	# [8, 7, 737], [4, 4, 521] and [0, 0, 349], as on the tree without row 100: with row 144's
	# turns row 100's rule fires in none of the three matches. Hard seed 1 has 1 stale drop that is
	# not expired, inside the limit.
	# The close-out (M2's search, the plateau climb's assembly gate) moves none: the search's
	# Normal and Hard rules never fire here and Kestrel Flats has no plateau. The siege finish (M1d:
	# only the stuck members, no target and short of `stall_progress_tiles` since the previous
	# check) moves none either.
	# Row 240 (the infantry halls step their squads out through a 600 door depth on a wall the
	# camera sees, about 0.9 s from done to orderable) moved row 144's [8, 7, 737], [4, 4, 521] and
	# [0, 0, 349] to [8, 8, 544], [4, 4, 654] and [0, 0, 403]. Every drop is expired.
	# Row 242 (AI-H1, N3: Normal waits 0-90 s after a wave, wave_jitter_ticks 300 -> 1350) moved
	# Normal seed 1 on its own from [0, 0, 349] to [0, 0, 409]; on top of row 240 it moves row
	# 240's [0, 0, 403] to [0, 0, 511], and the Hard seeds keep row 240's pins. Every drop is expired.
	# Row 270 (guns first: a unit without a direct order shoots at a building that can shoot at it
	# before one that cannot) moved row 242's [8, 8, 544], [4, 4, 654] and [0, 0, 511]. Hard seed 2
	# has 2 stale drops that are not expired, inside the limit.
	# Row 279 (fire on the way: a unit whose ordered target is still far off shoots at the enemies
	# it can reach) moved the Hard seeds, whose AI gives attack orders: row 270's [8, 8, 563] and
	# [6, 4, 730]. Normal seed 1 is unchanged. Hard seed 1 has 1 stale drop that is not expired,
	# inside the limit.
	# Row 255 (tread contact on, exception 37: tanks run enemy squads over) moved the Hard seeds from
	# row 279's [5, 4, 579] and [1, 1, 512]. Normal seed 1 is unchanged. Every drop is expired.
	# Row 262 (the Brine Runner's speed 93 -> 88) moved row 255's [3, 3, 538], [5, 5, 503] and
	# [0, 0, 512]. Hard seed 2 has 1 stale drop that is not expired, inside the limit.
	var cases: Array = [[1, hard, [1, 1, 531]], [2, hard, [5, 4, 572]], [1, NORMAL, [0, 0, 357]]]
	for fixed: Array in cases:
		var record: Dictionary = Smoke.play(fixed[0], Smoke.TICKS, "cross", fixed[1])
		var sent: int = 0
		for player: Dictionary in record["players"]:
			sent += int(player["commands"])
		var found: Array = [record["dropped_commands"], record["expired_commands"], sent]
		(
			assert_array(found)
			. override_failure_message("seed %d %s: %s" % [fixed[0], fixed[1], str(found)])
			. is_equal(fixed[2])
		)
		assert_int(Smoke.stale_drops(record)).is_less_equal(Smoke.drop_limit(record))


## One 8-int record of `events`: kind, then the seven ints after it.
func _record(
	kind: int, a: int = 0, b: int = 0, c: int = 0, d: int = 0, e: int = 0, f: int = 0, g: int = 0
) -> PackedInt32Array:
	return PackedInt32Array([kind, a, b, c, d, e, f, g])


func _spawned(id: int, type: int, player: int) -> PackedInt32Array:
	return _record(World.Event.SPAWNED, id, 0, 0, type, player)


func _events(records: Array[PackedInt32Array]) -> PackedInt32Array:
	var events: PackedInt32Array = PackedInt32Array()
	for entry: PackedInt32Array in records:
		events.append_array(entry)
	return events


func _total(counts: Dictionary) -> int:
	var total: int = 0
	for key: String in counts:
		total += int(counts[key])
	return total


func _find_floats(value: Variant, path: String, found: Array[String]) -> void:
	if value is float:
		found.append(path)
	elif value is Dictionary:
		for key: Variant in value:
			_find_floats(value[key], "%s.%s" % [path, key], found)
	elif value is Array:
		for index: int in value.size():
			_find_floats(value[index], "%s[%d]" % [path, index], found)


## The keys of `data`, sorted.
func _sorted_keys(data: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	for key: String in data:
		keys.append(key)
	keys.sort()
	return keys
