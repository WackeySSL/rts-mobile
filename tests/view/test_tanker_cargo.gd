extends GdUnitTestSuite
## The tanker's cargo cue (plan P84b revision 5): the bar under a tanker's rig follows the
## snapshot's `cargo` for empty, partly and full, for the tankers of both factions, is empty again
## when a pooled rig is taken by another unit, belongs to tankers only, and costs no object once the
## pool has warmed up. The view reads the snapshot: the tests set `World.cargo` by hand, as the
## harvest rows would have left it, and publish a tick.

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const FOSSIL: StringName = &"harvester"
const RENEW: StringName = &"renew_tanker"
const TANK: StringName = &"light_tank"

var _runner: MatchRunner
var _camera: RtsCamera
var _layer: UnitLayer


func before_test() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	# The sim knows the types a scenario spawns: both tankers are in it, far from where the tests act.
	var spawns: Array[SpawnDef] = [Rig.spawn(1, "light_tank", 4, 4)]
	spawns.append(Rig.spawn(1, "harvester", 4, 10))
	spawns.append(Rig.spawn(2, "renew_tanker", 20, 10))
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_layer = auto_free(UnitLayer.new())
	_layer.runner = _runner
	_layer.camera = _camera
	add_child(_layer)
	_layer.set_process(false)


func after_test() -> void:
	UiScale.clear_override()
	CommandQueue.clear()


func test_the_bar_follows_the_cargo_from_empty_through_partly_to_full_for_both_factions() -> void:
	for type_id: StringName in [FOSSIL, RENEW]:
		var row: int = _spawn(type_id, 8000)
		var capacity: int = _capacity(type_id)
		var bar: TankerCargo = _bar(row)
		assert_object(bar).is_not_null()
		assert_int(bar.steps).is_equal(0)  # Empty.
		_carry(row, capacity / 2)
		assert_int(bar.steps).is_between(1, TankerCargo.STEPS - 1)  # Partly.
		_carry(row, 1)
		assert_int(bar.steps).is_equal(1)  # The least load is not empty.
		_carry(row, capacity - 1)
		assert_int(bar.steps).is_equal(TankerCargo.STEPS - 1)  # One short of full is not full.
		_carry(row, capacity)
		assert_int(bar.steps).is_equal(TankerCargo.STEPS)  # Full.
		_carry(row, 0)  # Delivered.
		assert_int(bar.steps).is_equal(0)


func test_the_bar_is_drawn_in_dp_at_the_zoom() -> void:
	var row: int = _spawn(FOSSIL, 8000)
	var one: float = _layer.rig(row).get_node("Cargo").scale.x
	assert_float(one).is_equal_approx(UiScale.base_px_per_dp() / _camera.zoom.x, 0.0001)
	_camera.zoom = _camera.zoom * 2.0
	_layer._process(0.0)
	assert_float(_bar(row).scale.x).is_equal_approx(one / 2.0, 0.0001)


func test_only_a_tanker_has_a_bar() -> void:
	var tank: int = _spawn(TANK, 8000)
	assert_object(_bar(tank)).is_null()
	assert_bool(_layer.rig(tank).has_node("Cargo")).is_false()
	assert_int(_layer.rig(tank).kind & UnitLayer.CARGO_KIND).is_equal(0)
	assert_int(_layer.rig(_spawn(FOSSIL, 9000)).kind & UnitLayer.CARGO_KIND).is_not_equal(0)


func test_a_pooled_rig_comes_back_with_an_empty_bar_for_the_next_tanker() -> void:
	var row: int = _spawn(FOSSIL, 8000)
	var rig: Node2D = _layer.rig(row)
	_carry(row, _capacity(FOSSIL))
	assert_int(_bar(row).steps).is_equal(TankerCargo.STEPS)
	_lose(row)
	var made: int = _layer.rigs_made()
	var next: int = _spawn(FOSSIL, 11000)  # Its own load is nothing.
	assert_object(_layer.rig(next)).is_same(rig)
	assert_int(_layer.rigs_made()).is_equal(made)
	assert_int(_bar(next).steps).is_equal(0)
	# The renew tanker has the same kind of rig, and takes the pooled one with an empty bar as well.
	_carry(next, _capacity(FOSSIL) / 2)
	_lose(next)
	var other: int = _spawn(RENEW, 12000)
	assert_object(_layer.rig(other)).is_same(rig)
	assert_int(_bar(other).steps).is_equal(0)


func test_following_the_cargo_every_frame_makes_no_object_and_redraws_only_on_a_new_step() -> void:
	var row: int = _spawn(FOSSIL, 8000)
	var bar: TankerCargo = _bar(row)
	_carry(row, _capacity(FOSSIL) / 2)
	var draws: int = bar.draws
	var objects: int = _objects_made_by(
		func() -> void:
			for _frame: int in 30:
				_layer._process(0.0)
	)
	assert_int(objects).is_equal(0)
	assert_int(bar.draws).is_equal(draws)  # The same load: no redraw.
	_carry(row, _capacity(FOSSIL) / 2 + 1)  # Within the same step.
	assert_int(bar.draws).is_equal(draws)
	_carry(row, _capacity(FOSSIL))
	assert_int(bar.draws).is_equal(draws + 1)


