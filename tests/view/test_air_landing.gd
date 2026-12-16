extends GdUnitTestSuite
## Row 215 (`docs/plans/2026-12-16-landing-on-the-pad.md`): a transport parked on its home airfield
## sets down on the pad and stops its rotor, and lifts off once its rotor is up again. View only:
## the tests set the snapshot's `home` and positions by hand, as the sim's `Air` would leave them.

const Buildings: GDScript = preload("res://tests/view/support/building_rig.gd")
const LIFE: LifeSettings = preload("res://data/life_settings.tres")
## Each landing craft and the airfield of its faction, whose pads it sets down on.
const LANDERS: Dictionary[StringName, String] = {
	&"fossil_transport": "res://assets/art/models/fossil/fossil_airfield.tres",
	&"renew_transport": "res://assets/art/models/renew/renew_airfield.tres",
}
const CRAFT_MODELS: String = "res://assets/art/models/%s/%s.tres"
const PAD_GROUPS: Array[StringName] = [&"padring", &"padring2"]
const LAND_TOLERANCE_PX: float = 1.0
## World px a tile of height at zoom 1: the generator's `Z_PX` at 2x, halved.
const Z_PX_1X: float = ArtRender.Z_PX / 2.0

var _runner: MatchRunner
var _layer: AirLayer
var _snap: MatchSnapshot
var _craft: int = -1  ## The Skyhauler's row.
var _drone: int = -1  ## The Hoist Crew's row (low air).
var _fighter: int = -1  ## A jet's row (its type is not in `air_land_px`).
var _field: int = -1  ## The Flight Yard's row.


