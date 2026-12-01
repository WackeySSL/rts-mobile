extends GdUnitTestSuite
## The own target marker of a DEPLOY order (plan P862, ADR 0063 section 8, `DeployMarkerLayer`):
## a dashed footprint of the Headquarters at the vehicle's `deploy_cell` while it drives, for the
## local player's rows only; gone when the set-up starts (`ready_tick`), when the order is cancelled
## (the cell back to 0) and with the swap. A `DEPLOY_REFUSED` of the local player turns the
## footprint red with the reason's glyph for `deploy_refused_ms` of the clock, then it goes; an
## enemy's refusal and a new match's snapshot leave nothing. The glyph keeps its dp size at the six
## sizes of `ScreenSizes.ALL`. A refusal on the driven footprint draws red only, and a clock past
## 2^31 ms does not wrap (B22). Vehicles are the shipped `fossil_hq_vehicle` (player 1, the local
## one) and `renew_hq_vehicle` (player 2).

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const OWN: int = 1
const ENEMY: int = 2

var _window_size_before: Vector2i
var _runner: MatchRunner
var _layer: DeployMarkerLayer
var _now: int = 0
var _own_row: int = 0
var _enemy_row: int = 0


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(OWN, "fossil_hq_vehicle", 6, 6), Rig.spawn(ENEMY, "renew_hq_vehicle", 20, 20)
	]
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_layer = auto_free(DeployMarkerLayer.new())
	_layer.runner = _runner
	_now = 0
	_layer.clock = func() -> int: return _now
	add_child(_layer)
	var snap: MatchSnapshot = _runner.snapshot
	_own_row = Rig.row_of(snap, &"fossil_hq_vehicle")
	_enemy_row = Rig.row_of(snap, &"renew_hq_vehicle")


## The footprint of the type `row` deploys into, as a size in tiles.
func _foot(row: int) -> Vector2i:
	var snap: MatchSnapshot = _runner.snapshot
	var target: int = snap.type_deploys_to[snap.type_index[row]]
	return Vector2i(snap.type_foot_w[target], snap.type_foot_h[target])


## The vehicle in `row` drives to the footprint whose top-left tile is (col, line).
func _order(row: int, col: int, line: int) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.deploy_cell[row] = line * snap.map_cols + col + 1
	snap.ready_tick[row] = 0


func _scan(events: Array = []) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.events = PackedInt32Array(events)
	_layer.scan(snap, OWN)


func _refused(row: int, reason: int, owner: int) -> Array:
	var id: int = _runner.snapshot.unit_id[row]
	return [World.Event.DEPLOY_REFUSED, id, reason, 9, 4, owner, 0, 0]


func test_the_marker_follows_deploy_cell_while_the_vehicle_drives() -> void:
	var foot: Vector2i = _foot(_own_row)
	assert_int(foot.x).is_greater(0)
	_scan()
	assert_array(_layer.driving()).is_empty()  # No order, no marker.
	_order(_own_row, 12, 5)
	_scan()
	assert_array(_layer.driving()).is_equal([Rect2i(Vector2i(12, 5), foot)])
	_order(_own_row, 3, 8)  # A new target moves it.
	_scan()
	assert_array(_layer.driving()).is_equal([Rect2i(Vector2i(3, 8), foot)])


func test_the_marker_is_gone_at_the_set_up_a_cancel_and_the_swap() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	_order(_own_row, 12, 5)
	_scan()
	assert_int(_layer.driving().size()).is_equal(1)
	snap.ready_tick[_own_row] = snap.tick + 30  # The set-up has started: the chip's ring takes over.
	_scan()
	assert_array(_layer.driving()).is_empty()
	snap.ready_tick[_own_row] = 0
	snap.deploy_cell[_own_row] = 0  # A new order cancelled it.
	_scan()
	assert_array(_layer.driving()).is_empty()
	_order(_own_row, 12, 5)
	snap.hp[_own_row] = 0
	snap.deploy_cell[_own_row] = 0  # The swap: the vehicle is gone with its cell.
	_scan()
	assert_array(_layer.driving()).is_empty()


func test_an_enemy_vehicles_target_is_never_marked() -> void:
	_order(_enemy_row, 12, 5)
	_scan()
	assert_array(_layer.driving()).is_empty()
	await await_idle_frame()
	assert_int(_layer.draws).is_equal(0)
	assert_int(_layer.last_dashed).is_equal(0)


func test_the_dashed_footprint_draws_four_edges() -> void:
	_order(_own_row, 12, 5)
	_scan()
	await await_idle_frame()
	assert_int(_layer.last_dashed).is_equal(4)
	assert_int(_layer.last_cells).is_equal(0)  # No wash: it is not refused.
	assert_int(_layer.last_glyph_count).is_equal(0)


