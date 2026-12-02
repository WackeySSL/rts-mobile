extends GdUnitTestSuite
## P733 end to end: the real MenuFlow, the real AdService (the harness's, fake ad backend, real
## AdCaps) and the real result screen. A lost mission, a tap on the retry, the reward: the next
## try's runner starts with the 500 credits, its summary is `assisted`, and the ended try showed no
## interstitial although the caps allowed one. A stale grant (a mission an update removed) never
## switches interstitials off: a skirmish's Back still shows one. A start that fails after it took
## the grant gives it back.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Fixture: GDScript = preload("res://tests/meta/support/mission_fixture.gd")
const FakeAudio: GDScript = preload("res://tests/ui/support/fake_audio.gd")
const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const SKIRMISH: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const DUMMY: String = "res://data/ai/dummy_renew.tres"
const OPEN_INTERSTITIAL: String = "open:post_match"

var _flow: Node
var _h: AdServiceHarness
var _service: Node
var _mains: Array[Node] = []
var _dir: String = ""
var _audio: FakeAudio
var _clock: int = 0
var _refuse_switch: bool = false


func before_test() -> void:
	MenuRig.begin()
	_mains.clear()
	_refuse_switch = false
	_h = AdServiceHarness.new()
	_service = auto_free(_h.make(true))
	add_child(_service)
	# Past the free matches and the play time: the caps would allow an interstitial now.
	AdServiceHarness.play_three_matches(_service)
	_flow = auto_free((load("res://game/ui/menu/menu_flow_service.gd") as GDScript).new())
	add_child(_flow)
	_flow.ads = _service
	_flow.seed_source = func() -> int: return 777
	_flow.switch_to_main = _enter_main
	_flow.switch_to_menu = func() -> Error: return OK
	_dir = "user://test_retry_flow_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	var save: Node = auto_free((load(SAVE_SCRIPT) as GDScript).new())
	save.call("set_path_override", _dir.path_join("save.cfg"))
	var progression: Node = auto_free((load(SERVICE_SCRIPT) as GDScript).new())
	progression.call("bind", save, null, null, _catalog())
	_flow.progression = progression
	_audio = FakeAudio.new()


func after_test() -> void:
	_flow.return_to_menu()
	for main: Node in _mains:
		if is_instance_valid(main):
			remove_child(main)
			main.free()
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	DirAccess.remove_absolute(_dir)
	_audio.free()
	_h.dispose()
	CommandQueue.clear()
	MenuRig.end()


func _enter_main(main: Node) -> Error:
	if _refuse_switch:
		return ERR_CANT_CREATE
	_mains.append(main)
	var screen: ResultScreen = main.get_node("Hud/ResultScreen") as ResultScreen
	screen.flow = _flow
	screen.audio = _audio
	add_child(main)  # The offers are built in the screen's `_ready`.
	screen.retry_factory = func() -> MissionRetryOffer:
		var made: MissionRetryOffer = MissionRetryOffer.new()
		made.use_service(_service)
		made.now_ms = func() -> int: return _clock
		return made
	screen.offer.use_service(_service)
	return OK


## A 1 + 1 catalog whose missions play the skirmish scenario.
func _catalog() -> MissionCatalog:
	var catalog: MissionCatalog = Fixture.catalog(2)
	for chapter: MissionChapterDef in catalog.chapters:
		for def: MissionDef in chapter.missions:
			def.scenario_path = SKIRMISH
			def.opponents = [load(DUMMY) as AiDef]
	return catalog


func _first_mission() -> MissionDef:
	return (_flow.progression.get(&"missions") as MissionBook).catalog.find(&"c1m1")


func _lose() -> void:
	var runner: MatchRunner = _flow.current_runner()
	CommandQueue.submit(Command.surrender(_flow.current_setup().scenario().local_player))
	runner.run_ticks(2)


func _interstitials() -> int:
	return _h.events.count(OPEN_INTERSTITIAL)


func test_loss_tap_reward_starts_the_assisted_try_with_no_interstitial() -> void:
	assert_int(await _flow.start_mission(_first_mission())).is_equal(OK)
	_lose()
	await await_idle_frame()
	var screen: ResultScreen = _mains[0].get_node("Hud/ResultScreen") as ResultScreen
	assert_bool(screen.retry_offer.is_offered()).is_true()
	var counted: int = _service._ledger.completed_matches
	_clock += AdsSettingsDef.load_default().reward_arm_ms
	(screen.retry_offer.get_node("OfferButton") as Button).pressed.emit()
	for frame: int in 20:
		if _mains.size() == 2:
			break
		await await_idle_frame()
	assert_int(_mains.size()).is_equal(2)
	assert_int(_flow.current_runner().bonus_credits).is_equal(500)
	assert_int(_flow.current_setup().bonus_starting_credits).is_equal(500)
	assert_str(String(_service._ledger.retry_mission)).is_empty()  # Taken once.
	assert_int(_service._ledger.completed_matches).is_equal(counted + 1)  # The try counted,
	assert_int(_interstitials()).is_equal(0)  # but no interstitial after the rewarded ad.
	_lose()
	assert_bool(_flow.last_summary().assisted).is_true()


func test_a_stale_grant_never_switches_interstitials_off() -> void:
	assert_bool(_service.grant_mission_retry(&"a_mission_an_update_removed")).is_true()
	var setup: MatchSetup = MatchSetup.new()
	setup.scenario_path = SKIRMISH
	setup.opponents = [load(DUMMY) as AiDef]
	assert_int(await _flow.start_match(setup)).is_equal(OK)
	_lose()
	await _flow.leave_match()
	assert_int(_interstitials()).is_equal(1)


func test_a_start_that_fails_gives_the_taken_grant_back() -> void:
	assert_bool(_service.grant_mission_retry(&"c1m1")).is_true()
	_refuse_switch = true
	assert_int(await _flow.start_mission(_first_mission())).is_equal(ERR_CANT_CREATE)
	assert_str(String(_service._ledger.retry_mission)).is_equal("c1m1")
	assert_int(_service._ledger.retry_credits).is_equal(500)
