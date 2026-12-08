extends GdUnitTestSuite
## The pause menu in a mission (plan row P710b, ADR 0056 sections 13 and 14) on the real battle
## scene with the P701 rig's mission (five objectives, one hidden at the start): the card reads
## MISSION and lists every objective not hidden, each with its glyph and its state word; Exit reads
## LEAVE (NS20: the short word of its row), asks "LEAVE THE MISSION?" / "It starts over next
## time." and lands on the Missions screen through `return_to_menu` (no award: the scoring path is
## never called); a skirmish keeps
## its own words. The one banner of the battle (Michael, 2026-11-05) stays at least 16 dp from every
## button at the six sizes in both orientations with the checklist in the card, and is gone while
## the leave question stands.

const AdBandAsserts: GDScript = preload("res://tests/ui/support/ad_band_asserts.gd")
const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const POLICY_GAP_DP: float = 16.0
const MISSION: StringName = &"c1m1"


class FlowStub:
	extends Node
	var runner: MatchRunner = null
	var setup: MatchSetup = null
	var left: Array[StringName] = []
	var scored: int = 0

	func current_runner() -> MatchRunner:
		return runner

	func current_setup() -> MatchSetup:
		return setup

	func mark_surrendered() -> void:
		pass

	func return_to_menu(screen: StringName = &"") -> void:
		left.append(screen)

	func score_and_leave(_screen: StringName = &"") -> void:
		scored += 1


var _window_size_before: Vector2i
var _main: Node
var _menu: PauseMenu
var _state: HudState
var _flow: FlowStub
var _harness: RefCounted
var _service: Node


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()
	if _harness != null:
		_harness.dispose()
		_harness = null


## Every objective not hidden is a line with its glyph and words; the hidden one has none.
func test_the_card_lists_the_missions_objectives() -> void:
	await _open_main(ScreenSizes.LANDSCAPE[0])
	await _open_menu()
	assert_str(_menu._kicker.text).is_equal("MISSION")
	assert_bool(_menu._objective_row.visible).is_false()
	var list: MissionPause = _menu._mission
	assert_bool(_menu.visible and list.list.visible).is_true()
	assert_str(list.line_text(0)).contains("mission.test.kill")  # No words for the rig's keys.
	assert_str(list.line_text(2)).ends_with(" left")  # keep: the own squad.
	assert_str(list.line_text(1)).is_equal("")  # "hold" starts hidden.
	assert_object(list.line_glyph(1)).is_null()
	assert_str(list.line_text(3)).starts_with("BONUS · ")
	assert_object(list.line_glyph(3)).is_equal(load("res://assets/art/svg/icons/glyph_star.svg"))
	# A settled objective reads its state word and the check on the next open.
	_state.close(HudState.Unfold.PAUSE)
	var snap: MatchSnapshot = _rig_snapshot()
	snap.mission_obj_state[0] = MissionObjectiveDef.State.DONE
	await _open_menu(snap)
	assert_str(list.line_text(0)).starts_with("DONE · ")
	assert_object(list.line_glyph(0)).is_equal(load("res://assets/art/svg/icons/glyph_check.svg"))
	assert_int(list.list.get_child_count()).is_equal(5)  # Made once, written again.


## Leave asks with the mission's words and lands on the Missions screen; nothing is scored.
func test_leave_asks_and_ends_the_try_on_the_missions_screen() -> void:
	await _open_main(ScreenSizes.LANDSCAPE[0])
	await _open_menu()
	var exit: Button = _menu.find_child("ExitButton", true, false) as Button
	assert_str(exit.text).is_equal("LEAVE")
	exit.pressed.emit()
	var dialog: ConfirmDialog = _open_dialog()
	assert_object(dialog).is_not_null()
	var words: PackedStringArray = _labels(dialog)
	assert_array(Array(words)).contains(["LEAVE THE MISSION?", "It starts over next time."])
	assert_str((dialog.find_child("YesButton", true, false) as Button).text).is_equal("LEAVE")
	assert_array(_flow.left).is_empty()
	dialog.find_child("YesButton", true, false).pressed.emit()
	assert_array(_flow.left).is_equal([MenuRoutes.MISSIONS])
	assert_int(_flow.scored).is_equal(0)


