extends GdUnitTestSuite
## The damage-stage ticks of every health bar (P207, assets/art/STYLE.md "Health bars"): one thin
## tick for each line of `LifeSettings.building_stage_percent`, 1 dp wide inside the bar's edge, the
## interior high, on the last fill column of a bar filled to that line. It is dark where it crosses
## the fill and lighter on the empty track, and one more rect of the bar's own pass. The building
## bars' ticks are in test_health_bar_buildings.gd. On data/scenarios/controls_test.tres (ids 1-30
## blue light tanks, 31-40 red) and perf_arena.tres (rifle squads); 1 dp is 1.75 px.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const CONTROLS: String = "res://data/scenarios/controls_test.tres"
const ARENA: String = "res://data/scenarios/perf_arena.tres"
const LIFE: String = "res://data/life_settings.tres"
const FILL_TICK: Color = Color("12161A")
const TRACK_TICK: Color = Color("5B6773")
const EDGE: Color = Color("1C2127")

var _runner: MatchRunner
var _camera: RtsCamera
var _units: UnitLayer
var _bars: HealthBarLayer


func before_test() -> void:
	MenuRig.begin()
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	_build(CONTROLS)


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()


func test_a_tank_bar_has_a_tick_on_the_last_fill_column_of_each_stage_line() -> void:
	var lines: PackedInt32Array = (load(LIFE) as LifeSettings).building_stage_percent
	assert_array(lines).is_equal(PackedInt32Array([67, 34]))
	_units.set_selected(_ids([1, 30]))  # Own tank 2 and enemy tank 31, both full.
	_frame()
	for row: int in [1, 30]:
		var ticks: Array[Rect2i] = _tick_rects(row)
		assert_int(ticks.size()).is_equal(2)
		for at: int in 2:
			var col: int = HealthBarLayer.fill_end_dp(lines[at], 100, 22) - 1
			assert_that(ticks[at]).is_equal(Rect2i(col, 1, 1, 4))  # Inside the edge, interior high.
	assert_array(_tick_cols(1)).is_equal([13, 7])  # 67 % and 34 % of the 20 dp interior, rounded.


func test_an_infantry_bar_has_its_ticks_on_the_16_dp_interior() -> void:
	_rebuild(ARENA)
	var rifle: int = _first_row_of(&"rifle_squad", 1)
	_units.set_selected(_ids([rifle]))
	_frame()
	assert_array(_tick_cols(rifle)).is_equal([9, 5])  # 67 % and 34 % of the 14 dp interior, rounded.
	assert_array(_tick_rects(rifle)).is_equal([Rect2i(9, 1, 1, 4), Rect2i(5, 1, 1, 4)])


func test_a_tick_is_dark_over_the_fill_and_light_on_the_track() -> void:
	_units.set_selected(_ids([1]))
	_set_percent(1, 50)  # The fill ends at column 11: the 34 % tick (7) is in it, the 67 % (13) not.
	_frame()
	assert_array(_tick_colors(1)).is_equal([TRACK_TICK, FILL_TICK])
	_set_percent(1, 60)  # The fill ends at 13: the 67 % tick stands on the first track column.
	_frame()
	assert_array(_tick_colors(1)).is_equal([TRACK_TICK, FILL_TICK])
	_set_percent(1, 67)  # The fill reaches the 67 % column: both ticks are in the fill.
	_frame()
	assert_array(_tick_colors(1)).is_equal([FILL_TICK, FILL_TICK])
	_set_percent(1, 30)  # The fill ends at 7: the 34 % tick stands on the track too.
	_frame()
	assert_array(_tick_colors(1)).is_equal([TRACK_TICK, TRACK_TICK])


func test_a_full_bar_shows_both_ticks_dark_and_a_bar_at_20_percent_both_light() -> void:
	_units.set_selected(_ids([1, 2]))
	_set_percent(2, 20)
	_frame()
	assert_array(_tick_colors(1)).is_equal([FILL_TICK, FILL_TICK])
	assert_array(_tick_colors(2)).is_equal([TRACK_TICK, TRACK_TICK])


func test_the_ticks_are_the_bars_last_rects_and_the_bar_stays_one_pass() -> void:
	_units.set_selected(_ids([1, 30]))
	_frame()
	assert_int(_ticks()).is_equal(2)
	assert_int(_bars.bar_count()).is_equal(2)
	# Own: edge and fill and two ticks. Enemy: three edge rects, three fill rects and two ticks.
	assert_int(_bars.bar_end_rect(0) - _bars.bar_first_rect(0)).is_equal(1 + 1 + 2)
	assert_int(_bars.bar_end_rect(1) - _bars.bar_first_rect(1)).is_equal(3 + 3 + 2)
	assert_int(_bars.rect_count()).is_equal(4 + 8)
	for bar: int in 2:
		assert_int(_bars.bar_row(bar)).is_equal(1 if bar == 0 else 30)
		var end: int = _bars.bar_end_rect(bar)
		assert_that(_bars.rect_color(end - 2)).is_equal(FILL_TICK)
		assert_that(_bars.rect_color(end - 1)).is_equal(FILL_TICK)
	assert_int(HealthBarLayer.MAX_RECTS_PER_BAR + _ticks()).is_equal(8)


