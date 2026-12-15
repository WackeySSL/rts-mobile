extends GdUnitTestSuite
## The Hold order of the command bar (plan row P299, ADR 0037 section 15) in the main scene: it
## shows for units only, beside Stop, at least 56 x 48 dp, whole inside the bar and the bar inside
## the safe area at the six sizes and on every UiProfiles profile (the smallest phone, turned and
## with its cutout, included). A tap sends one STANCE with the selected units: hold when not all of
## them hold, normal when all do; it buzzes and keeps the selection. It is lit (the toggle's plate)
## while every selected own unit holds, from the published snapshot's `stance`, and a chip's shield
## shows while every selected unit of its type holds.
## While a mode runs, an order that does not fit the frozen room waits until the mode ends: on a
## narrow upright phone that is Hold in the strike aim (the lead, 2026-12-14); Stop stays.
## Own: light tank 1 and 2, rifle squad 3, Turbine Hall 4, Deep Bore 6, HQ vehicle 7; enemy
## Headquarters 5.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const TouchEvents: GDScript = preload("res://tests/support/touch_events.gd")
const TANK: int = 1
const TANK_2: int = 2
const SQUAD: int = 3
const HALL: int = 4
const BORE: int = 6  ## The strike building.
const VEHICLE: int = 7  ## An own HQ vehicle.
const SPAWNS: Array[Array] = [
	[1, "light_tank", 14, 14],
	[1, "light_tank", 15, 14],
	[1, "rifle_squad", 12, 14],
	[1, "power_plant", 8, 8],
	[2, "renew_hq", 20, 20],
	[1, "fossil_strike", 4, 12],
	[1, "fossil_hq_vehicle", 16, 16],
]

var _window_size_before: Vector2i
var _main: Node2D
var _controller: PlayerController
var _bar: CommandBar
var _runner: MatchRunner
var _sent: Array[Command] = []
var _buzzes: int = 0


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


func test_hold_shows_for_units_only_beside_stop_at_the_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(size, null)
		var why: String = str(size)
		await _select([TANK, SQUAD])
		assert_bool(_hold().is_visible_in_tree()).override_failure_message(why).is_true()
		assert_bool(_stop().is_visible_in_tree()).override_failure_message(why).is_true()
		_assert_whole(why)
		await _select([HALL])
		assert_bool(_hold().visible).override_failure_message(why).is_false()
		await _select([])
		assert_bool(_hold().visible).override_failure_message(why).is_false()


func test_hold_is_whole_in_the_bar_on_every_profile() -> void:
	var profiles: Array[UiMetrics] = []
	profiles.append_array(UiProfiles.all().values())
	profiles.append_array(UiProfiles.portrait().values())
	profiles.append_array(UiProfiles.notch_design().values())
	profiles.append_array(UiProfiles.smallest_phone().values())
	for metrics: UiMetrics in profiles:
		await _open(metrics.window_size, metrics)
		await _select([TANK, TANK_2, SQUAD])
		var why: String = "%s %s" % [metrics.os_name, metrics.window_size]
		assert_bool(_hold().is_visible_in_tree()).override_failure_message(why).is_true()
		_assert_whole(why)


func test_a_tap_sets_all_to_hold_then_all_back_and_the_toggle_follows_the_snapshot() -> void:
	await _open(ScreenSizes.ALL[0], null)
	await _select([TANK, SQUAD])
	assert_bool(_hold().button_pressed).is_false()
	_tap(_hold())
	assert_int(_sent.size()).is_equal(1)
	assert_int(_sent[0].type).is_equal(Command.Type.STANCE)
	assert_array(_sent[0].payload).is_equal(PackedInt32Array([1]))
	assert_array(_sent[0].unit_ids).is_equal(PackedInt32Array([TANK, SQUAD]))
	assert_int(_buzzes).is_equal(1)
	assert_array(_controller.selection.selected).is_equal(PackedInt32Array([TANK, SQUAD]))
	await _publish({TANK: 1, SQUAD: 1})  # The sim took it: both hold.
	assert_bool(_hold().button_pressed).is_true()
	assert_str(_hold().theme_type_variation).is_equal(CommandBar.LIT_PLATE)
	_sent.clear()
	_tap(_hold())  # All hold: the tap sets them back to normal.
	assert_int(_sent.size()).is_equal(1)
	assert_array(_sent[0].payload).is_equal(PackedInt32Array([0]))
	await _publish({TANK: 1, SQUAD: 0})  # One holds, one does not: not lit, a tap holds all.
	assert_bool(_hold().button_pressed).is_false()
	_sent.clear()
	_tap(_hold())
	assert_array(_sent[0].payload).is_equal(PackedInt32Array([1]))


