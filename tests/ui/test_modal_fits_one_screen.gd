extends GdUnitTestSuite
## The guard that no menu scrolls (plan 2026-12-07-no-scroll-menus, section 3; row NS4), the modal
## half: the pause menu (a skirmish and a mission, always with a consenting fake AdService, so the
## banner shows where it fits), the result screen (a skirmish, a skirmish with the Double XP offer
## and a rank-up across an unlock, a mission won, the worst case of a mission won with the offer
## and the rank-up, a mission lost with the Retry offer), the confirm dialogs of the battle and the
## quit question of the menu stack. They are built on the real battle scene, so the suite calls
## `MenuRig.begin()` and `end()`. The measuring, the profiles and the ratchet are
## `tests/ui/menu/support/menu_fit_cases.gd`'s, as in `tests/ui/menu/test_menu_fits_one_screen.gd`.
## There is no unlock card on the result screen yet (plan row P670, NS21): the rank-up shows its
## "RANK UP" line, and the cases that cross an unlock of `data/meta/progression.tres` (rank 2 opens
## the second map) will show the card in that line when it lands.

const Cases: GDScript = preload("res://tests/ui/menu/support/menu_fit_cases.gd")
const AdBandAsserts: GDScript = preload("res://tests/ui/support/ad_band_asserts.gd")
const FakeAudio: GDScript = preload("res://tests/ui/support/fake_audio.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_menu_flow.gd")
const FakeProgression: GDScript = preload("res://tests/ui/support/fake_progression.gd")
const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const MissionRig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
## A frame count that lets the foot banner place itself ("two frames on", PauseMenu).
const SETTLE_FRAMES: int = 4
const MISSION: StringName = &"c1m1"
const RANKS: Array[int] = [0, 100, 250, 500]
const WIN: Array[int] = [2]
const LOSS: Array[int] = [1]

const PAUSE_CASES: Array[StringName] = [&"pause", &"pause_mission"]
const RESULT_CASES: Array[StringName] = [
	&"result_skirmish", &"result_skirmish_offer", &"result_mission", &"result_worst", &"result_lost"
]
const DIALOG_CASES: Array[StringName] = [&"confirm", &"quit_question"]


## Stands in for MenuFlow in a mission's pause menu (test_mission_pause's).
class FlowStub:
	extends Node
	var runner: MatchRunner = null
	var setup: MatchSetup = null

	func current_runner() -> MatchRunner:
		return runner

	func current_setup() -> MatchSetup:
		return setup

	func mark_surrendered() -> void:
		pass

	func return_to_menu(_screen: StringName = &"") -> void:
		pass

	func score_and_leave(_screen: StringName = &"") -> void:
		pass


var _window_size_before: Vector2i
var _main: Node
var _menu_scene: Control
var _harness: AdServiceHarness
var _service: Node
var _flow: Node
var _stub: FlowStub
var _fake_progression: FakeProgression
var _real_progression: ProgressionScript
var _audio: FakeAudio
var _clock: int = 0


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	_harness = AdServiceHarness.new()


func after_test() -> void:
	_close()
	MenuRig.end()
	CommandQueue.clear()
	UiStateGuard.restore(get_window(), _window_size_before)
	_free_fakes()
	_harness.dispose()


func test_the_pause_menu_of_a_skirmish_and_a_mission_with_the_foot_banner() -> void:
	await _run_all(PAUSE_CASES)


func test_the_result_screen_after_a_skirmish_a_mission_and_the_worst_case() -> void:
	await _run_all(RESULT_CASES)


func test_the_confirm_dialogs_and_the_quit_question() -> void:
	await _run_all(DIALOG_CASES)


## Every modal case of the table is run by a group above, and no other.
func test_every_modal_case_of_the_table_is_in_a_group() -> void:
	var have: Array[StringName] = PAUSE_CASES + RESULT_CASES + DIALOG_CASES
	var wanted: Array[StringName] = Cases.ids(Cases.MODAL)
	have.sort()
	wanted.sort()
	assert_array(have).is_equal(wanted)


func _run_all(ids: Array[StringName]) -> void:
	for id: StringName in ids:
		await _run(id)