func test_no_lines_no_ticks() -> void:
	var life: LifeSettings = (load(LIFE) as LifeSettings).duplicate()
	life.building_stage_percent = PackedInt32Array()
	_bars.life = life
	_units.set_selected(_ids([1, 30]))
	_frame()
	assert_int(_ticks()).is_equal(0)
	assert_int(_bars.rect_count()).is_equal(1 + 1 + 3 + 3)
	assert_int(_tick_rects(1).size()).is_equal(0)


func test_three_lines_make_three_ticks_and_the_rect_room_grows_with_them() -> void:
	var life: LifeSettings = (load(LIFE) as LifeSettings).duplicate()
	life.building_stage_percent = PackedInt32Array([80, 50, 20])
	_bars.life = life
	var scenario: ScenarioDef = _runner.scenario.duplicate()
	scenario.local_player = 3  # Nobody has this id: all 40 units are enemy bars.
	_runner.scenario = scenario
	var all: Array[int] = []
	for row: int in _runner.snapshot.unit_count():
		all.append(row)
	_units.set_selected(_ids(all))
	_frame()
	assert_int(_bars.bar_count()).is_equal(40)
	assert_int(_bars.rect_count()).is_equal(40 * (6 + 3))
	var last: Rect2 = _bars.rect_at(_bars.rect_count() - 1)  # The very last slot was written.
	assert_float(last.size.x).is_greater(0.0)
	assert_int(_tick_rects(39).size()).is_equal(3)


func _build(scenario_path: String) -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = load(scenario_path)
	_runner.start()
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_camera.position = Vector2(500, 1100)  # No map rect is set, so nothing clamps it.
	_units = auto_free(UnitLayer.new())
	_units.runner = _runner
	_units.camera = _camera
	_units.reveal_enemies = true
	add_child(_units)
	_units.set_process(false)
	_bars = auto_free(HealthBarLayer.new())
	_bars.runner = _runner
	_bars.unit_layer = _units
	add_child(_bars)
	_bars.set_process(false)


func _rebuild(scenario_path: String) -> void:
	for node: Node in [_bars, _units, _camera, _runner]:
		node.free()
	_build(scenario_path)


func _frame() -> void:
	_units._process(0.0)
	_bars._process(0.0)


func _ids(rows: Array[int]) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for row: int in rows:
		ids.append(_runner.snapshot.unit_id[row])
	return ids


func _first_row_of(type_id: StringName, owner_id: int) -> int:
	var snap: MatchSnapshot = _runner.snapshot
	for row: int in snap.unit_count():
		if snap.type_ids[snap.type_index[row]] == type_id and snap.owner[row] == owner_id:
			return row
	return -1


## Row `row` at `percent` of its max hp (whole hp, rounded down).
func _set_percent(row: int, percent: int) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.hp[row] = snap.type_max_hp[snap.type_index[row]] * percent / 100


## The tick rects of bar `row` (its last rects, one for each line) in dp from the bar's corner.
func _tick_rects(row: int) -> Array[Rect2i]:
	var found: Array[Rect2i] = []
	var unit: float = UiScale.base_px_per_dp() / _camera.zoom.x
	for bar: int in _bars.bar_count():
		if _bars.bar_row(bar) != row:
			continue
		var origin: Vector2 = _bars.rect_at(_bars.bar_first_rect(bar)).position
		for index: int in range(_bars.bar_end_rect(bar) - _ticks(), _bars.bar_end_rect(bar)):
			if _ticks() == 0:
				break
			var rect: Rect2 = _bars.rect_at(index)
			var at: Vector2 = (rect.position - origin) / unit
			var size: Vector2 = rect.size / unit
			found.append(Rect2i(roundi(at.x), roundi(at.y), roundi(size.x), roundi(size.y)))
	return found


func _tick_cols(row: int) -> Array[int]:
	var cols: Array[int] = []
	for rect: Rect2i in _tick_rects(row):
		cols.append(rect.position.x)
	return cols


func _tick_colors(row: int) -> Array[Color]:
	var found: Array[Color] = []
	for bar: int in _bars.bar_count():
		if _bars.bar_row(bar) == row:
			for index: int in range(_bars.bar_end_rect(bar) - _ticks(), _bars.bar_end_rect(bar)):
				found.append(_bars.rect_color(index))
	return found


## How many ticks a bar wears: the lines of the life settings the layer reads.
func _ticks() -> int:
	return (
		(_bars.life if _bars.life != null else BuildingLayer.DEFAULT_LIFE)
		. building_stage_percent
		. size()
	)
