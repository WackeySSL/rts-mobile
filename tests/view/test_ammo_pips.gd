extends GdUnitTestSuite
## The ammo pips of a selected bomber (row UF1): `HealthBarLayer` draws one pip per shot of an own
## selected aircraft's cap (`type_ammo` plus the owner's `mod_ammo`) in a row over its health bar,
## filled for the shots left, and none for a fighter (no cap), an enemy bomber or an aircraft that
## is not selected. The view reads the snapshot: the tests set `World.ammo` by hand, as `Air`
## would have left it, and publish a tick. On a flat map and on relief.

const Buildings: GDScript = preload("res://tests/view/support/building_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
## Unit ids in spawn order: two tanks, then an own bomber, an own fighter and an enemy bomber.
const BOMBER_ID: int = 3
const FIGHTER_ID: int = 4
const ENEMY_BOMBER_ID: int = 5

var _runner: MatchRunner
var _camera: RtsCamera
var _air: AirLayer
var _bars: HealthBarLayer


func before_test() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	var spawns: Array[SpawnDef] = [
		Buildings.spawn(1, "light_tank", 4, 4),
		Buildings.spawn(2, "renew_tank", 24, 24),
		Buildings.spawn(1, "fossil_bomber", 8, 8),
		Buildings.spawn(1, "fossil_fighter", 11, 8),
		Buildings.spawn(2, "renew_bomber", 14, 8),
	]
	_runner = auto_free(Buildings.runner(Buildings.scenario(spawns)))
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_air = auto_free(AirLayer.new())
	_air.runner = _runner
	_air.reveal_enemies = true
	add_child(_air)
	_air.set_process(false)
	var units: UnitLayer = auto_free(UnitLayer.new())
	units.runner = _runner
	units.camera = _camera
	units.world_sort = _air.world_sort
	add_child(units)
	units.set_process(false)
	_bars = auto_free(HealthBarLayer.new())
	_bars.runner = _runner
	_bars.unit_layer = units
	_bars.air_layer = _air
	add_child(_bars)
	_bars.set_process(false)
	Buildings.see(_runner.snapshot, 1, [Vector2i(8, 8), Vector2i(11, 8), Vector2i(14, 8)])
	_frame()


func after_test() -> void:
	UiScale.clear_override()
	CommandQueue.clear()


func test_a_selected_bomber_shows_its_cap_filled_for_the_shots_left() -> void:
	_select([BOMBER_ID])
	var cap: int = _type_ammo(&"fossil_bomber")
	assert_int(cap).is_equal(2)
	assert_int(_bars.pip_count()).is_equal(cap)
	assert_array(_fills()).is_equal([true, true])  # A new bomber has every shot.
	_set_ammo(BOMBER_ID, 1)  # One bomb dropped.
	assert_array(_fills()).is_equal([true, false])
	_set_ammo(BOMBER_ID, 0)
	assert_array(_fills()).is_equal([false, false])
	assert_int(_bars.pip_count()).is_equal(cap)  # The used shots stay as bare tracks.


func test_the_pips_fill_again_as_the_bomber_rearms() -> void:
	_select([BOMBER_ID])
	_set_ammo(BOMBER_ID, 0)
	var seen: Array = []
	for shots: int in [0, 1, 2]:  # What `Air._service` adds on the pad, one shot at a time.
		_set_ammo(BOMBER_ID, shots)
		seen.append(_fills().count(true))
	assert_array(seen).is_equal([0, 1, 2])


func test_an_upgrade_of_the_cap_adds_a_pip() -> void:
	var world: World = _runner.world
	var type: int = world.type_ids.find(&"fossil_bomber")
	world.mod_ammo[1 * world.type_ids.size() + type] = 1  # Player 1's extra shot.
	_set_ammo(BOMBER_ID, 2)
	_select([BOMBER_ID])
	assert_int(HealthBarLayer.ammo_cap(_runner.snapshot, _row(BOMBER_ID))).is_equal(3)
	assert_array(_fills()).is_equal([true, true, false])


func test_a_fighter_an_enemy_bomber_and_an_unselected_bomber_show_no_pips() -> void:
	_frame()
	assert_int(_bars.pip_count()).is_equal(0)  # Nothing selected.
	_select([FIGHTER_ID])
	assert_int(_bars.bar_count()).is_equal(1)
	assert_int(_bars.pip_count()).is_equal(0)  # No cap: no pips.
	_select([ENEMY_BOMBER_ID])
	assert_int(_bars.bar_count()).is_equal(1)
	assert_int(_bars.pip_count()).is_equal(0)  # An enemy's shots are not shown.
	_select([BOMBER_ID])
	assert_int(_bars.pip_count()).is_equal(2)
	_select([])
	assert_int(_bars.pip_count()).is_equal(0)  # Deselected.
	_hit(BOMBER_ID)
	assert_int(_bars.bar_count()).is_equal(1)  # A hit shows the bar ...
	assert_int(_bars.pip_count()).is_equal(0)  # ... but not the pips.


func test_the_pips_stand_in_a_centred_row_over_the_bar_in_dp() -> void:
	_select([BOMBER_ID])
	var unit: float = UiScale.base_px_per_dp() / _camera.zoom.x
	var bar: Rect2 = _bars.rect_at(_bars.bar_first_rect(0))
	var first: Rect2 = _bars.pip_rect(0)
	var last: Rect2 = _bars.pip_rect(1)
	assert_float(first.size.x).is_equal_approx(HealthBarLayer.PIP_DP * unit, 0.01)
	assert_float(first.end.y).is_equal_approx(
		bar.position.y - HealthBarLayer.PIP_GAP_DP * unit, 0.01
	)
	assert_float(last.position.x - first.end.x).is_equal_approx(
		HealthBarLayer.PIP_GAP_DP * unit, 0.01
	)
	assert_float(0.5 * (first.position.x + last.end.x)).is_equal_approx(bar.get_center().x, 0.01)
	var at: int = _bars.pip_first_rect()
	assert_int(_bars.rect_count()).is_equal(at + 4)  # Two pips, each an edge and an inside.
	assert_object(_bars.rect_color(at)).is_equal(_bars.edge_color)
	assert_object(_bars.rect_color(at + 1)).is_equal(_bars.pip_color)
	assert_bool(_bars.rect_at(at).encloses(_bars.rect_at(at + 1))).is_true()
	await await_idle_frame()  # `_process` queued the redraw.
	assert_int(_bars.drawn_count()).is_equal(_bars.rect_count())


func test_the_pips_ride_the_bomber_up_a_plateau_with_its_bar() -> void:
	_select([BOMBER_ID])
	var flat: Rect2 = _bars.pip_rect(0)
	var flat_bar: float = _bars.rect_at(_bars.bar_first_rect(0)).position.y
	var cols: int = _runner.world.map_cols
	var rows: int = _runner.world.map_rows
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(cols * rows)
	levels.fill(MapRelief.HIGH)
	_air.world_sort.set_relief(ReliefField.make(levels, cols, rows))
	_frame()
	var bar_y: float = _bars.rect_at(_bars.bar_first_rect(0)).position.y
	assert_float(_bars.pip_rect(0).position.y - bar_y).is_equal_approx(
		flat.position.y - flat_bar, 0.01
	)
	assert_int(_bars.pip_count()).is_equal(2)


func test_a_frame_with_pips_and_a_selection_toggle_make_no_object() -> void:
	_select([BOMBER_ID])
	_select([])
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for _turn: int in 20:
		_select([BOMBER_ID])
		_select([])
	assert_int(int(Performance.get_monitor(Performance.OBJECT_COUNT))).is_equal(before)


func test_the_pips_leave_the_sim_alone() -> void:
	_select([BOMBER_ID])
	var before: int = _runner.world.state_hash()
	_bars._process(0.0)
	assert_int(_runner.world.state_hash()).is_equal(before)


func _frame() -> void:
	_air._process(0.0)
	_bars._process(0.0)


func _select(ids: Array[int]) -> void:
	_air.set_selected(PackedInt32Array(ids))
	_frame()


func _row(id: int) -> int:
	return _runner.snapshot.index_of(id)


func _type_ammo(type_id: StringName) -> int:
	var snap: MatchSnapshot = _runner.snapshot
	return snap.type_ammo[snap.type_ids.find(type_id)]


## Sets the shots of unit `id` in the sim, publishes and draws a frame.
func _set_ammo(id: int, shots: int) -> void:
	_runner.world.ammo[_runner.world.index_of(id)] = shots
	_runner.run_ticks(1)
	_frame()


## Takes a point of hp off unit `id`, publishes and lets the unit layer see the hit.
func _hit(id: int) -> void:
	_runner.world.hp[_runner.world.index_of(id)] -= 1
	_runner.run_ticks(1)
	_bars.unit_layer.sync_rows()
	_bars.unit_layer._note_hits(_runner.snapshot)
	_frame()


func _fills() -> Array:
	var out: Array = []
	for index: int in _bars.pip_count():
		out.append(_bars.pip_full(index))
	return out