## The case at every profile, then the ratchet.
func _run(id: StringName) -> void:
	var found: Array[String] = []
	var profiles: Dictionary[StringName, UiMetrics] = Cases.profiles()
	for profile_name: StringName in profiles:
		var profile: UiMetrics = profiles[profile_name]
		UiScale.set_override(profile)
		get_window().size = profile.window_size
		await await_idle_frame()
		found.append_array(await _at(id, "%s @ %s" % [id, profile_name]))
		_close()
		_free_fakes()
		UiScale.clear_override()
	assert_str(Cases.verdict(id, found)).is_empty()


func _at(id: StringName, label: String) -> Array[String]:
	var out: Array[String] = []
	match id:
		&"pause", &"pause_mission":
			out = await _pause(id, label)
		&"confirm":
			out = await _confirms(label)
		&"quit_question":
			out = await _quit(label)
		_:
			out = await _result(id, label)
	return out


func _labelled(label: String, found: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for line: String in found:
		out.append("%s: %s" % [label, line])
	return out


# ---- The pause menu. ----


## The pause menu open over the battle with a consenting service: measured, and where the banner
## shows every button is 16 dp above it. A mission's also opens its leave question.
func _pause(id: StringName, label: String) -> Array[String]:
	_service = _make_service(true)
	_main = auto_free(await MatchRig.open(self))
	var menu: PauseMenu = _main.get_node("Hud/PauseMenu")
	menu.ad_service = _service
	var feed: HudStateFeed = _main.get_node("Hud/HudStateFeed") as HudStateFeed
	if id == &"pause_mission":
		_mission_pause(menu)
		var shown: MatchSnapshot = _rig_snapshot()
		var runner: MatchRunner = _main.get_node("MatchRunner")
		shown.match_serial = runner.snapshot.match_serial  # A new serial would reset the unfolds.
		runner.snapshot = shown
		feed.state.open(HudState.Unfold.PAUSE)
	else:
		# A skirmish plays a generated map (P698): the card shows the landscape and, at its foot,
		# the map code; the longest landscape name and the largest size.
		(_main.get_node("MatchRunner") as MatchRunner).map_spec = MapGen.spec_for(31, &"map_2", 64)
		_main.get_node("Hud/EconomyPill").menu_pressed.emit()
	await Cases.frames(SETTLE_FRAMES)
	assert_bool(menu.visible).override_failure_message(label + ": the menu did not open").is_true()
	var found: Array[String] = Cases.find(menu)
	found.append_array(Cases.banner_problems(menu, AdBandAsserts.strip_of(_service)))
	if id == &"pause_mission":
		var leave: ConfirmDialog = menu._exit_dialog
		leave.open()
		await Cases.frames(SETTLE_FRAMES)
		found.append_array(Cases.find(leave))
		leave.close()
	return _labelled(label, found)


## The battle scene's flow and scenario for a mission, as `test_mission_pause.gd` sets them up.
func _mission_pause(menu: PauseMenu) -> void:
	_stub = FlowStub.new()
	add_child(_stub)
	var runner: MatchRunner = _main.get_node("MatchRunner")
	_stub.runner = runner
	_stub.setup = MatchSetup.new()
	_stub.setup.mission_id = MISSION
	menu.menu_flow = _stub
	var scenario: ScenarioDef = runner.scenario.duplicate()
	scenario.mission = MissionRig.mission()
	runner.scenario = scenario


func _rig_snapshot() -> MatchSnapshot:
	var world: World = World.from_scenario(
		MissionRig.scenario(), DetRandom.create(1, DetRandom.STREAM_SIM)
	)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	return snap


# ---- The dialogs. ----


## Every ConfirmDialog of the battle scene (the pause menu's three and the sell question), opened
## one by one.
func _confirms(label: String) -> Array[String]:
	_main = auto_free(await MatchRig.open(self))
	var found: Array[String] = []
	var dialogs: Array[Node] = _main.find_children("*", "ConfirmDialog", true, false)
	assert_int(dialogs.size()).override_failure_message(label + ": no dialogs").is_greater(0)
	for node: Node in dialogs:
		var dialog: ConfirmDialog = node as ConfirmDialog
		dialog.open()
		await Cases.frames(SETTLE_FRAMES)
		found.append_array(_labelled("%s %s" % [label, dialog.name], Cases.find(dialog)))
		dialog.close()
	return found


## The menu stack's question at the root: "QUIT TREADLINE?" with its two answers.
func _quit(label: String) -> Array[String]:
	_menu_scene = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu_scene)
	var stack: MenuStack = _menu_scene.get_node("MenuStack") as MenuStack
	stack.slide_ms = 0
	stack.push(MenuScreen.new())
	await Cases.frames(SETTLE_FRAMES)
	var question: ConfirmDialog = stack._quit
	question.open()
	await Cases.frames(SETTLE_FRAMES)
	assert_bool(question.visible).override_failure_message(label).is_true()
	return _labelled(label, Cases.find(question))


