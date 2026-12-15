extends GdUnitTestSuite
## The pumping refineries of `AirFx` (plan P804): while a tanker is docked at a refinery's bay
## (`DockView.bay_busy`) its steam and flare puff at `life.pump_emit_ms` (held to the 500 ms floor)
## and each such puff is `life.pump_scale` times its size, on the same emitter point (ADR 0059
## answer 6); a building with no bay never pumps, an idle refinery keeps `emit_ms`, and `reduced`
## has no puffs at all. The bays are a stand-in DockView that names the busy buildings.
## Fixtures: player 1 has an Oil Works (id 1: a steam and a flame emitter, a bay) and a Turbine
## Hall (id 2: two smoke stacks, no bay); player 2 a Salt Hall (id 3: two steam emitters, a bay).

const Buildings: GDScript = preload("res://tests/view/support/building_rig.gd")
const Rig: GDScript = preload("res://tests/view/support/recoil_rig.gd")
const DATA: LifeSettings = preload("res://data/life_settings.tres")
## The busy bays, by building id (a DockView whose `busy` names them).
const StubDocks: GDScript = preload("res://tests/view/support/stub_dock_view.gd")
const OIL_WORKS: int = 1
const HALL: int = 2
const SALT_HALL: int = 3
const START: int = 100
const RUN: int = 90  ## Six seconds of ticks.

var _runner: MatchRunner
var _buildings: BuildingLayer
var _camera: RtsCamera
var _air: AirFx
var _life: LifeSettings
var _bays: DockView


func before_test() -> void:
	var spawns: Array[SpawnDef] = [
		Buildings.spawn(1, "refinery", 6, 8),
		Buildings.spawn(1, "power_plant", 10, 8),
		Buildings.spawn(2, "renew_refinery", 12, 12),
	]
	_runner = auto_free(Buildings.runner(Buildings.scenario(spawns)))
	_life = DATA.duplicate() as LifeSettings
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_buildings = auto_free(BuildingLayer.new())
	_buildings.runner = _runner
	_buildings.life = _life
	_buildings.camera = _camera
	add_child(_buildings)
	_buildings.set_process(false)
	_buildings._process(0.0)
	_bays = StubDocks.new()
	_air = auto_free(AirFx.new())
	_air.runner = _runner
	_air.camera = _camera
	_air.life = _life
	_air.building_layer = _buildings
	_air.docks = _bays
	add_child(_air)
	_air.set_process(false)
	_camera.position = (_centre(OIL_WORKS) + _centre(SALT_HALL)) * 0.5
	Rig.at(_runner, 0, 0.0)
	var tiles: Array[Vector2i] = []
	for y: int in 32:
		for x: int in 32:
			tiles.append(Vector2i(x, y))
	Buildings.see(_runner.snapshot, 1, tiles)


func after_test() -> void:
	CommandQueue.clear()


func test_the_rates_and_sizes_are_data() -> void:
	assert_int(DATA.pump_emit_ms[&"steam"]).is_equal(500)
	assert_int(DATA.pump_emit_ms[&"flare"]).is_equal(500)
	assert_float(DATA.pump_scale[&"steam"]).is_equal_approx(1.5, 0.001)
	assert_float(DATA.pump_scale[&"flare"]).is_equal_approx(1.4, 0.001)
	var defaults: LifeSettings = LifeSettings.new()
	assert_dict(defaults.pump_emit_ms).is_equal(DATA.pump_emit_ms)
	assert_dict(defaults.pump_scale).is_equal(DATA.pump_scale)


func test_a_pumping_refinery_steams_at_the_pump_rate_and_an_idle_one_at_its_own() -> void:
	_life.pump_emit_ms = {&"steam": 500, &"flare": 500}  # The steam's own rate is 600.
	_bays.set(&"busy", PackedInt32Array([SALT_HALL]))
	_run()
	for index: int in _emitters(SALT_HALL, "steam"):
		_assert_births(SALT_HALL, index, 500)
	for index: int in _emitters(OIL_WORKS, "steam"):  # Not docked: its own 600.
		_assert_births(OIL_WORKS, index, DATA.emit_ms[&"steam"])


func test_the_floor_of_500_ms_holds_while_pumping() -> void:
	_life.pump_emit_ms = {&"steam": 100}
	_bays.set(&"busy", PackedInt32Array([SALT_HALL]))
	_run()
	for index: int in _emitters(SALT_HALL, "steam"):
		_assert_births(SALT_HALL, index, AirFx.MIN_EMIT_MS)


