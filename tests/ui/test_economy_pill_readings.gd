extends GdUnitTestSuite
## The pill's clock and unit count (plan P618, ADR 0049 answer 7 A and section 9): the match time
## and the local player's units against the rules' cap, after the power, written only when they
## change, and shown only where the layout gives the top row their room (measured, never by
## orientation). The credits, the power and the pill's place are test_economy_pill*.gd's.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")

var _window_size_before: Vector2i
var _main: Node2D
var _runner: MatchRunner
var _pill: EconomyPill
var _tick: int = 0


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


## The override is static state: leaving one behind changes every later suite.
func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()


func before_test() -> void:
	MenuRig.begin()
	_tick = 0


## The clock reads as the pause card's time: minutes, then two digits of seconds.
func test_the_clock_reads_minutes_and_two_digits_of_seconds() -> void:
	assert_str(EconomyPill.clock_text(0)).is_equal("0:00")
	assert_str(EconomyPill.clock_text(59)).is_equal("0:59")
	assert_str(EconomyPill.clock_text(60)).is_equal("1:00")
	assert_str(EconomyPill.clock_text(768)).is_equal("12:48")
	assert_str(EconomyPill.clock_text(3600)).is_equal("60:00")


## The count is what `unit_cap` counts (`ProductionSpawn.mobile_rows`): the player's rows that move,
## tankers among them, and its squads aboard a carrier; not its buildings, not another player's.
func test_the_count_is_the_players_moving_rows_and_its_squads_aboard() -> void:
	var snap: MatchSnapshot = MatchSnapshot.new()
	# Types: 0 a tank (moves), 1 a building (speed 0), 2 a tanker (moves).
	snap.type_speed = PackedInt32Array([60, 0, 40])
	snap.unit_id = PackedInt32Array([10, 11, 12, 13, 14, 15])
	snap.owner = PackedInt32Array([1, 1, 1, 2, 2, 1])
	snap.type_index = PackedInt32Array([0, 1, 2, 0, 0, 0])
	# Three squads aboard: two in carrier 15 (player 1's), one in carrier 14 (player 2's); the last
	# record is past `pass_count` and is no squad.
	snap.pass_carrier = PackedInt32Array([15, 14, 15, 15])
	snap.pass_count = 3
	assert_int(EconomyPill.own_units(snap, 1)).is_equal(3 + 2)
	assert_int(EconomyPill.own_units(snap, 2)).is_equal(2 + 1)
	assert_int(EconomyPill.own_units(snap, 0)).is_equal(0)


## ADR 0049 section 9: the clock is written once a second and the count when it changes; ticks
## inside one second and frames at rest write nothing. The readings are fed crafted snapshots
## straight (the map's layers would read their unit rows); the published path is the layout test's.
func test_the_readings_are_written_only_when_they_change() -> void:
	await _open()
	_read(30, 2)
	var clock: int = _row("MatchClock").writes
	var count: int = _row("UnitCount").writes
	assert_str(_row("MatchClock").text).is_equal("0:02")
	assert_str(_row("UnitCount").text).is_equal("2/75")
	for _repeat: int in 5:
		await await_idle_frame()  # Frames at rest.
	for tick: int in range(31, 45):  # The rest of second 2, the same units.
		_read(tick, 2)
	assert_int(_row("MatchClock").writes).is_equal(clock)
	assert_int(_row("UnitCount").writes).is_equal(count)
	_read(45, 2)
	assert_str(_row("MatchClock").text).is_equal("0:03")
	assert_int(_row("MatchClock").writes).is_equal(clock + 1)
	assert_int(_row("UnitCount").writes).is_equal(count)
	_read(46, 3)
	assert_str(_row("UnitCount").text).is_equal("3/75")
	assert_int(_row("UnitCount").writes).is_equal(count + 1)
	assert_int(_row("MatchClock").writes).is_equal(clock + 1)


