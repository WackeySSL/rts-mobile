extends GdUnitTestSuite
## MissionHost on the real battle scene with the P701 rig's mission (plan row P710a, review
## round 1): it adds the card only to a mission the flow built (not a lesson, not a dev route),
## right after HudStateFeed, so every HUD control and modal stands over it and takes its taps
## first. With the card open, the pause menu opens over it, hides it, and a tap on RESUME's centre
## presses RESUME.

const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")


class FlowStub:
	extends Node
	var runner: MatchRunner = null
	var setup: MatchSetup = null

	func current_runner() -> MatchRunner:
		return runner

	func current_setup() -> MatchSetup:
		return setup


var _window_size_before: Vector2i
var _main: Node
var _flow: FlowStub


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()
	CommandQueue.clear()


## Only a mission the flow built gets the card: not a lesson's setup, not another runner's.
func test_attach_only_to_the_flows_mission() -> void:
	await _open_main(ScreenSizes.PORTRAIT[1])
	_flow.setup.lesson_id = &"basics"
	assert_object(MissionHost.attach(_main, _flow)).is_null()
	_flow.setup.lesson_id = &""
	_flow.runner = null
	assert_object(MissionHost.attach(_main, _flow)).is_null()
	_flow.runner = _main.get_node("MatchRunner")
	_flow.setup.mission_id = &""
	assert_object(MissionHost.attach(_main, _flow)).is_null()
	_flow.setup.mission_id = &"c1m1"
	var card: MissionCard = MissionHost.attach(_main, _flow)
	assert_object(card).is_not_null()
	var feed: Node = _main.get_node("Hud/HudStateFeed")
	assert_int(card.get_index()).is_equal(feed.get_index() + 1)
	for part: String in ["GhostControls", "CarryControls", "PauseMenu", "ResultScreen"]:
		assert_int(_main.get_node("Hud/" + part).get_index()).is_greater(card.get_index())
	assert_object(card.controller).is_not_null()  # The convoy's line (P710b).
	# B22: the fold count reads the match's CoverClock.
	var cover: CoverClock = _main.find_children("*", "CoverClock", true, false)[0] as CoverClock
	assert_object(card.clock.get_object()).is_same(cover)
	assert_str(String(card.clock.get_method())).is_equal("now_ms")


## At the six sizes: the card open, then the pause menu: the card hides and a tap on RESUME's
## centre presses it (the menu closes).
func test_resume_takes_its_tap_with_the_card_open() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		var label: String = str(size)
		await _open_main(size)
		var card: MissionCard = MissionHost.attach(_main, _flow)
		await _frames(4)
		assert_bool(card.is_open()).override_failure_message(label).is_true()
		var state: HudState = (_main.get_node("Hud/HudStateFeed") as HudStateFeed).state
		state.open(HudState.Unfold.PAUSE)
		await _frames(4)
		assert_bool(card.visible).override_failure_message(label).is_false()
		var resume: Button = _main.find_child("ResumeButton", true, false) as Button
		_click(resume.get_global_rect().get_center())
		await _frames(2)
		assert_bool(state.is_open(HudState.Unfold.PAUSE)).override_failure_message(label).is_false()
		await _frames(2)
		assert_bool(card.visible).override_failure_message(label).is_true()
		_main.free()
		await await_idle_frame()


func _open_main(size: Vector2i) -> void:
	get_window().size = size
	await await_idle_frame()
	_main = auto_free(await MatchRig.open(self, MatchRig.DERRICK, 1, _use_rig))
	if _flow == null or not is_instance_valid(_flow):
		_flow = auto_free(FlowStub.new())
		add_child(_flow)
	_flow.runner = _main.get_node("MatchRunner")
	_flow.setup = MatchSetup.new()
	_flow.setup.mission_id = &"c1m1"
	(_main.get_node("Hud/PauseMenu") as PauseMenu).menu_flow = _flow


## The rig's mission in place of the skirmish (its own map and spawns), before the scene starts.
static func _use_rig(main: Node) -> void:
	(main.get_node("MatchRunner") as MatchRunner).scenario = Rig.scenario()


func _click(at: Vector2) -> void:
	var window_px: Vector2 = get_viewport().get_final_transform() * at
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = window_px
		event.global_position = window_px
		get_window().push_input(event)


func _frames(count: int) -> void:
	for i: int in count:
		await await_idle_frame()