## The worker publishes a snapshot a tick or two behind the tap: until it shows the STANCE the
## toggle keeps the tap's state (no blink off), and a second tap in that window sends the other
## state, not the same one again (lens 2). A STANCE that never lands lets go after
## `HOLD_PENDING_TICKS`.
func test_the_toggle_keeps_the_taps_state_until_the_snapshot_catches_up() -> void:
	await _open(ScreenSizes.ALL[0], null)
	await _select([TANK, SQUAD])
	_tap(_hold())
	assert_array(_sent[0].payload).is_equal(PackedInt32Array([1]))
	await _publish({TANK: 0, SQUAD: 0})  # The snapshot from before the STANCE landed.
	assert_bool(_hold().button_pressed).override_failure_message("blinked off").is_true()
	_tap(_hold())  # A second tap in that window: back to normal, not hold again.
	assert_int(_sent.size()).is_equal(2)
	assert_array(_sent[1].payload).is_equal(PackedInt32Array([0]))
	await _publish({TANK: 1, SQUAD: 1})  # The first STANCE lands; the second is still on its way.
	assert_bool(_hold().button_pressed).is_false()
	await _publish({TANK: 0, SQUAD: 0}, 2)  # The second lands: the snapshot agrees, the tap lets go.
	assert_bool(_hold().button_pressed).is_false()
	_sent.clear()
	_tap(_hold())
	assert_array(_sent[0].payload).is_equal(PackedInt32Array([1]))
	await _publish({TANK: 0, SQUAD: 0}, 1)  # A tick on, agreeing by chance with nothing: still lit.
	assert_bool(_hold().button_pressed).is_true()
	await _publish({TANK: 0, SQUAD: 0}, CommandBar.HOLD_PENDING_TICKS + 1)  # Never landed.
	assert_bool(_hold().button_pressed).override_failure_message("stuck lit").is_false()


## An HQ vehicle setting up takes no STANCE (the sim's `_own_rows` skips it): with tanks that hold
## the toggle is lit, a tap sends normal, and the vehicle's chip shows no shield.
func test_an_hq_vehicle_setting_up_does_not_count() -> void:
	await _open(ScreenSizes.ALL[0], null)
	var snap: MatchSnapshot = _runner.snapshot
	var row: int = snap.index_of(VEHICLE)
	snap.deploy_cell[row] = 5
	snap.ready_tick[row] = snap.tick + 30
	await _select([TANK, TANK_2, VEHICLE])
	await _publish({TANK: 1, TANK_2: 1, VEHICLE: 0})
	assert_bool(_hold().button_pressed).is_true()
	assert_int(_shields()).is_equal(1)  # The tanks' chip only.
	_tap(_hold())
	assert_array(_sent[0].payload).is_equal(PackedInt32Array([0]))


func test_the_chip_shows_a_shield_while_every_selected_unit_of_its_type_holds() -> void:
	await _open(ScreenSizes.ALL[0], null)
	await _select([TANK, TANK_2, SQUAD])
	assert_int(_shields()).is_equal(0)
	await _publish({TANK: 1, TANK_2: 1, SQUAD: 0})
	assert_int(_shields()).is_equal(1)  # The tanks' chip only.
	await _publish({TANK: 1, TANK_2: 0, SQUAD: 1})
	assert_int(_shields()).is_equal(1)  # The squad's chip only: one tank does not hold.
	await _select([HALL])
	assert_int(_shields()).is_equal(0)  # A building never holds.