## At every profile of both orientations: where the readings show they sit inside the pill, after
## the power bar and clear of every other part; where they do not, the pill is the one it was
## without them (the layout's rect for the rest of its content). The roomy landscape phone shows
## them and the 360 dp upright phone, which has no room left (P605b), does not.
func test_the_readings_show_only_where_the_top_row_has_room() -> void:
	await _open()
	var shown_at: Dictionary[StringName, bool] = {}
	for profile: StringName in _every_profile():
		await _turn(profile)
		_publish(_tick + 15)
		await await_idle_frame()
		await await_idle_frame()
		var pill: Rect2 = _pill.get_global_rect()
		var shown: bool = (_node("MatchClockArea") as Control).visible
		assert_bool((_node("UnitCountArea") as Control).visible).is_equal(shown)
		shown_at[profile] = shown
		var why: String = "%s: pill %s" % [profile, pill]
		if shown:
			var bar: Rect2 = _rect("PowerBar")
			for area: String in ["UnitCountArea", "MatchClockArea"]:
				var rect: Rect2 = _rect(area)
				assert_bool(pill.grow(0.5).encloses(rect)).override_failure_message(why).is_true()
				assert_float(rect.position.x).override_failure_message(why).is_greater_equal(
					bar.end.x - 0.5
				)
				for other: String in ["Menu", "CreditsTap", "PowerTap"]:
					var clear: bool = not rect.intersects(_rect(other))
					assert_bool(clear).override_failure_message("%s %s" % [why, other]).is_true()
			assert_bool(_rect("UnitCountArea").intersects(_rect("MatchClockArea"))).is_false()
		var wanted: float = _pill.call("_wanted_dp")
		var planned: Rect2 = _planned(wanted)
		assert_float(pill.size.x).override_failure_message(why).is_equal_approx(planned.size.x, 0.5)
	assert_bool(shown_at[&"android_6in"]).is_true()
	assert_bool(shown_at[&"web_phone_portrait"]).is_false()


## Hidden readings come back when the room does: a turn to the narrow phone and back shows them.
func test_the_readings_come_back_when_the_room_does() -> void:
	await _open()
	_publish(15)
	await _turn(&"web_phone_portrait")
	assert_bool((_node("MatchClockArea") as Control).visible).is_false()
	await _turn(&"android_6in")
	assert_bool((_node("MatchClockArea") as Control).visible).is_true()
	assert_bool((_node("UnitCountArea") as Control).visible).is_true()


## P618b: on the 6-inch phone sideways the readings do not fit beside the open drawer's panel
## (548 - 8 - 48 - 64 = 428 dp left, they need 453). The drawer opens: they step out and the pill
## keeps its corner and its height. It closes: they come back and the pill is the one it was.
func test_the_readings_step_out_beside_the_open_drawer_and_come_back_on_close() -> void:
	await _open()
	_publish(15)
	await _settle()
	var sidebar: BuildSidebar = _node("BuildSidebar") as BuildSidebar
	assert_bool((_node("MatchClockArea") as Control).visible).is_true()
	var before: Rect2 = _pill.get_global_rect()
	sidebar.open()
	await _settle()
	var open_rect: Rect2 = _pill.get_global_rect()
	assert_bool((_node("MatchClockArea") as Control).visible).is_false()
	assert_bool((_node("UnitCountArea") as Control).visible).is_false()
	assert_that(open_rect.position).is_equal(before.position)
	assert_float(open_rect.size.y).is_equal(before.size.y)
	assert_float(open_rect.size.x).is_less(before.size.x)
	assert_bool(open_rect.intersects(_rect("Backdrop"))).is_false()
	sidebar.collapse()
	await _settle()
	assert_bool((_node("MatchClockArea") as Control).visible).is_true()
	assert_bool((_node("UnitCountArea") as Control).visible).is_true()
	assert_that(_pill.get_global_rect()).is_equal(before)


