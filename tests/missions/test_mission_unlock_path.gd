extends GdUnitTestSuite
## The unlock and trophy path end to end (plan row P717, ADR 0056 section 13): the real MenuFlow
## and Progression on the shipped catalog (a save of its own) play chapter 1 in order. Each mission
## is open only once the one before it is won; a loss opens nothing; the first is started from the
## list (`start_mission`), each next one through the result's NEXT MISSION (`next_mission`); the
## win of the last one earns "The Treadline" and nothing else of the missions' trophies. A match is
## won the cheap way: every other player surrenders (the bots' clears are the proof suite's).

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const CATALOG: String = "res://data/missions/catalog.tres"
const CHAPTER_TROPHY: StringName = &"the_treadline"
const OTHER_TROPHIES: Array[StringName] = [&"still_air", &"full_marks"]


class FakeAds:
	extends Node

	func take_start_credits_bonus() -> int:
		return 0

	func take_mission_retry(_mission_id: StringName) -> int:
		return 0

	func note_match_completed(_play_seconds: int) -> void:
		pass

	func settle_fullscreen() -> void:
		pass

	func maybe_show_interstitial(_placement: StringName) -> bool:
		return false


var _flow: Node
var _progression: Node
var _mains: Array[Node] = []
var _dir: String = ""


func before_test() -> void:
	MenuRig.begin()
	_mains.clear()
	var ads: FakeAds = auto_free(FakeAds.new())
	add_child(ads)
	_flow = auto_free((load("res://game/ui/menu/menu_flow_service.gd") as GDScript).new())
	add_child(_flow)
	_flow.ads = ads
	_flow.switch_to_main = _enter_main
	_flow.switch_to_menu = func() -> Error: return OK
	_dir = "user://test_mission_unlock_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	var save: Node = auto_free((load(SAVE_SCRIPT) as GDScript).new())
	save.call("set_path_override", _dir.path_join("save.cfg"))
	_progression = auto_free((load(SERVICE_SCRIPT) as GDScript).new())
	_progression.call("bind", save, null, null, load(CATALOG) as MissionCatalog)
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
	CommandQueue.clear()
	MenuRig.end()


func _enter_main(main: Node) -> Error:
	_mains.append(main)
	add_child(main)
	return OK


func _book() -> MissionBook:
	return _progression.get(&"missions") as MissionBook


## Ends the running match: the local player surrenders (`win` false) or every other player does.
func _end(win: bool) -> void:
	var runner: MatchRunner = _flow.current_runner()
	var setup: MatchSetup = _flow.current_setup()
	var local: int = setup.local_seat if setup.local_seat != 0 else setup.scenario().local_player
	for player: int in range(1, runner.world.player_count + 1):
		if (player == local) != win:
			CommandQueue.submit(Command.surrender(player))
	runner.run_ticks(2)


func test_chapter_1_opens_in_order_and_its_last_win_earns_the_treadline() -> void:
	var chapter: MissionChapterDef = (load(CATALOG) as MissionCatalog).chapter(1)
	var missions: Array[MissionDef] = chapter.missions
	assert_int(missions.size()).is_equal(chapter.planned)
	for later: MissionDef in missions.slice(1):
		assert_bool(_book().is_unlocked(later.id)).override_failure_message(later.id).is_false()
	assert_int(await _flow.start_mission(missions[0])).is_equal(OK)
	_end(false)  # A loss opens nothing.
	assert_str(_flow.last_summary().outcome).is_equal(MatchSummary.OUTCOME_LOSS)
	assert_bool(_book().is_unlocked(missions[1].id)).is_false()
	assert_object(_flow.next_mission()).is_null()
	assert_int(await _flow.restart()).is_equal(OK)
	for at: int in missions.size():
		var id: StringName = missions[at].id
		var label: String = String(id)
		(
			assert_str(String(_flow.current_setup().mission_id))
			. override_failure_message(label)
			. is_equal(label)
		)
		assert_bool(_book().is_unlocked(id)).override_failure_message(label).is_true()
		(
			assert_bool(_progression.is_earned(CHAPTER_TROPHY))
			. override_failure_message(label)
			. is_false()
		)
		_end(true)
		assert_str(_flow.last_summary().outcome).override_failure_message(label).is_equal(
			MatchSummary.OUTCOME_WIN
		)
		assert_bool(_book().is_won(id)).override_failure_message(label).is_true()
		assert_int(_book().stars(id)).override_failure_message(label).is_greater_equal(1)
		if at + 1 < missions.size():
			var next: MissionDef = _flow.next_mission()  # The result's NEXT MISSION.
			assert_object(next).override_failure_message(label).is_not_null()
			assert_str(String(next.id)).is_equal(String(missions[at + 1].id))
			assert_bool(_book().is_unlocked(next.id)).is_true()
			assert_int(await _flow.start_mission(next)).override_failure_message(label).is_equal(OK)
	assert_object(_flow.next_mission()).is_null()  # The chapter's last mission.
	assert_bool(_progression.is_earned(CHAPTER_TROPHY)).is_true()
	for other: StringName in OTHER_TROPHIES:
		assert_bool(_progression.is_earned(other)).override_failure_message(other).is_false()
