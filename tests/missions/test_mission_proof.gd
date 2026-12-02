extends GdUnitTestSuite
## The missions' proof (plan row P717, ADR 0056 section 16), one case per mission of the shipped
## catalog, so a content row (P730-P732) is covered as soon as its mission is in the catalog and
## its bot in tests/missions/bots/:
## - its bot wins on the mission's own seed under the GDScript phases and under the native
##   kernels, and both give the same checkpoints, end tick and final state hash;
## - the GDScript run's replay plays back on a fresh World to every checkpoint and the same final
##   hash (`Replay.play`);
## - the restart is the same start: the mission's setup round-trips through `MatchSetup`'s
##   dictionary (what `MenuFlow.restart` does) with its seed and mission id, and both starts hash
##   the same at tick 0.
## The bots play through the clear harness (P713), the loop of the smoke run. Ticks are counted,
## nothing is timed. Seeds beyond the mission's own and the loss tests are the chapter suites'.

const Harness: GDScript = preload("res://tests/missions/support/mission_harness.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const MenuFlowScript: GDScript = preload("res://game/ui/menu/menu_flow_service.gd")
const CATALOG: String = "res://data/missions/catalog.tres"
const BOTS: String = "res://tests/missions/bots/%s.tres"
## Twenty minutes: every bot of chapter 1 clears well inside it (the chapter suites pin each one).
const CAP: int = 20 * 60 * Sim.TICK_RATE


## gdUnit4's parameter sets: one per mission of the catalog, in chapter order.
func _missions() -> Array[Array]:
	var sets: Array[Array] = []
	var catalog: MissionCatalog = load(CATALOG) as MissionCatalog
	for id: StringName in catalog.mission_ids():
		sets.append([id])
	return sets


func test_the_catalog_lists_chapter_1_and_every_mission_has_a_bot() -> void:
	var ids: Array[Array] = _missions()
	assert_int(ids.size()).is_greater_equal(6)
	for entry: Array in ids:
		var id: StringName = entry[0]
		assert_bool(ResourceLoader.exists(BOTS % id)).override_failure_message(String(id)).is_true()


func test_the_bot_wins_the_same_under_both_implementations_and_replays(
	id: StringName, _test_parameters := _missions()
) -> void:
	var mission: MissionDef = _mission(id)
	var scenario: ScenarioDef = load(mission.scenario_path) as ScenarioDef
	var bot: AiDef = load(BOTS % id) as AiDef
	var seed_of: int = mission.match_seed
	var twin: Dictionary = Harness.play_logged(
		mission, scenario, bot, seed_of, CAP, SimImpls.Impl.GDSCRIPT
	)
	var native: Dictionary = Harness.play_logged(
		mission, scenario, bot, seed_of, CAP, SimImpls.Impl.NATIVE
	)
	var label: String = (
		"%s gd %s/%s native %s/%s"
		% [id, twin["end"], twin["ticks"], native["end"], native["ticks"]]
	)
	assert_str(twin["end"]).override_failure_message(label).is_equal("win")
	assert_str(native["end"]).override_failure_message(label).is_equal("win")
	assert_int(native["ticks"]).override_failure_message(label).is_equal(twin["ticks"])
	assert_str(native["state_hash"]).override_failure_message(label).is_equal(twin["state_hash"])
	var ours: Replay = twin["replay"]
	var theirs: Replay = native["replay"]
	assert_bool(ours.checkpoint_hashes.size() > 0).override_failure_message(label).is_true()
	assert_array(Array(theirs.checkpoint_ticks)).is_equal(Array(ours.checkpoint_ticks))
	assert_array(Array(theirs.checkpoint_hashes)).is_equal(Array(ours.checkpoint_hashes))
	# The replay: the log alone, on a fresh World, reaches every checkpoint and the final hash.
	var fresh: World = Harness.world_of(mission, scenario, seed_of)
	ours.apply_setup(fresh)
	var played: int = Replay.play(ours, fresh, ours.final_tick)
	assert_int(played).override_failure_message("%s replay stops at %d" % [id, played]).is_equal(
		Replay.PLAY_MATCHED
	)
	assert_str(World.hash_hex(fresh.state_hash())).override_failure_message(label).is_equal(
		twin["state_hash"]
	)


func test_a_restart_is_the_same_start(id: StringName, _test_parameters := _missions()) -> void:
	var mission: MissionDef = _mission(id)
	var setup: MatchSetup = MenuFlowScript.mission_setup(mission)
	var again: MatchSetup = MatchSetup.from_dict(setup.to_dict())
	assert_object(again).override_failure_message(String(id)).is_not_null()
	assert_str(String(again.mission_id)).is_equal(String(id))
	assert_int(again.match_seed).is_equal(setup.match_seed)
	assert_int(again.match_seed).is_equal(mission.match_seed & DetRandom.SEED_MASK)
	assert_dict(again.to_dict()).is_equal(setup.to_dict())
	var first: MatchRunner = auto_free(MatchRunner.new())
	var second: MatchRunner = auto_free(MatchRunner.new())
	assert_int(setup.apply(first)).is_equal(OK)
	assert_int(again.apply(second)).is_equal(OK)
	assert_int(second.match_seed).is_equal(first.match_seed)
	assert_int(_start_hash(first)).override_failure_message(String(id)).is_equal(
		_start_hash(second)
	)


## The state hash of the World a runner's setup starts, before any tick.
func _start_hash(runner: MatchRunner) -> int:
	var world: World = World.from_scenario(
		runner.scenario, DetRandom.create(runner.match_seed, DetRandom.STREAM_SIM)
	)
	WorldLoad.set_bonus_credits(world, runner.bonus_seat, runner.bonus_credits)
	world.prepare()
	return world.state_hash()


func _mission(id: StringName) -> MissionDef:
	return (load(CATALOG) as MissionCatalog).find(id)