func test_a_pumping_puff_is_its_scale_times_bigger_on_the_same_point() -> void:
	_bays.set(&"busy", PackedInt32Array([OIL_WORKS]))
	var flame: int = _emitters(OIL_WORKS, "flame")[0]
	var spot: Vector2 = _spot(OIL_WORKS, flame)
	var pumped: Rect2 = _first_quad_at(spot)
	_bays.set(&"busy", PackedInt32Array())
	_air._empty()
	var idle: Rect2 = _first_quad_at(spot)
	var scale: float = DATA.pump_scale[&"flare"]
	assert_float(pumped.size.x).is_equal_approx(idle.size.x * scale, 0.5)
	assert_float(pumped.size.y).is_equal_approx(idle.size.y * scale, 0.5)
	# The base stays on the emitter: the bottom edge is the same point, scaled from it.
	assert_float(pumped.end.y - spot.y).is_equal_approx((idle.end.y - spot.y) * scale, 0.5)


func test_a_building_without_a_bay_never_pumps() -> void:
	_bays.set(&"busy", PackedInt32Array([HALL]))  # Says busy, but a Turbine Hall has no bay.
	_life.pump_emit_ms = {&"smoke": 500}  # Would change the smoke's 700 if it pumped.
	_run()
	for index: int in _emitters(HALL, "smoke"):
		_assert_births(HALL, index, DATA.emit_ms[&"smoke"])


func test_reduced_has_no_pumping_puffs() -> void:
	_life.reduced = true
	_bays.set(&"busy", PackedInt32Array([OIL_WORKS, SALT_HALL]))
	_run()
	assert_int(_air.slot_count()).is_equal(0)


## Delivers `RUN` ticks from `START`.
func _run() -> void:
	for tick: int in range(START, START + RUN):
		Rig.deliver(_runner, PackedInt32Array(), tick)


func _frame(tick: int, alpha: float) -> void:
	Rig.at(_runner, tick, alpha)
	_air._process(0.0)


## Runs until the first puff at `spot` is born and plans the frame of its birth tick: its quad.
func _first_quad_at(spot: Vector2) -> Rect2:
	for tick: int in range(START, START + RUN):
		Rig.deliver(_runner, PackedInt32Array(), tick)
		for slot: int in _air.slot_count():
			if _air.puff_at(slot).distance_to(spot) < 0.01 and _air.puff_born(slot) == tick:
				_frame(tick, 0.0)
				for index: int in _air.quad_count():
					var rect: Rect2 = _air.quad_rect(index)
					if (
						rect.position.x <= spot.x
						and rect.end.x >= spot.x
						and absf(rect.end.y - spot.y) < rect.size.y
					):
						return rect
	fail("no puff at %s" % spot)
	return Rect2()


## Every birth at emitter `index` of `id` lies on the cycle of `every` from the emitter's phase,
## and the run holds the count the cycle gives.
func _assert_births(id: int, index: int, every: int) -> void:
	var spot: Vector2 = _spot(id, index)
	var phase: int = AirFx.phase_ms(id, index, every)
	var want: int = 0
	for tick: int in range(START, START + RUN):
		if AirFx.cycle(tick, phase, every) != AirFx.cycle(tick - 1, phase, every):
			want += 1
	var births: int = 0
	for slot: int in _air.slot_count():
		if _air.puff_at(slot).distance_to(spot) < 0.01:
			births += 1
			var born: int = _air.puff_born(slot)
			(
				assert_bool(AirFx.cycle(born, phase, every) != AirFx.cycle(born - 1, phase, every))
				. override_failure_message("building %d emitter %d tick %d" % [id, index, born])
				. is_true()
			)
	# The ring holds every birth of the run (80 slots, at most 12 a second here).
	assert_int(births).override_failure_message("building %d emitter %d" % [id, index]).is_equal(
		want
	)


## The sheet indices of `id`'s emitters named `named`.
func _emitters(id: int, named: String) -> Array[int]:
	var found: Array[int] = []
	var sheet: IsoSheetDef = _sheet(id)
	for index: int in sheet.emitters.size():
		if sheet.emitters[index] == named:
			found.append(index)
	return found


func _sheet(id: int) -> IsoSheetDef:
	var snap: MatchSnapshot = _runner.snapshot
	return _buildings.world_sort.sheet(snap.type_ids[snap.type_index[snap.index_of(id)]])


func _centre(id: int) -> Vector2:
	var snap: MatchSnapshot = _runner.snapshot
	var row: int = snap.index_of(id)
	return IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])


func _spot(id: int, index: int) -> Vector2:
	return _centre(id) + _sheet(id).emitter_point(index, -1) * 0.5
