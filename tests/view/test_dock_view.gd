extends GdUnitTestSuite
## The tanker at its bay (ADR 0060 section 10, plan P800): the bay point of both refineries turned
## with the four facings next to the sim's dock tile, the docked rule (the own tanker by its UNLOAD
## and `home`, any other only standing still near a bay of its own owner on a seen cell), the snap
## bound, the side-on heading, the blend in and out on match time, `reduced`, the rig and its
## cargo bar in the unit layer, and a frame path that allocates nothing. View only: the tests write
## the published snapshot as the sim would have left it and never step a rule.

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const SourceScan: GDScript = preload("res://tests/view/support/source_scan.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const SCRIPT_PATH: String = "res://game/view/DockView.gd"
const SHEETS: Array[String] = [
	"res://assets/art/iso/fossil/bld/refinery_sheet.tres",
	"res://assets/art/iso/renew/bld/renew_refinery_sheet.tres",
]
const MODEL: ArtModel = preload("res://assets/art/models/fossil/refinery.tres")
const DOCK: Vector2i = Vector2i(1, 3)  ## `data/units/refinery.tres`' dock, south side.
const FRAME_PATH: Array[String] = [
	"begin", "_list_rows", "offset_px", "heading", "_bay_of", "_dock_open", "is_docked"
]
const ALLOCATING: Array[String] = [
	"Array(",
	".new(",
	".append",
	".push_back(",
	".resize(",
	".duplicate(",
	"func(",
	"{",
	"[]",
	"= [",
	": Array",
]

var _runner: MatchRunner
var _sort: WorldSort
var _life: LifeSettings
var _docks: DockView


func before_test() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	var spawns: Array[SpawnDef] = [Rig.spawn(1, "refinery", 4, 4)]
	spawns.append(Rig.spawn(2, "renew_refinery", 20, 4))
	spawns.append(Rig.spawn(1, "harvester", 4, 20))
	spawns.append(Rig.spawn(2, "renew_tanker", 20, 20))
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_sort = auto_free(WorldSort.new())
	_sort.runner = _runner
	add_child(_sort)
	_sort.sync()
	_life = (load("res://data/life_settings.tres") as LifeSettings).duplicate()
	_docks = DockView.new()


func after_test() -> void:
	UiScale.clear_override()
	CommandQueue.clear()


func test_the_bay_of_both_refineries_lies_by_the_sims_dock_tile_for_every_facing() -> void:
	for path: String in SHEETS:
		var sheet: IsoSheetDef = load(path) as IsoSheetDef
		assert_bool(sheet.emitters.has(DockView.BAY_KIND)).is_true()
		var centre: Vector2i = Vector2i(5500, 5500)
		for facing: int in 4:
			var bay: Vector2i = DockView.bay_of(sheet, centre, facing)
			var tile: Vector2i = Buildings.turned(DOCK, 3, facing) + Vector2i(4, 4)
			var dock: Vector2i = tile * 1000 + Vector2i(500, 500)
			var note: String = "%s facing %d: bay %s, dock %s" % [path, facing, bay, dock]
			var off: Vector2 = Vector2(bay - dock)
			assert_float(off.length()).override_failure_message(note).is_less_equal(600.0)
			var out: Vector2i = (bay - centre).abs()
			assert_int(maxi(out.x, out.y)).override_failure_message(note).is_greater(1500)


func test_the_own_tanker_in_unload_at_its_home_docks_and_turns_side_on() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var tanker: int = Rig.row_of(snap, &"harvester")
	var refinery: int = Rig.row_of(snap, &"refinery")
	assert_int(_docks_after(snap, 0.0)).is_equal(2)
	var bay: Vector2i = _docks.bay_point(0)
	_stand(snap, tanker, bay + Vector2i(0, 300))
	snap.harvest_mode[tanker] = World.HarvestMode.UNLOAD
	snap.home[tanker] = snap.unit_id[refinery]
	_docks.begin(snap, _sort, 1, 1000.0, _life)
	assert_bool(_docks.is_docked(tanker)).is_true()
	assert_float(_docks.heading(tanker, 0.3)).is_equal_approx(0.0, 1e-6)
	assert_float(_docks.heading(tanker, 2.9)).is_equal_approx(PI, 1e-6)
	snap.harvest_mode[tanker] = World.HarvestMode.RETURN
	_docks.begin(snap, _sort, 1, 1100.0, _life)
	assert_bool(_docks.is_docked(tanker)).is_false()
	assert_float(_docks.heading(tanker, 0.3)).is_equal(0.3)
	snap.harvest_mode[tanker] = World.HarvestMode.UNLOAD
	snap.home[tanker] = snap.unit_id[Rig.row_of(snap, &"renew_refinery")]
	_docks.begin(snap, _sort, 1, 1200.0, _life)
	assert_bool(_docks.is_docked(tanker)).is_false()  # Not its home.


func test_an_own_tanker_unloading_on_a_ring_tile_by_a_blocked_dock_gets_no_snap_and_no_arm(
) -> void:
	# B40: with the dock tile blocked, P697e unloads the tanker on a ring tile instead.
	var snap: MatchSnapshot = _runner.snapshot
	var tanker: int = Rig.row_of(snap, &"harvester")
	var refinery: int = Rig.row_of(snap, &"refinery")
	var enemy: int = Rig.row_of(snap, &"renew_tanker")
	_docks_after(snap, 0.0)
	var bay: Vector2i = _docks.bay_point(0)
	var facing: int = Buildings.facing(
		snap.map_cols, snap.map_rows, snap.pos_x[refinery], snap.pos_y[refinery], snap.map_symmetry
	)
	var tile: Vector2i = Buildings.turned(DOCK, 3, facing) + Vector2i(4, 4)
	assert_int(_docks.dock_cell(0)).is_equal(tile.y * snap.map_cols + tile.x)
	var cells: int = snap.map_cols * snap.map_rows
	var at: int = snap.type_move_class[snap.type_index[tanker]] * cells + _docks.dock_cell(0)
	assert_int(snap.move_cost[at]).is_greater(0)  # The fixture's dock is open.
	_stand(snap, tanker, bay + Vector2i(2000, 0))  # Two tiles off: the ring tile it unloads on.
	snap.harvest_mode[tanker] = World.HarvestMode.UNLOAD
	snap.home[tanker] = snap.unit_id[refinery]
	var px: Vector2 = IsoProjection.ground_to_px(bay.x + 2000, bay.y)
	var settle: float = float(_life.dock_settle_ms)
	snap.move_cost[at] = 0  # A cliff, water or an older footprint on the dock tile.
	var enemy_at: int = snap.type_move_class[snap.type_index[enemy]] * cells
	snap.move_cost[enemy_at + _docks.dock_cell(1)] = 0  # Player 2's dock blocked too.
	_stand(snap, enemy, _docks.bay_point(1) + Vector2i(0, 400))
	_docks.begin(snap, _sort, 1, settle * 3.0, _life, true)
	assert_bool(_docks.is_docked(tanker)).is_false()
	assert_that(_docks.offset_px(tanker, px)).is_equal(Vector2.ZERO)
	assert_float(_docks.heading(tanker, 0.3)).is_equal(0.3)  # No side-on turn.
	assert_bool(_docks.bay_busy(snap.unit_id[refinery])).is_false()  # No arm.
	assert_bool(_docks.is_docked(enemy)).is_true()  # The enemy path reads public facts only.
	snap.move_cost[at] = 1  # The dock opens again: it docks exactly as before.
	_docks.begin(snap, _sort, 1, settle * 6.0, _life, true)
	assert_bool(_docks.is_docked(tanker)).is_true()
	assert_bool(_docks.bay_busy(snap.unit_id[refinery])).is_true()
	assert_float(_milli(_docks.offset_px(tanker, px))).is_equal_approx(
		float(_life.dock_view_milli), 0.5
	)


## Row 127: a refinery whose dock tile falls off the map (its cell is -1) counts as blocked, as the
## sim's `Harvest.dock_point` takes it: the own tanker unloading by it gets no snap and no arm. With
## no map at all the bay still docks as before.
func test_a_dock_tile_off_the_map_counts_as_blocked() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var tanker: int = Rig.row_of(snap, &"harvester")
	var refinery: int = Rig.row_of(snap, &"refinery")
	_docks_after(snap, 0.0)
	var bay: Vector2i = _docks.bay_point(0)
	_stand(snap, tanker, bay)
	snap.harvest_mode[tanker] = World.HarvestMode.UNLOAD
	snap.home[tanker] = snap.unit_id[refinery]
	var settle: float = float(_life.dock_settle_ms)
	_docks.begin(snap, _sort, 1, settle * 3.0, _life, true)
	assert_bool(_docks.is_docked(tanker)).is_true()  # On the map and open: it docks.
	_docks._bay_cell[0] = -1  # As `_dock_cell` gives a dock tile off the map.
	_docks.begin(snap, _sort, 1, settle * 6.0, _life, true)
	assert_bool(_docks.is_docked(tanker)).is_false()
	assert_bool(_docks.bay_busy(snap.unit_id[refinery])).is_false()
	var cols: int = snap.map_cols
	snap.map_cols = 0  # No map: every dock counts as open, as before.
	_docks.begin(snap, _sort, 1, settle * 9.0, _life, true)
	snap.map_cols = cols
	assert_bool(_docks.is_docked(tanker)).is_true()


## Row 133: a dock tile that is open but has no open side (a pocket, as on kestrel_flats 56 seed 24)
## counts as blocked, as the sim's `Harvest.dock_point` takes it: the tanker unloads on a ring tile,
## so no snap at the bay. One open side is enough to dock again.
func test_a_dock_tile_in_a_pocket_counts_as_blocked() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var tanker: int = Rig.row_of(snap, &"harvester")
	var refinery: int = Rig.row_of(snap, &"refinery")
	_docks_after(snap, 0.0)
	var bay: Vector2i = _docks.bay_point(0)
	_stand(snap, tanker, bay)
	snap.harvest_mode[tanker] = World.HarvestMode.UNLOAD
	snap.home[tanker] = snap.unit_id[refinery]
	var settle: float = float(_life.dock_settle_ms)
	_docks.begin(snap, _sort, 1, settle * 3.0, _life, true)
	assert_bool(_docks.is_docked(tanker)).is_true()
	var cols: int = snap.map_cols
	var plane: int = snap.type_move_class[snap.type_index[tanker]] * cols * snap.map_rows
	var cell: int = _docks._bay_cell[0]
	var costs: PackedByteArray = snap.move_cost.duplicate()
	var sides: PackedInt32Array = PackedInt32Array([cell - 1, cell + 1, cell - cols, cell + cols])
	for side: int in sides:
		snap.move_cost[plane + side] = 0
	assert_int(snap.move_cost[plane + cell]).is_greater(0)  # The dock tile itself stays open.
	_docks.begin(snap, _sort, 1, settle * 6.0, _life, true)
	assert_bool(_docks.is_docked(tanker)).is_false()
	assert_bool(_docks.bay_busy(snap.unit_id[refinery])).is_false()
	for side: int in sides:
		if costs[plane + side] > 0:
			snap.move_cost[plane + side] = costs[plane + side]  # One open side: it docks again.
			break
	_docks.begin(snap, _sort, 1, settle * 9.0, _life, true)
	snap.move_cost = costs
	assert_bool(_docks.is_docked(tanker)).is_true()


func test_the_snap_is_bounded_and_blends_in_and_out_over_the_settle_time() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var tanker: int = Rig.row_of(snap, &"harvester")
	_docks_after(snap, 1000.0)
	var bay: Vector2i = _docks.bay_point(0)
	_stand(snap, tanker, bay + Vector2i(1500, 0))
	snap.harvest_mode[tanker] = World.HarvestMode.UNLOAD
	snap.home[tanker] = snap.unit_id[Rig.row_of(snap, &"refinery")]
	var at: Vector2 = IsoProjection.ground_to_px(bay.x + 1500, bay.y)
	var settle: float = float(_life.dock_settle_ms)
	_docks.begin(snap, _sort, 1, 1000.0 + settle * 0.5, _life)
	var half: Vector2 = _docks.offset_px(tanker, at)
	assert_float(_milli(half)).is_equal_approx(300.0, 0.5)
	_docks.begin(snap, _sort, 1, 1000.0 + settle * 3.0, _life)
	var full: Vector2 = _docks.offset_px(tanker, at)
	assert_float(_milli(full)).is_equal_approx(float(_life.dock_view_milli), 0.5)
	assert_float(full.x).is_less(0.0)  # Toward the bay, west on the grid: left and up on screen.
	snap.harvest_mode[tanker] = World.HarvestMode.SEEK  # It leaves: the offset blends out.
	_docks.begin(snap, _sort, 1, 1000.0 + settle * 3.5, _life)
	assert_float(_milli(_docks.offset_px(tanker, at))).is_equal_approx(300.0, 0.5)
	_docks.begin(snap, _sort, 1, 1000.0 + settle * 5.0, _life)
	assert_that(_docks.offset_px(tanker, at)).is_equal(Vector2.ZERO)


func test_a_tanker_that_is_not_the_players_docks_only_on_public_facts() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var tanker: int = Rig.row_of(snap, &"renew_tanker")
	_docks_after(snap, 0.0)
	var own_bay: Vector2i = _docks.bay_point(1)  # Player 2's refinery.
	var other_bay: Vector2i = _docks.bay_point(0)
	snap.harvest_mode[tanker] = World.HarvestMode.IDLE  # Its mode is not read.
	_stand(snap, tanker, own_bay + Vector2i(0, 400))
	_docks.begin(snap, _sort, 1, 100.0, _life, true)
	assert_bool(_docks.is_docked(tanker)).is_true()
	Rig.see(snap, 1, [])  # Under the fog, on a cell the player does not see (P801): not docked.
	_docks.begin(snap, _sort, 1, 150.0, _life)
	assert_bool(_docks.is_docked(tanker)).is_false()
	snap.prev_pos_y[tanker] -= 100  # It moved in the last tick.
	_docks.begin(snap, _sort, 1, 200.0, _life, true)
	assert_bool(_docks.is_docked(tanker)).is_false()
	_stand(snap, tanker, own_bay + Vector2i(0, 700))  # Too far.
	_docks.begin(snap, _sort, 1, 300.0, _life, true)
	assert_bool(_docks.is_docked(tanker)).is_false()
	_stand(snap, tanker, other_bay)  # Player 1's bay.
	snap.harvest_mode[tanker] = World.HarvestMode.UNLOAD
	_docks.begin(snap, _sort, 1, 400.0, _life, true)
	assert_bool(_docks.is_docked(tanker)).is_false()


func test_reduced_keeps_the_sims_place_and_heading() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var tanker: int = Rig.row_of(snap, &"harvester")
	_docks_after(snap, 0.0)
	var bay: Vector2i = _docks.bay_point(0)
	_stand(snap, tanker, bay + Vector2i(0, 400))
	snap.harvest_mode[tanker] = World.HarvestMode.UNLOAD
	snap.home[tanker] = snap.unit_id[Rig.row_of(snap, &"refinery")]
	_life.reduced = true
	for frame: int in 5:
		_docks.begin(snap, _sort, 1, 1000.0 + frame * 100.0, _life)
	assert_bool(_docks.is_docked(tanker)).is_false()
	var at: Vector2 = IsoProjection.ground_to_px(bay.x, bay.y + 400)
	assert_that(_docks.offset_px(tanker, at)).is_equal(Vector2.ZERO)
	assert_float(_docks.heading(tanker, 1.0)).is_equal(1.0)


func test_the_unit_layer_draws_the_docked_rig_at_the_bay_with_its_cargo_bar_unchanged() -> void:
	var layer: UnitLayer = auto_free(UnitLayer.new())
	var camera: RtsCamera = auto_free(RtsCamera.new())
	add_child(camera)
	layer.runner = _runner
	layer.camera = camera
	layer.world_sort = _sort
	add_child(layer)
	layer.set_process(false)
	var world: World = _runner.world
	var tanker: int = Rig.row_of(_runner.snapshot, &"harvester")
	layer._process(0.0)
	var bay: Vector2i = layer.docks.bay_point(0)
	var bar: TankerCargo = (layer.rig(tanker) as UnitLayer.Rig).cargo
	var bar_at: Vector2 = bar.position
	world.pos_x[tanker] = bay.x
	world.pos_y[tanker] = bay.y + 400
	world.cargo[tanker] = world.type_harvest[world.type_index[tanker]]
	world.harvest_mode[tanker] = World.HarvestMode.UNLOAD
	world.home[tanker] = world.unit_id[Rig.row_of(_runner.snapshot, &"refinery")]
	for _frame: int in 6:  # 400 ms of match time, twice the settle time, inside the unload.
		_runner.run_ticks(1)
		layer._process(0.1)
	var snap: MatchSnapshot = _runner.snapshot
	assert_int(snap.harvest_mode[tanker]).is_equal(World.HarvestMode.UNLOAD)
	var sim_px: Vector2 = IsoProjection.ground_to_px(snap.pos_x[tanker], snap.pos_y[tanker])
	var drawn: Vector2 = layer.rig(tanker).position
	var want: Vector2 = IsoProjection.ground_to_px(bay.x, bay.y)
	assert_bool(layer.docks.is_docked(tanker)).is_true()
	assert_float(drawn.distance_to(want)).is_less(0.5)
	assert_float(drawn.distance_to(sim_px)).is_greater(1.0)
	assert_float(absf(angle_difference(layer.heading(tanker), 0.0))).is_less(0.01)
	assert_that(bar.position).is_equal(bar_at)
	var capacity: int = snap.type_harvest[snap.type_index[tanker]]
	assert_int(bar.steps).is_equal(TankerCargo.steps_of(snap.cargo[tanker], capacity))
	assert_int(snap.pos_y[tanker]).is_equal(bay.y + 400)  # The sim's place is its own.


func test_the_frame_path_allocates_nothing() -> void:
	for name: String in FRAME_PATH:
		var code: String = SourceScan.function(SCRIPT_PATH, name)
		assert_int(code.count("\n")).is_greater(2)
		for token: String in ALLOCATING:
			var note: String = "%s makes an array or grows one with %s" % [name, token]
			assert_bool(code.contains(token)).override_failure_message(note).is_false()
	var snap: MatchSnapshot = _runner.snapshot
	var tanker: int = Rig.row_of(snap, &"harvester")
	_docks_after(snap, 0.0)
	_stand(snap, tanker, _docks.bay_point(0))
	snap.harvest_mode[tanker] = World.HarvestMode.UNLOAD
	snap.home[tanker] = snap.unit_id[Rig.row_of(snap, &"refinery")]
	var at: Vector2 = IsoProjection.ground_to_px(snap.pos_x[tanker], snap.pos_y[tanker])
	for frame: int in 20:
		_docks.begin(snap, _sort, 1, frame * 16.0, _life)
	var before: int = roundi(Performance.get_monitor(Performance.OBJECT_COUNT))
	for frame: int in 200:
		_docks.begin(snap, _sort, 1, 400.0 + frame * 16.0, _life)
		_docks.offset_px(tanker, at)
		_docks.heading(tanker, 0.0)
	assert_int(roundi(Performance.get_monitor(Performance.OBJECT_COUNT))).is_equal(before)


func test_a_dock_point_is_a_buildings_one_on_the_ground() -> void:
	# Each case gets its own emitter list: an edit in place would reach the cached model and the
	# suites that load it after this one.
	var model: ArtModel = MODEL.duplicate()
	assert_array(Array(model.problems())).is_empty()
	var two: PackedStringArray = MODEL.emitters.duplicate()
	two.append("dock 0 1.9 0")
	model.emitters = two
	assert_str(", ".join(model.problems())).contains("one dock at most")
	var lifted: PackedStringArray = MODEL.emitters.duplicate()
	lifted[lifted.size() - 1] = "dock 0 1.9 0.2"
	model = MODEL.duplicate()
	model.emitters = lifted
	assert_str(", ".join(model.problems())).contains("ground point")
	# The cached model is as it was.
	assert_int(Array(MODEL.emitters).count("dock 0 1.9 0")).is_equal(1)


## Makes the bays of `snap` at match time `now_ms` and returns how many there are.
func _docks_after(snap: MatchSnapshot, now_ms: float) -> int:
	_docks.begin(snap, _sort, 1, now_ms, _life)
	return _docks.bay_count()


## Puts row `row` at `at`, standing still since the last tick.
func _stand(snap: MatchSnapshot, row: int, at: Vector2i) -> void:
	snap.pos_x[row] = at.x
	snap.pos_y[row] = at.y
	snap.prev_pos_x[row] = at.x
	snap.prev_pos_y[row] = at.y


## The ground length of world px `px`, milli-tiles.
func _milli(px: Vector2) -> float:
	var tiles: Vector2 = IsoProjection.px_to_tiles(px)
	return tiles.length() * 1000.0