func test_a_refusal_turns_red_with_the_reason_glyph_and_goes_after_deploy_refused_ms() -> void:
	var ms: int = InputSettings.new().deploy_refused_ms
	assert_int(ms).is_equal(2000)
	_now = 5000
	_scan(_refused(_own_row, Placement.Reason.GROUND, OWN))
	var foot: Vector2i = _foot(_own_row)
	assert_array(_layer.refused()).is_equal([Rect2i(Vector2i(9, 4), foot)])
	await await_idle_frame()
	assert_int(_layer.last_cells).is_equal(foot.x * foot.y * 2)  # A wash and a hatch a cell.
	assert_int(_layer.last_glyph_count).is_equal(1)
	assert_object(_layer.last_glyphs[0]).is_equal(
		load("res://assets/art/svg/icons/glyph_reason_ground.svg")
	)
	_now = 5000 + ms - 1
	assert_int(_layer.refused().size()).is_equal(1)
	_now = 5000 + ms
	assert_int(_layer.refused().size()).is_equal(0)
	_layer._process(0.0)
	await await_idle_frame()
	assert_int(_layer.last_glyph_count).is_equal(0)
	assert_int(_layer.last_dashed).is_equal(0)


## B22: a redeploy refused on the cell it drives to draws red only; the amber dashes of the same
## footprint do not show under the red.
func test_a_refused_redeploy_on_the_same_cell_draws_red_only() -> void:
	_order(_own_row, 9, 4)  # The refusal's cell (`_refused`): the same footprint.
	_scan(_refused(_own_row, Placement.Reason.GROUND, OWN))
	assert_array(_layer.driving()).has_size(1)
	assert_array(_layer.refused()).has_size(1)
	await await_idle_frame()
	assert_int(_layer.last_dashed).is_equal(4)  # The red outline alone, not 8.
	_order(_own_row, 14, 4)  # Another target: both show.
	_scan()
	await await_idle_frame()
	assert_int(_layer.last_dashed).is_equal(8)


## B22: a refusal's end is kept in 64 bits, so a clock past 2^31 ms (24.8 days of uptime) does not
## wrap it into the past.
func test_a_refusal_shows_its_full_time_on_a_clock_past_2_to_the_31() -> void:
	var refused_ms: int = _layer._settings().deploy_refused_ms
	_now = (1 << 31) - 100
	_scan(_refused(_own_row, Placement.Reason.GROUND, OWN))
	_now += refused_ms - 1
	assert_array(_layer.refused()).has_size(1)
	_now += 1
	assert_array(_layer.refused()).is_empty()


func test_the_refusal_time_is_the_settings() -> void:
	var settings: InputSettings = InputSettings.new()
	settings.deploy_refused_ms = 500
	_layer.settings = settings
	_now = 100
	_scan(_refused(_own_row, Placement.Reason.OCCUPIED, OWN))
	_now = 599
	assert_int(_layer.refused().size()).is_equal(1)
	_now = 600
	assert_int(_layer.refused().size()).is_equal(0)
	var shipped: InputSettings = load("res://data/input_settings.tres") as InputSettings
	assert_int(shipped.deploy_refused_ms).is_equal(2000)


func test_a_blocked_on_the_way_refusal_shows_the_occupied_glyph_and_an_enemys_none() -> void:
	_scan(_refused(_own_row, Deploy.NOT_THERE, OWN) + _refused(_enemy_row, 2, ENEMY))
	assert_int(_layer.refused().size()).is_equal(1)
	await await_idle_frame()
	assert_object(_layer.last_glyphs[0]).is_equal(
		load("res://assets/art/svg/icons/glyph_reason_occupied.svg")
	)


func test_a_new_match_clears_the_marks() -> void:
	_scan(_refused(_own_row, Placement.Reason.CAP, OWN))
	assert_int(_layer.refused().size()).is_equal(1)
	_runner.snapshot.match_serial += 1
	_scan()
	assert_array(_layer.refused()).is_empty()


func test_the_glyph_keeps_its_dp_size_at_every_screen() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		get_window().size = size
		await await_idle_frame()
		_scan(_refused(_own_row, Placement.Reason.OUTSIDE, OWN))
		await await_idle_frame()
		var want: float = DeployMarkerLayer.GLYPH_DP * UiScale.base_px_per_dp()
		assert_float(_layer.last_glyph_px).override_failure_message(str(size)).is_equal_approx(
			want, 0.5
		)
