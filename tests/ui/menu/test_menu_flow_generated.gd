extends GdUnitTestSuite
## MenuFlow and the generated skirmish (plan P695b, ADR 0055 section 12): a start from the menu
## carries its map spec into the runner and the saved setup, and a restart plays the same map again
## with a fresh match seed (the map seed is separate from the match seed). A start with no spec
## (tutorials, missions, dev routes) leaves the runner on the fixed scenario.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const SKIRMISH: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const DUMMY: String = "res://data/ai/dummy_renew.tres"
const LEVEL: String = "res://data/ai/difficulty/hard.tres"
const MAP_SEED: int = 31
const FIRST_SEED: int = 777
const SECOND_SEED: int = 888


class FakeAds:
	extends Node

	func take_start_credits_bonus() -> int:
		return 0

	func note_match_completed(_play_seconds: int) -> void:
		pass

	func settle_fullscreen() -> void:
		pass

	func maybe_show_interstitial(_placement: StringName) -> bool:
		return false


var _flow: Node
var _mains: Array[Node] = []
var _seeds: Array[int] = []


func before_test() -> void:
	MenuRig.begin()
	_mains.clear()
	_seeds = [FIRST_SEED, SECOND_SEED]
	var ads: Node = auto_free(FakeAds.new())
	add_child(ads)
	_flow = auto_free((load("res://game/ui/menu/menu_flow_service.gd") as GDScript).new())
	add_child(_flow)
	_flow.ads = ads
	_flow.seed_source = func() -> int: return _seeds.pop_front()
	_flow.switch_to_main = func(main: Node) -> Error:
		_mains.append(main)
		add_child(main)
		return OK
	_flow.switch_to_menu = func() -> Error: return OK


func after_test() -> void:
	_flow.return_to_menu()
	for main: Node in _mains:
		if is_instance_valid(main):
			remove_child(main)
			main.free()
	MenuRig.end()


func _setup(spec: MapSpec) -> MatchSetup:
	var setup: MatchSetup = MatchSetup.new()
	setup.scenario_path = SKIRMISH
	var opponents: Array[AiDef] = [load(DUMMY) as AiDef]
	setup.opponents = opponents
	var levels: Array[AiDifficultyDef] = [load(LEVEL) as AiDifficultyDef]
	setup.opponent_levels = levels
	setup.map_id = &"kestrel_flats"
	setup.map_spec = spec
	return setup


func test_a_skirmish_start_carries_the_spec_to_the_runner_and_plays_the_generated_map() -> void:
	var spec: MapSpec = GeneratedMatch.default_spec(&"kestrel_flats", MAP_SEED)
	assert_int(await _flow.start_match(_setup(spec))).is_equal(OK)
	var runner: MatchRunner = _flow.current_runner()
	assert_bool(GeneratedMatch.same_spec(runner.map_spec, spec)).is_true()
	assert_int(runner.match_seed).is_equal(FIRST_SEED)
	assert_int(runner.world.map_cols).is_equal(spec.size)
	assert_object(runner.played_scenario).is_not_same(runner.scenario)
	assert_bool(GeneratedMatch.same_spec(runner.replay.map_spec, spec)).is_true()


func test_a_restart_keeps_the_map_and_draws_a_new_match_seed() -> void:
	var spec: MapSpec = GeneratedMatch.default_spec(&"kestrel_flats", MAP_SEED)
	assert_int(await _flow.start_match(_setup(spec))).is_equal(OK)
	var first: MatchRunner = _flow.current_runner()
	assert_int(await _flow.restart()).is_equal(OK)
	var again: MatchRunner = _flow.current_runner()
	assert_object(again).is_not_same(first)
	assert_int(again.match_seed).is_equal(SECOND_SEED)
	assert_bool(GeneratedMatch.same_spec(again.map_spec, spec)).is_true()
	assert_bool(GeneratedMatch.same_spec(_flow.current_setup().map_spec, spec)).is_true()
	assert_array(again.played_scenario.map.rows).is_equal(first.played_scenario.map.rows)


func test_a_start_with_no_spec_plays_the_fixed_scenario() -> void:
	assert_int(await _flow.start_match(_setup(null))).is_equal(OK)
	var runner: MatchRunner = _flow.current_runner()
	assert_object(runner.map_spec).is_null()
	assert_object(runner.played_scenario).is_same(runner.scenario)
	assert_int(await _flow.restart()).is_equal(OK)
	assert_object(_flow.current_runner().map_spec).is_null()


func test_the_summary_keeps_the_catalog_id_not_the_map_code() -> void:
	var spec: MapSpec = GeneratedMatch.default_spec(&"kestrel_flats", MAP_SEED)
	assert_int(await _flow.start_match(_setup(spec))).is_equal(OK)
	CommandQueue.submit(Command.surrender(_flow.current_setup().scenario().local_player))
	_flow.current_runner().run_ticks(1)
	var summary: MatchSummary = _flow.last_summary()
	assert_object(summary).is_not_null()
	assert_str(String(summary.map_id)).is_equal("kestrel_flats")