func test_steps_of_never_reads_a_load_as_empty_or_full_and_an_unknown_capacity_as_empty() -> void:
	assert_int(TankerCargo.steps_of(0, 500)).is_equal(0)
	assert_int(TankerCargo.steps_of(1, 500)).is_equal(1)
	assert_int(TankerCargo.steps_of(499, 500)).is_equal(TankerCargo.STEPS - 1)
	assert_int(TankerCargo.steps_of(500, 500)).is_equal(TankerCargo.STEPS)
	assert_int(TankerCargo.steps_of(900, 500)).is_equal(TankerCargo.STEPS)
	assert_int(TankerCargo.steps_of(50, 0)).is_equal(0)


func test_the_bar_draws_the_fill_as_its_share_of_the_track_in_gold_with_a_white_edge_when_full(
) -> void:
	var bar: TankerCargo = _bar(_spawn(FOSSIL, 8000))
	var gold: Color = Color("F2B705")
	var share: Callable = func() -> float: return bar.fill_rect().size.x / bar.track_rect().size.x
	assert_float(share.call()).is_equal(0.0)  # Empty: no fill is drawn, the dark edge stays.
	assert_object(bar.edge_now()).is_equal(bar.edge_color)
	assert_object(bar.load_color).is_equal(gold)
	for steps: int in range(1, TankerCargo.STEPS):  # Partly: the share of the steps, the dark edge.
		bar.steps = steps
		assert_float(share.call()).is_equal_approx(float(steps) / TankerCargo.STEPS, 0.0001)
		assert_object(bar.edge_now()).is_equal(bar.edge_color)
		assert_float(bar.fill_rect().position.x).is_equal(bar.track_rect().position.x)
	bar.steps = TankerCargo.STEPS  # Full: the whole track and the white edge.
	assert_float(share.call()).is_equal_approx(1.0, 0.0001)
	assert_object(bar.edge_now()).is_equal(bar.full_edge_color)
	assert_object(bar.full_edge_color).is_equal(Color("FFFFFF"))
	assert_bool(bar.outer_rect().encloses(bar.track_rect())).is_true()
	var health: HealthBarLayer = auto_free(HealthBarLayer.new())
	assert_bool(gold != health.own_color and gold != health.enemy_color).is_true()  # Not health.


func test_the_bar_stands_under_the_selection_ring_at_every_zoom() -> void:
	var row: int = _spawn(FOSSIL, 8000)
	var snap: MatchSnapshot = _runner.snapshot
	var type: int = snap.type_index[row]
	var sheet: IsoSheetDef = _layer.world_sort.sheet(snap.type_ids[type])
	for zoom: float in [0.5, 1.0, 2.0]:
		_camera.zoom = Vector2(zoom, zoom)
		_layer._process(0.0)
		var unit: float = UiScale.base_px_per_dp() / zoom
		var ring_low: float = (
			RingSize.semi_px(snap.type_selection_radius[type], sheet, unit)
			* IsoProjection.GROUND_FLATTEN
		)
		var top: float = _bar(row).position.y
		assert_float(top).is_greater_equal(ring_low + unit)  # Clear of the ring, with a gap.
		assert_float(top).is_less_equal(ring_low + 3.0 * unit)
		assert_float(_bar(row).position.x).is_equal(0.0)  # Centred on the rig.


func test_a_rig_is_dressed_with_an_empty_bar_before_any_follow() -> void:
	var row: int = _spawn(FOSSIL, 8000)
	var rig: Node2D = _layer.rig(row)
	_carry(row, _capacity(FOSSIL))
	_lose(row)
	_add(FOSSIL, 11000)  # Published and merged, but no `_process`: no follow has run.
	_layer.sync_rows()
	assert_object(_layer.rig(_runner.snapshot.unit_count() - 1)).is_same(rig)
	assert_int(_bar(_runner.snapshot.unit_count() - 1).steps).is_equal(0)


func test_the_bar_leaves_the_sim_alone() -> void:
	var row: int = _spawn(FOSSIL, 8000)
	_carry(row, 100)
	var before: int = _runner.world.state_hash()
	_layer._process(0.0)
	assert_int(_runner.world.state_hash()).is_equal(before)


func test_the_bar_shows_only_while_the_own_tanker_is_selected() -> void:
	var row: int = _spawn(FOSSIL, 8000)
	_carry(row, _capacity(FOSSIL) / 2)
	var bar: TankerCargo = _bar(row)
	assert_bool(bar.visible).is_false()  # Not selected: hidden, loaded or not.
	var id: int = _runner.snapshot.unit_id[row]
	_layer.set_selected(PackedInt32Array([id]))
	assert_bool(bar.visible).is_true()
	assert_int(bar.steps).is_between(1, TankerCargo.STEPS - 1)  # It followed the load while hidden.
	_layer.set_selected(PackedInt32Array())
	assert_bool(bar.visible).is_false()