# ---- The result screen. ----


## The battle ended on the case's scenario and the screen wired to fakes (and, for the worst case
## and the skirmish with an offer, a real Progression and the harness's service, so the Double XP
## offer shows and the award crosses rank 2's unlock). Measured after the match ends.
func _result(id: StringName, label: String) -> Array[String]:
	var mission: bool = id != &"result_skirmish" and id != &"result_skirmish_offer"
	var offer: bool = id == &"result_skirmish_offer" or id == &"result_worst"
	var lost: bool = id == &"result_lost"
	_service = _make_service(true)
	var before_add: Callable = _use_rig if mission else Callable()
	_main = auto_free(await MatchRig.open(self, MatchRig.DERRICK, 1, before_add))
	var screen: ResultScreen = _main.get_node("Hud/ResultScreen")
	_wire(screen, id, mission, offer, lost)
	MatchRig.end(_main, LOSS if lost else WIN)
	await Cases.frames(SETTLE_FRAMES)
	assert_bool(screen.visible).override_failure_message(label + ": no result").is_true()
	if offer:
		assert_bool(screen.offer.is_offered()).override_failure_message(label).is_true()
	if lost:
		assert_bool(screen.retry_offer.is_offered()).override_failure_message(label).is_true()
	return _labelled(label, Cases.find(screen))


func _wire(screen: ResultScreen, id: StringName, mission: bool, offer: bool, lost: bool) -> void:
	var flow: FakeFlow = FakeFlow.new()
	_flow = flow
	flow.runner = _main.get_node("MatchRunner")
	flow.setup = MatchSetup.new()
	_audio = FakeAudio.new()
	screen.flow = flow
	screen.audio = _audio
	screen.rank_xp = PackedInt32Array(RANKS)
	if mission:
		flow.setup.mission_id = MISSION
		flow.mission = MissionDef.new()
		flow.mission.id = MISSION
		flow.summary = MatchSummary.new()
		flow.summary.captives_rescued = 2
		if not lost:
			flow.next = MissionDef.new()
			flow.next.id = &"c1m2"
	if offer:
		_real_progression = ProgressionScript.new()
		_real_progression.bind(_harness.save_service(), null)
		var summary: MatchSummary = MatchSummary.new()
		summary.outcome = MatchSummary.OUTCOME_WIN
		summary.level = &"normal"
		flow.award = _real_progression.award_match(summary)  # 100 XP: rank 1 to 2, a new unlock.
		screen.progression = _real_progression
		screen.offer.use_service(_service)
		screen.offer.now_ms = func() -> int: return _clock
	else:
		_fake_progression = FakeProgression.new()
		_fake_progression.total = 300
		screen.progression = _fake_progression
		if not lost:
			flow.award = XpAward.new()
			flow.award.base_xp = 100 if id == &"result_skirmish" else 150
	if mission and not lost:
		flow.award.stars = 2
		flow.award.new_stars = 1
	if lost:
		screen.retry_factory = func() -> MissionRetryOffer:
			var made: MissionRetryOffer = MissionRetryOffer.new()
			made.use_service(_service)
			made.now_ms = func() -> int: return _clock
			return made
		screen.offer.use_service(_service)


static func _use_rig(main: Node) -> void:
	(main.get_node("MatchRunner") as MatchRunner).scenario = MissionRig.scenario()


# ---- Shared. ----


## A fresh service on the fake backend; its strip stays (`fake_auto_close` off), so the banner
## rule has something to measure against.
func _make_service(consent: bool) -> Node:
	if is_instance_valid(_service):
		_service.free()
	var made: Node = _harness.make(consent)
	made.fake_auto_close = false
	add_child(made)
	return made


func _free_fakes() -> void:
	for node: Node in [_flow, _stub, _fake_progression, _real_progression, _audio, _service]:
		if is_instance_valid(node):
			node.free()
	_service = null
	_flow = null
	_stub = null
	_fake_progression = null
	_real_progression = null
	_audio = null


func _close() -> void:
	if is_instance_valid(_main):
		_main.free()
	_main = null
	if is_instance_valid(_menu_scene):
		remove_child(_menu_scene)
		_menu_scene.free()
	_menu_scene = null