func test_hold_waits_out_the_strike_aim_where_the_frozen_bar_has_no_room() -> void:
	var waited: int = 0
	for name: StringName in [&"web_phone_portrait", &"android_6in"]:
		var metrics: UiMetrics = UiProfiles.by_name(name)
		await _open(metrics.window_size, metrics)
		await _select([TANK])
		assert_bool(_hold().is_visible_in_tree()).override_failure_message(str(name)).is_true()
		var aim: StrikeAim = _main.get_node("StrikeAim")
		var snap: MatchSnapshot = _runner.snapshot
		snap.ready_tick[snap.index_of(BORE)] = snap.tick + 1
		aim.refresh()
		assert_bool(aim.begin()).override_failure_message(str(name)).is_true()
		await _select([TANK, SQUAD])  # A selection during the aim: the bar keeps its room.
		var why: String = "%s in the aim" % name
		assert_bool(_stop().is_visible_in_tree()).override_failure_message(why).is_true()
		var bar: Rect2 = _bar.get_global_rect().grow(0.5)
		for button: Button in [_stop(), _hold()]:
			if button.is_visible_in_tree():  # Whatever shows stands whole in the frozen bar.
				var where: String = "%s: %s %s, bar %s" % [why, button.name, button, bar]
				(
					assert_bool(bar.encloses(button.get_global_rect()))
					. override_failure_message(where)
					. is_true()
				)
		waited += 0 if _hold().is_visible_in_tree() else 1
		aim.cancel()
		await _select([TANK, SQUAD])
		assert_bool(_hold().is_visible_in_tree()).override_failure_message(str(name)).is_true()
	assert_int(waited).override_failure_message("Hold never waited").is_equal(1)  # Narrow only.


func _stop() -> Button:
	return _bar.order_button(&"stop")


func _hold() -> Button:
	return _bar.order_button(&"hold")


## The chips that show their shield.
func _shields() -> int:
	var count: int = 0
	for node: Node in _bar.find_children("Shield", "TextureRect", true, false):
		count += int((node as Control).is_visible_in_tree())
	return count


## Hold is 56 x 48 dp at least, whole inside the bar, and the bar inside the safe area.
func _assert_whole(why: String) -> void:
	var rect: Rect2 = _hold().get_global_rect()
	assert_float(rect.size.x).override_failure_message(why).is_greater_equal(UiScale.dp(56.0) - 0.5)
	assert_float(rect.size.y).override_failure_message(why).is_greater_equal(UiScale.dp(48.0) - 0.5)
	var clip: Rect2 = _bar.get_global_rect()
	var detail: String = "%s: hold %s, bar %s" % [why, rect, clip]
	assert_bool(clip.grow(0.5).encloses(rect)).override_failure_message(detail).is_true()
	var safe: Rect2 = SafeAreaMargin.rect_inside(get_viewport().get_visible_rect(), 0.0)
	assert_bool(safe.grow(0.5).encloses(clip)).override_failure_message(detail).is_true()


## Writes each id's stance into the published snapshot, `ticks` later, and publishes it again, as
## a tick does.
func _publish(stances: Dictionary, ticks: int = 0) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.tick += ticks
	for id: int in stances:
		snap.stance[snap.index_of(id)] = stances[id]
	_runner.ticked.emit(snap.tick)
	await await_idle_frame()
	await await_idle_frame()


func _select(ids: Array) -> void:
	_controller.selection.set_ids(PackedInt32Array(ids))
	await await_idle_frame()  # The bar publishes its slot on a deferred call, then places.
	await await_idle_frame()


func _tap(control: Control) -> void:
	var at: Vector2 = control.get_global_rect().get_center()
	TouchEvents.press(get_viewport(), 0, at)
	TouchEvents.release(get_viewport(), 0, at)


func _open(size: Vector2i, metrics: UiMetrics) -> void:
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
	if metrics != null:
		UiScale.set_override(metrics)
	else:
		UiScale.clear_override()
	get_window().size = size
	await await_idle_frame()
	_main = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	var spawns: Array[SpawnDef] = []
	for entry: Array in SPAWNS:
		spawns.append(Rig.spawn(entry[0], entry[1], entry[2], entry[3]))
	_runner = _main.get_node("MatchRunner")
	_runner.scenario = Rig.scenario(spawns)
	_runner.paused = true
	add_child(_main)
	await await_idle_frame()
	_controller = _main.get_node("PlayerController")
	_bar = _main.get_node("Hud").find_child("CommandBar", true, false) as CommandBar
	_sent.clear()
	_controller.command_sink = func(command: Command) -> void: _sent.append(command)
	_buzzes = 0
	_controller.vibrate = func(_ms: int) -> void: _buzzes += 1
	await await_idle_frame()