func test_an_enemy_tanker_never_shows_its_bar() -> void:
	var row: int = _spawn_for(2, RENEW, 8000)
	_carry(row, _capacity(RENEW))
	_layer.set_selected(PackedInt32Array([_runner.snapshot.unit_id[row]]))
	assert_bool(_layer.is_ringed(row)).is_true()
	assert_bool(_bar(row).visible).is_false()


func test_a_pooled_rig_of_a_selected_tanker_comes_back_hidden() -> void:
	var row: int = _spawn(FOSSIL, 8000)
	var rig: Node2D = _layer.rig(row)
	_layer.set_selected(PackedInt32Array([_runner.snapshot.unit_id[row]]))
	assert_bool(_bar(row).visible).is_true()
	_lose(row)
	var next: int = _spawn(FOSSIL, 11000)
	assert_object(_layer.rig(next)).is_same(rig)
	assert_bool(_bar(next).visible).is_false()


func test_toggling_the_selection_makes_no_object() -> void:
	var row: int = _spawn(FOSSIL, 8000)
	var one: PackedInt32Array = PackedInt32Array([_runner.snapshot.unit_id[row]])
	var none: PackedInt32Array = PackedInt32Array()
	_layer.set_selected(one)  # The ring is made once, at the first selection.
	_layer.set_selected(none)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for _turn: int in 20:
		_layer.set_selected(one)
		_layer._process(0.0)
		_layer.set_selected(none)
		_layer._process(0.0)
	assert_int(int(Performance.get_monitor(Performance.OBJECT_COUNT))).is_equal(before)
	assert_bool(_bar(row).visible).is_false()


func test_the_bar_shows_and_hides_with_the_selection_on_a_plateau() -> void:
	var row: int = _spawn(FOSSIL, 8000)
	var flat_y: float = _bar(row).position.y
	var cols: int = _runner.world.map_cols
	var rows: int = _runner.world.map_rows
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(cols * rows)
	levels.fill(MapRelief.HIGH)
	_layer.world_sort.set_relief(ReliefField.make(levels, cols, rows))
	_carry(row, _capacity(FOSSIL))
	var rig: UnitLayer.Rig = _layer.rig(row) as UnitLayer.Rig
	assert_int(rig.lift).is_greater(0)
	var bar: TankerCargo = _bar(row)
	assert_bool(bar.visible).is_false()
	_layer.set_selected(PackedInt32Array([_runner.snapshot.unit_id[row]]))
	assert_bool(bar.visible).is_true()
	assert_int(bar.steps).is_equal(TankerCargo.STEPS)
	# Lifted with the rig's sprites (P687).
	assert_float(bar.position.y).is_equal_approx(flat_y + rig.shift.y, 0.01)
	_layer.set_selected(PackedInt32Array())
	assert_bool(bar.visible).is_false()


## A tanker of `player` at x, y 12000, published.
func _spawn_for(player: int, type_id: StringName, x: int) -> int:
	_runner.world.add_unit(player, _runner.world.type_ids.find(type_id), x, 12000)
	_runner.run_ticks(1)
	_layer._process(0.0)
	return _runner.snapshot.unit_count() - 1


## A tanker of player 1 at x, y 12000, published.
func _spawn(type_id: StringName, x: int) -> int:
	_add(type_id, x)
	_layer._process(0.0)
	return _runner.snapshot.unit_count() - 1


## Adds a unit of player 1 and publishes a tick, without drawing a frame.
func _add(type_id: StringName, x: int) -> void:
	_runner.world.add_unit(1, _runner.world.type_ids.find(type_id), x, 12000)
	_runner.run_ticks(1)


## Sets the cargo of row `row` in the sim as the harvest rows would, publishes and draws a frame.
func _carry(row: int, cargo: int) -> void:
	_runner.world.cargo[row] = cargo
	_runner.run_ticks(1)
	_layer._process(0.0)


## Loses the last row, publishes and draws a frame.
func _lose(row: int) -> void:
	_runner.world.hp[row] = 0
	_runner.run_ticks(1)
	_layer._process(0.0)


func _bar(row: int) -> TankerCargo:
	return (_layer.rig(row) as UnitLayer.Rig).cargo


func _capacity(type_id: StringName) -> int:
	var snap: MatchSnapshot = _runner.snapshot
	return snap.type_harvest[snap.type_ids.find(type_id)]


func _objects_made_by(step: Callable) -> int:
	var first: int = RefCounted.new().get_instance_id() >> 24
	step.call()
	return (RefCounted.new().get_instance_id() >> 24) - first - 1
