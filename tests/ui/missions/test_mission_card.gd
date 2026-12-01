extends GdUnitTestSuite
## The objective card (plan row P710a, ADR 0056 section 14) on the P701 rig: five objectives (kill,
## hold hidden, keep, visit bonus, collect) and two messages; a fake clock. It docks where
## `GuideDock.place` puts the tutorial card and its tab is a 48 dp square, at the six sizes in both
## orientations; it unfolds on the start, a state change and a message, folds after `card_fold_ms`
## or a tap on the tab, and writes a label only when its text changes.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const TOLERANCE_PX: float = 1.0

var _runner: MatchRunner
var _card: MissionCard
var _now: int = 0
var _world: World


func before_test() -> void:
	_now = 0
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Rig.scenario()
	_world = World.from_scenario(_runner.scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
	_publish()


func after_test() -> void:
	if is_instance_valid(_card):
		_card.free()
	UiScale.clear_override()


func _publish() -> void:
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(_world, null)
	_runner.snapshot = snap


func _open(size: Vector2i = ScreenSizes.LANDSCAPE[0]) -> void:
	var profile: UiMetrics = _profile(size)
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_card = MissionCard.new()
	_card.runner = _runner
	_card.clock = func() -> int: return _now
	_card.reduced = true
	add_child(_card)
	await await_idle_frame()
	_card.refresh()


func _profile(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	return null


## At the six sizes: the card stands inside the tutorial's dock, beside its 48 dp tab.
func test_the_card_docks_like_the_tutorial_card_at_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(size)
		var dp: float = UiScale.base_px_per_dp()
		var dock: Rect2 = _card.dock.dock
		assert_bool(GuideDock.has_room(dock, dp)).override_failure_message(str(size)).is_true()
		var tab: Rect2 = _card.tab_rect()
		assert_float(tab.size.x).is_equal_approx(48.0 * dp, TOLERANCE_PX)
		assert_float(tab.size.y).is_equal_approx(48.0 * dp, TOLERANCE_PX)
		(
			assert_bool(dock.grow(TOLERANCE_PX).encloses(tab))
			. override_failure_message(str(size))
			. is_true()
		)
		await await_idle_frame()
		await await_idle_frame()
		var card: Rect2 = _card.card_rect()
		assert_bool(card.has_area()).is_true()
		# As tall as its lines (not the dock, not the screen), and inside the dock.
		(
			assert_bool(dock.grow(TOLERANCE_PX).encloses(card))
			. override_failure_message(str(size))
			. is_true()
		)
		assert_float(card.size.y).is_less(dock.size.y)
		assert_float(card.position.x).is_equal_approx(dock.position.x, TOLERANCE_PX)
		assert_bool(card.intersects(tab)).override_failure_message(str(size)).is_false()
		_card.free()


## The start unfolds it with the tab's "0/2"; it folds after card_fold_ms; a tap on the tab opens
## and closes it; a state change and a message unfold it again.
func test_fold_and_unfold() -> void:
	await _open()
	assert_bool(_card.is_open()).is_true()
	assert_str(_card.tab_text()).is_equal("0/2")
	_now = _card.settings.card_fold_ms
	_card.refresh()
	assert_bool(_card.is_open()).is_false()
	_card._on_tab()
	assert_bool(_card.is_open()).is_true()
	_card._on_tab()
	assert_bool(_card.is_open()).is_false()
	_world.mission_obj_state[0] = MissionObjectiveDef.State.DONE
	_world.tick = 3
	_publish()
	_card.refresh()
	assert_bool(_card.is_open()).is_true()
	assert_str(_card.tab_text()).is_equal("1/2")
	assert_object(_card.line_glyph(0)).is_equal(load("res://assets/art/svg/icons/glyph_check.svg"))
	_now += _card.settings.card_fold_ms
	_card.refresh()
	assert_bool(_card.is_open()).is_false()
	_world.mission_msg_id[0] = 1
	_world.mission_msg_tick[0] = 6
	_world.tick = 6
	_publish()
	_card.refresh()
	assert_bool(_card.is_open()).is_true()
	assert_str(_card.message_text()).contains("mission.test.wave")


## A hidden objective has no line; text is written only when it changes, not per tick.
func test_text_is_written_only_on_change() -> void:
	await _open()
	assert_bool((_card.find_child("Card", true, false) as Control).visible).is_true()
	var writes: int = _card.writes
	for tick: int in range(1, 6):
		_world.tick = tick
		_publish()
		_card.refresh()
	assert_int(_card.writes).is_equal(writes)
	_world.mission_obj_progress[0] = 5
	_world.tick = 9
	_publish()
	_card.refresh()
	assert_int(_card.writes).is_equal(writes + 1)  # kill: "0 left" became "5 left".


## Without a mission the card is hidden.
func test_no_mission_no_card() -> void:
	_runner.scenario = null
	_world = World.new()
	_publish()
	await _open()
	assert_bool(_card.visible).is_false()


## A tap on a convoy row (P710b) puts "This convoy drives itself." on the top line and opens the
## card; a tap on another own row does nothing; the fold brings the newest message back.
func test_a_convoy_tap_shows_the_convoys_line() -> void:
	_world.mission_msg_id[0] = 1
	_world.mission_msg_tick[0] = 0
	_publish()
	_runner.snapshot.mission_locked_ids = PackedInt32Array([4, 9])
	await _open()
	var controller: PlayerController = auto_free(PlayerController.new())
	_card.controller = controller
	var signed: String = _card.message_text()
	assert_str(signed).contains("mission.test.wave")
	_now = _card.settings.card_fold_ms
	_card.refresh()
	assert_bool(_card.is_open()).is_false()
	controller.unit_tapped.emit(5)
	controller.unit_tapped.emit(-1)
	assert_bool(_card.is_open()).is_false()
	controller.unit_tapped.emit(9)
	assert_bool(_card.is_open()).is_true()
	assert_str(_card.message_text()).is_equal("This convoy drives itself.")
	_card._on_tab()
	_card._on_tab()
	assert_str(_card.message_text()).is_equal(signed)
