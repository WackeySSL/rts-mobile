extends GdUnitTestSuite
## MenuFlow and missions (plan P708, ADR 0056 sections 13 and 16): `start_mission` builds the setup
## from the `MissionDef` and keeps its seed, takes no menu start bonus, counts for the ad caps and
## shows the interstitial like a skirmish, a restart keeps the seed, the summary carries the
## mission id, and `next_mission` names the next open mission after a win only. The rewarded
## retry (P733): every mission start takes the grant for that mission into the setup's bonus and
## drops one for another mission; the try is `assisted`; a skirmish leaves the grant alone.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Fixture: GDScript = preload("res://tests/meta/support/mission_fixture.gd")
const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const SKIRMISH: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const DUMMY: String = "res://data/ai/dummy_renew.tres"
const LEVEL: String = "res://data/ai/difficulty/hard.tres"
const MISSION_SEED: int = 9191
const FRESH_SEED: int = 777
const BONUS: int = 500


class FakeAds:
	extends Node
	var bonus_calls: int = 0
	var completed_calls: int = 0
	var interstitial_calls: int = 0
	var pending_bonus: int = 0
	var retry_mission: StringName = &""
	var retry_takes: Array[StringName] = []

	func take_mission_retry(mission_id: StringName) -> int:
		retry_takes.append(mission_id)
		var taken: int = BONUS if retry_mission == mission_id else 0
		retry_mission = &""
		return taken

	func take_start_credits_bonus() -> int:
		bonus_calls += 1
		var taken: int = pending_bonus
		pending_bonus = 0
		return taken

	func note_match_completed(_play_seconds: int) -> void:
		completed_calls += 1

	func settle_fullscreen() -> void:
		pass

	func maybe_show_interstitial(_placement: StringName) -> bool:
		interstitial_calls += 1
		await get_tree().process_frame
		return true


var _flow: Node
var _ads: FakeAds
var _mains: Array[Node] = []
var _dir: String = ""
var _progression: Node


func before_test() -> void:
	MenuRig.begin()
	_mains.clear()
	_ads = auto_free(FakeAds.new())
	add_child(_ads)
	_flow = auto_free((load("res://game/ui/menu/menu_flow_service.gd") as GDScript).new())
	add_child(_flow)
	_flow.ads = _ads
	_flow.seed_source = func() -> int: return FRESH_SEED
	_flow.switch_to_main = _enter_main
	_flow.switch_to_menu = func() -> Error: return OK
	_dir = "user://test_flow_mission_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	var save: Node = auto_free((load(SAVE_SCRIPT) as GDScript).new())
	save.call("set_path_override", _dir.path_join("save.cfg"))
	_progression = auto_free((load(SERVICE_SCRIPT) as GDScript).new())
	_progression.call("bind", save, null, null, _catalog())
	_flow.progression = _progression


func after_test() -> void:
	_flow.return_to_menu()
	for main: Node in _mains:
		if is_instance_valid(main):
			remove_child(main)
			main.free()
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	DirAccess.remove_absolute(_dir)
	MenuRig.end()


func _enter_main(main: Node) -> Error:
	_mains.append(main)
	add_child(main)
	return OK


func _mission(place: int = 1) -> MissionDef:
	var def: MissionDef = Fixture.mission(1, place, &"fossil")
	def.scenario_path = SKIRMISH
	def.opponents = [load(DUMMY) as AiDef]
	def.opponent_levels = [load(LEVEL) as AiDifficultyDef]
	def.match_seed = MISSION_SEED
	return def


## A crafted 2 + 2 catalog whose missions play the skirmish scenario.
func _catalog() -> MissionCatalog:
	var catalog: MissionCatalog = Fixture.catalog(2)
	for chapter: MissionChapterDef in catalog.chapters:
		for def: MissionDef in chapter.missions:
			def.scenario_path = SKIRMISH
	return catalog


func _end_with(winner_is_local: bool) -> void:
	var runner: MatchRunner = _flow.current_runner()
	var local: int = _flow.current_setup().scenario().local_player
	var loser: int = local if not winner_is_local else 3 - local
	CommandQueue.submit(Command.surrender(loser))
	runner.run_ticks(2)


func test_the_setup_comes_from_the_mission_def() -> void:
	var setup: MatchSetup = _flow.mission_setup(_mission())
	assert_str(setup.scenario_path).is_equal(SKIRMISH)
	assert_int(setup.match_seed).is_equal(MISSION_SEED)
	assert_str(String(setup.mission_id)).is_equal("c1m1")
	assert_str(String(setup.lesson_id)).is_empty()
	assert_str(setup.opponents[0].resource_path).is_equal(DUMMY)
	assert_object(_flow.mission_setup(null)).is_null()
	assert_object(_flow.mission_setup(MissionDef.new())).is_null()


func test_a_mission_keeps_its_seed_and_takes_no_menu_bonus() -> void:
	_ads.pending_bonus = BONUS
	assert_int(await _flow.start_mission(_mission())).is_equal(OK)
	assert_int(_flow.current_setup().match_seed).is_equal(MISSION_SEED)
	assert_int(_flow.current_runner().match_seed).is_equal(MISSION_SEED)
	assert_int(_flow.current_setup().bonus_starting_credits).is_equal(0)
	assert_int(_ads.bonus_calls).is_equal(0)
	assert_int(_ads.pending_bonus).is_equal(BONUS)  # The grant waits for the next skirmish.
	assert_int(await _flow.start_mission(null)).is_equal(ERR_INVALID_PARAMETER)