func before_test() -> void:
	var spawns: Array[SpawnDef] = [
		Buildings.spawn(1, "fossil_airfield", 4, 4),
		Buildings.spawn(1, "fossil_transport", 4, 4),
		Buildings.spawn(1, "fossil_drone", 6, 4),
		Buildings.spawn(1, "fossil_fighter", 4, 6),
	]
	_runner = auto_free(Buildings.runner(Buildings.scenario(spawns)))
	_snap = _runner.snapshot
	_craft = Buildings.row_of(_snap, &"fossil_transport")
	_drone = Buildings.row_of(_snap, &"fossil_drone")
	_fighter = Buildings.row_of(_snap, &"fossil_fighter")
	_field = Buildings.row_of(_snap, &"fossil_airfield")
	_snap.build_left[_field] = 0
	for row: int in [_craft, _drone, _fighter]:
		_snap.home[row] = 0
		_hold(row)
	_layer = auto_free(AirLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true
	add_child(_layer)
	_layer.set_process(false)


func test_the_landed_heights_put_each_craft_on_its_airfields_pad_top() -> void:
	for type_id: StringName in LANDERS:
		var faction: String = String(type_id).get_slice("_", 0)
		var craft: ArtModel = load(CRAFT_MODELS % [faction, type_id])
		var field: ArtModel = load(LANDERS[type_id])
		var lowest: float = INF
		for prim: ArtPrim in craft.frame_prims(&"hull", 0):
			lowest = minf(lowest, prim.aabb().position.z)
		var pad_top: float = -INF
		for prim: ArtPrim in field.frame_prims(&"hull", 0):
			if prim.group in PAD_GROUPS:
				pad_top = maxf(pad_top, prim.aabb().end.z)
		assert_float(pad_top).override_failure_message(String(type_id)).is_greater(0.0)
		var want: float = (pad_top - lowest) * Z_PX_1X
		(
			assert_float(LIFE.air_land_px[type_id])
			. override_failure_message(
				"%s: %.2f px, the models say %.2f" % [type_id, LIFE.air_land_px[type_id], want]
			)
			. is_equal_approx(want, LAND_TOLERANCE_PX)
		)
		assert_float(LIFE.air_land_px[type_id]).is_less(float(craft.fly_px))


func test_only_high_air_craft_with_rotors_land() -> void:
	var low: Dictionary[StringName, bool] = {}
	for type: int in _snap.type_ids.size():
		if _snap.type_layer_bit[type] == World.Layer.LOW_AIR:
			low[_snap.type_ids[type]] = true
	for type_id: StringName in LIFE.air_land_px:
		assert_bool(low.has(type_id)).override_failure_message(String(type_id)).is_false()
		assert_bool(LANDERS.has(type_id)).override_failure_message(String(type_id)).is_true()
	assert_bool(LIFE.air_land_ms > 0 and LIFE.air_takeoff_ms > 0).is_true()
	assert_int(LIFE.rotor_takeoff_ms).is_less(LIFE.rotor_spinup_ms)  # It spins up before it lifts.
	assert_float(LIFE.air_lift_rev_share).is_between(0.0, 1.0)


func test_a_parked_craft_sets_down_over_air_land_ms_and_only_then_stops_its_rotor() -> void:
	_layer._process(0.0)
	var rig: AirLayer.Rig = _rig(_craft)
	_layer._place(_snap, 1000.0, 0.0)
	assert_float(rig.settle).is_equal(0.0)  # Not parked: in the air.
	assert_float(rig.lift).is_equal(rig.fly)
	_park(_craft)
	var half: float = LIFE.air_land_ms / 2.0
	_layer._place(_snap, 1000.0 + half, 0.016)
	assert_float(rig.settle).is_equal_approx(0.5, 1e-5)
	assert_float(rig.lift).is_equal_approx(RotorSpin.lift_at(rig.fly, rig.land, 0.5), 1e-4)
	assert_float(rig.lift).is_between(rig.land, rig.fly)
	assert_float(rig.spin_rev_s).is_equal(LIFE.rotor_full_rev_s)  # Full while it comes down.
	_layer._place(_snap, 1000.0 + LIFE.air_land_ms, 0.016)
	assert_float(rig.settle).is_equal(1.0)
	assert_float(rig.lift).is_equal(LIFE.air_land_px[&"fossil_transport"])
	var down_at: float = 1000.0 + LIFE.air_land_ms
	_layer._place(_snap, down_at + LIFE.rotor_spindown_ms / 2.0, 0.016)
	assert_float(rig.spin_rev_s).is_between(0.0, LIFE.rotor_full_rev_s - 0.01)
	_layer._place(_snap, down_at + LIFE.rotor_spindown_ms * 2.0, 0.016)
	assert_float(rig.spin_rev_s).is_equal(0.0)
	assert_float(rig.blurs[0].modulate.a).is_equal(0.0)


func test_a_landed_craft_does_not_bob() -> void:
	_park(_craft)
	_layer._process(0.0)
	var rig: AirLayer.Rig = _rig(_craft)
	for now: float in [0.0, 300.0, 600.0, 1200.0]:
		_layer._place(_snap, now, 0.016)
		assert_float(rig.hull.position.y).is_equal_approx(-rig.land, 1e-4)


func test_a_new_rig_over_its_pad_starts_down_and_still() -> void:
	_park(_craft)
	_layer._process(0.0)
	var rig: AirLayer.Rig = _rig(_craft)
	_layer._place(_snap, 500.0, 0.0)
	assert_float(rig.settle).is_equal(1.0)
	assert_float(rig.lift).is_equal(rig.land)
	assert_float(rig.spin_rev_s).is_equal(0.0)


func test_a_take_off_spins_the_rotor_up_first_then_lifts() -> void:
	_park(_craft)
	_layer._process(0.0)
	var rig: AirLayer.Rig = _rig(_craft)
	_layer._place(_snap, 1000.0, 0.0)
	_snap.pos_x[_craft] += 50  # It moves off: no longer parked.
	var step: float = LIFE.rotor_takeoff_ms / 4.0
	_layer._place(_snap, 1000.0 + step, 0.016)
	assert_float(rig.settle).is_equal(1.0)  # Still down: the rotor is not up yet.
	var want: float = LIFE.rotor_full_rev_s * step / LIFE.rotor_takeoff_ms
	assert_float(rig.spin_rev_s).is_equal_approx(want, 1e-5)  # The take-off rate, not spin-up.
	var now: float = 1000.0 + step
	while rig.spin_rev_s < LIFE.air_lift_rev_share * LIFE.rotor_full_rev_s:
		now += step
		_layer._place(_snap, now, 0.016)
		assert_float(rig.settle).is_equal(1.0)
	now += 100.0
	_layer._place(_snap, now, 0.016)
	assert_float(rig.settle).is_equal_approx(1.0 - 100.0 / LIFE.air_takeoff_ms, 1e-5)
	assert_float(rig.lift).is_greater(rig.land)
	now += LIFE.air_takeoff_ms
	_layer._place(_snap, now, 0.016)
	assert_float(rig.settle).is_equal(0.0)
	assert_float(rig.lift).is_equal(rig.fly)


func test_low_air_squads_and_jets_never_land() -> void:
	_park(_drone)
	_park(_fighter)
	_layer._process(0.0)
	for row: int in [_drone, _fighter]:
		var rig: AirLayer.Rig = _rig(row)
		assert_bool(rig.lands).is_false()
		_layer._place(_snap, 0.0, 0.0)
		_layer._place(_snap, 5000.0, 0.016)
		assert_float(rig.lift).is_equal(rig.fly)
	assert_float(_rig(_drone).spin_rev_s).is_equal(LIFE.rotor_full_rev_s)


func test_frozen_match_time_holds_the_landing() -> void:
	_layer._process(0.0)
	var rig: AirLayer.Rig = _rig(_craft)
	_layer._place(_snap, 1000.0, 0.0)
	_park(_craft)
	_layer._place(_snap, 1300.0, 0.016)
	var held: float = rig.settle
	for i: int in 5:
		_layer._place(_snap, 1300.0, 0.016)
	assert_float(rig.settle).is_equal(held)


func test_a_fall_from_the_pad_starts_at_the_landed_lift() -> void:
	_park(_craft)
	_layer._process(0.0)
	var rig: AirLayer.Rig = _rig(_craft)
	_layer._place(_snap, 1000.0, 0.0)
	rig.born_ms = 1000.0
	rig.origin = rig.position
	rig.drift = Vector2.ZERO
	_layer._falling.append(rig)
	_layer._fall(1000.0)
	assert_float(rig.hull.position.y).is_equal_approx(-rig.land, 1e-4)


func test_the_tap_point_and_the_health_bar_follow_the_landed_lift() -> void:
	_layer._process(0.0)
	var rig: AirLayer.Rig = _rig(_craft)
	var id: int = _snap.unit_id[_craft]
	_layer._place(_snap, 1000.0, 0.0)
	var bar_flying: float = _layer.bar_lift_px(_craft)
	_park(_craft)
	_layer._place(_snap, 1000.0 + LIFE.air_land_ms, 0.016)
	assert_float(rig.settle).is_equal(1.0)
	var tap: Vector2 = _layer.tap_point(id)
	assert_float(rig.global_position.y - tap.y).is_equal_approx(rig.land, 1e-4)
	var drop: float = _layer.bar_lift_px(_craft) - bar_flying
	assert_float(drop).is_equal_approx(rig.land - rig.fly, 1e-4)


func test_landing_frames_allocate_no_node_and_make_no_rig() -> void:
	_park(_craft)
	_layer._process(0.0)
	_layer._place(_snap, 0.0, 0.0)
	var made: int = _layer.rigs_made()
	var nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for i: int in 30:
		if i == 10:
			_snap.pos_x[_craft] += 50  # Take-off.
		_layer._place(_snap, 100.0 * i, 0.016)
	assert_int(_layer.rigs_made()).is_equal(made)
	assert_float(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)).is_equal(nodes)


## Seats row `row` on the Flight Yard: its home, and still in the tick.
func _park(row: int) -> void:
	_snap.home[row] = _snap.unit_id[_field]
	_hold(row)


func _hold(row: int) -> void:
	_snap.prev_pos_x[row] = _snap.pos_x[row]
	_snap.prev_pos_y[row] = _snap.pos_y[row]


func _rig(row: int) -> AirLayer.Rig:
	var rig: AirLayer.Rig = _layer.rig_of(_snap.unit_id[row])
	assert_object(rig).is_not_null()
	return rig