## The glyphs are the hourglass and the army, tinted from the theme's dim text token.
func test_the_reading_glyphs_have_their_icons_and_the_dim_text_tint() -> void:
	await _open()
	var tint: Color = _pill.get_theme_color(&"text_dim", EconomyPill.TOKENS)
	var icons: Dictionary[String, String] = {
		"MatchClockGlyph": EconomyPill.CLOCK_GLYPH, "UnitCountGlyph": EconomyPill.COUNT_GLYPH
	}
	for glyph: String in icons:
		var rect: TextureRect = _node(glyph)
		assert_str(rect.texture.resource_path).is_equal(EconomyPill.ICON_ART % icons[glyph])
		assert_object(rect.modulate).is_equal(tint)


func _planned(wanted_dp: float) -> Rect2:
	var shown: HudCorners.Shown = HudCorners.Shown.new()
	shown.pill_width = wanted_dp
	var dp: float = UiScale.base_px_per_dp()
	var safe: Rect2 = SafeAreaMargin.rect_inside(get_viewport().get_visible_rect(), 12.0)
	return HudCorners.place(safe, HudLayout.is_portrait(), dp, false, shown)[HudCorners.PILL]


## Publishes a crafted tick at `tick` with no unit rows (the map's layers read the published rows)
## and the cap 75, and reads it at once: the count shows "0/75".
func _publish(tick: int) -> void:
	var snap: MatchSnapshot = _snap(tick, 0)
	_runner.snapshot = snap
	_pill.refresh()


## Feeds the pill's readings a crafted snapshot at `tick` where the local player (1) owns `units`
## tanks, without publishing it.
func _read(tick: int, units: int) -> void:
	_pill.call("_show_reading", _snap(tick, units), 1)


func _snap(tick: int, units: int) -> MatchSnapshot:
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.credits = PackedInt32Array([0, 500, 0])
	snap.power_made = PackedInt32Array([0, 100, 0])
	snap.power_used = PackedInt32Array([0, 40, 0])
	snap.type_speed = PackedInt32Array([60])
	var ids: PackedInt32Array = PackedInt32Array()
	var owners: PackedInt32Array = PackedInt32Array()
	var types: PackedInt32Array = PackedInt32Array()
	for index: int in units:
		ids.append(index + 1)
		owners.append(1)
		types.append(0)
	snap.unit_id = ids
	snap.owner = owners
	snap.type_index = types
	snap.unit_cap = 75
	_tick = tick
	snap.tick = tick
	return snap


func _row(row_name: String) -> DigitRow:
	return _node(row_name)


func _rect(node_name: String) -> Rect2:
	return (_node(node_name) as Control).get_global_rect()


## The drawer's slide and the layout's deferred places settle in a few frames.
func _settle() -> void:
	for _frame: int in 6:
		await await_idle_frame()


## Every device profile, landscape and then portrait.
func _every_profile() -> Array[StringName]:
	var names: Array[StringName] = []
	for profile: StringName in UiProfiles.all():
		names.append(profile)
	for profile: StringName in UiProfiles.portrait():
		names.append(profile)
	return names


## By name from the HUD.
func _node(node_name: String) -> Node:
	return _main.get_node("Hud").find_child(node_name, true, false)


## Turns the window to a profile's size, with its metrics, and lets the handlers and the
## containers settle.
func _turn(profile_name: StringName) -> void:
	var metrics: UiMetrics = UiProfiles.by_name(profile_name)
	UiScale.set_override(metrics)
	get_window().size = metrics.window_size
	await await_idle_frame()
	await await_idle_frame()


## A new main scene on the 6-inch phone, its match paused.
func _open() -> void:
	var metrics: UiMetrics = UiProfiles.by_name(&"android_6in")
	UiScale.set_override(metrics)
	get_window().size = metrics.window_size
	await await_idle_frame()
	_main = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	_main.get_node("MatchRunner").paused = true
	add_child(_main)
	await await_idle_frame()
	_runner = _main.get_node("MatchRunner")
	_pill = _main.get_node("Hud/EconomyPill")