func test_an_ended_mission_counts_as_a_match_and_carries_its_id() -> void:
	await _flow.start_mission(_mission())
	_end_with(false)
	assert_str(String(_flow.last_summary().mission_id)).is_equal("c1m1")
	assert_object(_flow.last_award()).is_null()  # A loss pays nothing.
	await _flow.leave_match()
	assert_int(_ads.completed_calls).is_equal(1)
	assert_int(_ads.interstitial_calls).is_equal(1)


func test_a_restart_keeps_the_mission_seed_and_counts_an_ended_try() -> void:
	await _flow.start_mission(_mission())
	_end_with(false)
	assert_int(await _flow.restart()).is_equal(OK)
	assert_int(_flow.current_setup().match_seed).is_equal(MISSION_SEED)
	assert_str(String(_flow.current_setup().mission_id)).is_equal("c1m1")
	assert_int(_ads.completed_calls).is_equal(1)
	assert_int(_ads.interstitial_calls).is_equal(1)
	assert_int(await _flow.restart()).is_equal(OK)  # Mid-try: nothing more is counted.
	assert_int(_flow.current_setup().match_seed).is_equal(MISSION_SEED)
	assert_int(_ads.completed_calls).is_equal(1)


## NEXT MISSION counts the ended match once for the ad caps, as RETRY and MISSIONS do; a mission
## started from the menu (no scored match) counts nothing.
func test_next_mission_counts_the_ended_match_once() -> void:
	await _flow.start_mission(_mission(1))
	assert_int(_ads.completed_calls).is_equal(0)
	_end_with(true)
	assert_int(await _flow.start_mission(_flow.next_mission())).is_equal(OK)
	assert_str(String(_flow.current_setup().mission_id)).is_equal("c1m2")
	assert_int(_ads.completed_calls).is_equal(1)
	assert_int(_ads.interstitial_calls).is_equal(1)
	await _flow.leave_match()  # Mid-try: nothing more is counted.
	assert_int(_ads.completed_calls).is_equal(1)


func test_next_mission_after_a_win_only() -> void:
	assert_object(_flow.next_mission()).is_null()  # No match.
	await _flow.start_mission(_mission(1))
	_end_with(false)
	assert_object(_flow.next_mission()).is_null()  # A loss.
	await _flow.restart()
	_end_with(true)
	assert_str(_flow.last_summary().outcome).is_equal(MatchSummary.OUTCOME_WIN)
	assert_int(_flow.last_award().base_xp).is_equal(120 + 30)  # The win and its first star.
	assert_str(String(_flow.next_mission().id)).is_equal("c1m2")
	await _flow.start_mission(_mission(2))
	_end_with(true)
	assert_object(_flow.next_mission()).is_null()  # The chapter's last mission.


func test_a_skirmish_has_no_next_mission() -> void:
	var setup: MatchSetup = MatchSetup.new()
	setup.scenario_path = SKIRMISH
	setup.opponents = [load(DUMMY) as AiDef]
	await _flow.start_match(setup)
	_end_with(true)
	assert_object(_flow.next_mission()).is_null()


func test_a_mission_start_takes_its_retry_grant_and_the_try_is_assisted() -> void:
	_ads.retry_mission = &"c1m1"
	assert_int(await _flow.start_mission(_mission())).is_equal(OK)
	assert_int(_flow.current_setup().bonus_starting_credits).is_equal(BONUS)
	assert_int(_flow.current_runner().bonus_credits).is_equal(BONUS)
	assert_array(_ads.retry_takes).is_equal([&"c1m1"])
	assert_str(String(_ads.retry_mission)).is_empty()
	assert_int(_ads.bonus_calls).is_equal(0)  # Never the menu's start-credits bonus.
	_end_with(false)
	assert_bool(_flow.last_summary().assisted).is_true()


func test_another_missions_start_drops_the_grant() -> void:
	_ads.retry_mission = &"c1m2"
	assert_int(await _flow.start_mission(_mission(1))).is_equal(OK)
	assert_int(_flow.current_setup().bonus_starting_credits).is_equal(0)
	assert_str(String(_ads.retry_mission)).is_empty()
	_end_with(false)
	assert_bool(_flow.last_summary().assisted).is_false()


## RETRY after an ended assisted try starts with no bonus; the retry grant taken by RETRY counts;
## a mid-try restart (the pause menu) keeps the try's credits.
func test_restarts_and_the_retry_bonus() -> void:
	_ads.retry_mission = &"c1m1"
	await _flow.start_mission(_mission())
	assert_int(await _flow.restart()).is_equal(OK)  # Mid-try.
	assert_int(_flow.current_setup().bonus_starting_credits).is_equal(BONUS)
	_end_with(false)
	assert_int(await _flow.restart()).is_equal(OK)  # After the end: used.
	assert_int(_flow.current_setup().bonus_starting_credits).is_equal(0)
	_end_with(false)
	_ads.retry_mission = &"c1m1"
	assert_int(await _flow.restart()).is_equal(OK)
	assert_int(_flow.current_setup().bonus_starting_credits).is_equal(BONUS)


func test_a_skirmish_leaves_the_grant_alone_and_names_no_mission() -> void:
	_ads.retry_mission = &"c1m1"
	var setup: MatchSetup = MatchSetup.new()
	setup.scenario_path = SKIRMISH
	setup.opponents = [load(DUMMY) as AiDef]
	await _flow.start_match(setup)
	assert_array(_ads.retry_takes).is_empty()
	assert_str(String(_ads.retry_mission)).is_equal("c1m1")
	assert_object(_flow.current_mission()).is_null()


func test_current_mission_names_the_mission_played() -> void:
	assert_object(_flow.current_mission()).is_null()
	await _flow.start_mission(_mission(2))
	assert_str(String(_flow.current_mission().id)).is_equal("c1m2")