## A skirmish after a mission reads its own words again (the dialog's words are set on each open).
func test_a_skirmish_keeps_its_own_exit_words() -> void:
	await _open_main(ScreenSizes.LANDSCAPE[0])
	_flow.setup = MatchSetup.new()
	await _open_menu()
	assert_str(_menu._kicker.text).is_equal("SKIRMISH")
	assert_bool(_menu._mission.list.visible).is_false()
	var exit: Button = _menu.find_child("ExitButton", true, false) as Button
	assert_str(exit.text).is_equal("EXIT")
	exit.pressed.emit()
	var words: PackedStringArray = _labels(_open_dialog())
	assert_array(Array(words)).contains(["EXIT TO MENU?", "You lose this match."])
	_open_dialog().find_child("YesButton", true, false).pressed.emit()
	assert_array(_flow.left).is_equal([&""])


## At the six sizes in both orientations: upright, a banner that shows stands at least 16 dp under
## every button with the checklist in the card, and none shows under the leave question; sideways
## none shows at all.
func test_the_banner_keeps_its_gap_with_the_checklist_and_the_leave_question() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		var label: String = str(size)
		await _open_main(size)
		await _open_menu()
		await _settle()
		var bands: Array[Node] = _main.find_children("*", "AdBannerBand", true, false)
		if size.y > size.x:
			# The checklist leaves the foot free: the banner shows, its gap kept.
			assert_array(bands).override_failure_message(label).has_size(1)
			assert_bool((bands[0] as Control).visible).override_failure_message(label).is_true()
			_assert_clear_of_buttons(label)
		else:
			assert_array(bands).override_failure_message(label).is_empty()
		(_menu.find_child("ExitButton", true, false) as Button).pressed.emit()
		await _settle()
		(
			assert_array(_main.find_children("*", "AdBannerBand", true, false))
			. override_failure_message(label)
			. is_empty()
		)
		_main.free()
		await await_idle_frame()


## The banner strip's top is at least 16 dp under every visible button of the menu.
func _assert_clear_of_buttons(label: String) -> void:
	var strip: Control = AdBandAsserts.strip_of(_service)
	assert_object(strip).override_failure_message(label).is_not_null()
	var strip_top: float = strip.get_global_rect().position.y
	for node: Node in _menu.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if not button.is_visible_in_tree():
			continue
		var air: float = strip_top - button.get_global_rect().end.y
		assert_float(air).override_failure_message("%s %s" % [label, button.name]).is_greater_equal(
			UiScale.dp(POLICY_GAP_DP) - 0.01
		)


## The battle scene at `size`, the menu wired to the fake flow (a mission's setup) and the fake ad
## service, the scenario given the rig's mission (read by the menu only; the sim runs the skirmish).
func _open_main(size: Vector2i) -> void:
	get_window().size = size
	await await_idle_frame()
	if _harness != null:
		_harness.dispose()
		remove_child(_service)
		_service.free()
	_harness = (load("res://tests/ads/ad_service_harness.gd") as GDScript).new()
	_service = auto_free(_harness.make(true))
	_service.fake_auto_close = false
	add_child(_service)
	_main = auto_free(await MatchRig.open(self))
	_menu = _main.get_node("Hud/PauseMenu")
	_menu.ad_service = _service
	_state = (_main.get_node("Hud/HudStateFeed") as HudStateFeed).state
	if _flow == null or not is_instance_valid(_flow):
		_flow = auto_free(FlowStub.new())
		add_child(_flow)
	_flow.left.clear()
	var runner: MatchRunner = _main.get_node("MatchRunner")
	_flow.runner = runner
	_flow.setup = MatchSetup.new()
	_flow.setup.mission_id = MISSION
	_menu.menu_flow = _flow
	var scenario: ScenarioDef = runner.scenario.duplicate()
	scenario.mission = Rig.mission()
	runner.scenario = scenario


## Opens the menu over `snap` (the rig's mission at its start when null).
func _open_menu(snap: MatchSnapshot = null) -> void:
	var runner: MatchRunner = _main.get_node("MatchRunner")
	var shown: MatchSnapshot = snap if snap != null else _rig_snapshot()
	shown.match_serial = runner.snapshot.match_serial  # A new serial would reset the unfolds.
	runner.snapshot = shown
	_state.open(HudState.Unfold.PAUSE)
	await await_idle_frame()


func _rig_snapshot() -> MatchSnapshot:
	var world: World = World.from_scenario(
		Rig.scenario(), DetRandom.create(1, DetRandom.STREAM_SIM)
	)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	return snap


func _open_dialog() -> ConfirmDialog:
	for dialog: Node in _menu.find_children("*", "ConfirmDialog", true, false):
		if (dialog as ConfirmDialog).visible:
			return dialog as ConfirmDialog
	return null


func _labels(root: Node) -> PackedStringArray:
	var words: PackedStringArray = PackedStringArray()
	for node: Node in root.find_children("*", "Label", true, false):
		words.append((node as Label).text)
	return words


func _settle() -> void:
	for i: int in 4:
		await await_idle_frame()
