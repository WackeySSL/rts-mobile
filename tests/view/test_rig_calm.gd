extends GdUnitTestSuite
## Row 274, part 8: a calm rig (`RigCalm`) is left alone until something wakes it. Each way back to
## the full pass, one by one; that the picture stays the same is `test_unit_layer_still_same.gd`'s.

const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const DockedRow: GDScript = preload("res://tests/support/docked_row.gd")
const FRAME_S: float = 1.0 / 60.0
const MARK: float = 1.0e30  ## A `calm_to` no rig is given: a full pass takes it away.

var _arena: Node2D = null
var _calls: Array[String] = []
var _units: UnitLayer = null
var _snap: MatchSnapshot = null
var _row: int = -1  ## A calm vehicle with a turret, in view and off every dock.
var _data: LifeSettings = load("res://data/life_settings.tres")  ## The one the arenas share.


func before_test() -> void:
	_arena = ArenaRig.make(_calls)
	_arena.arena_kind = PerfHud.ARENA_BASES
	# No sounds: the audio server frees one that is cut off later, in the next suite's object count.
	_arena.get_node(^"BattleSounds").free()
	add_child(_arena)
	_arena.runner.paused = true
	_arena.wall_layer._process(FRAME_S)
	_units = _arena.unit_layer
	for tick: int in 6:
		_tick()
	_row = _calm_row(true)


func after_test() -> void:
	ArenaRig.close(self, _arena)
	_arena = null
	_units = null
	_snap = null
	_data.reduced = false
	CommandQueue.clear()


func test_a_calm_rig_stays_calm_through_frames_and_ticks() -> void:
	var before: int = _units._calm.rows
	assert_bool(_wakes(func() -> void: pass)).is_false()
	assert_int(_units._calm.rows).is_greater(before)
	_snap.tick += 1
	assert_bool(_wakes(func() -> void: pass)).is_false()


func test_a_move_wakes_it() -> void:
	assert_bool(_wakes(func() -> void: _snap.pos_x[_row] += 100)).is_true()


func test_a_place_it_came_to_unseen_wakes_it() -> void:
	var jump: Callable = func() -> void:
		_snap.pos_y[_row] += 1000
		_snap.prev_pos_y[_row] += 1000
	assert_bool(_wakes(jump)).is_true()
	var at: Vector2 = IsoProjection.ground_to_px(_snap.pos_x[_row], _snap.pos_y[_row])
	assert_vector(_rig().rest_at).is_equal(at)


func test_a_target_wakes_it_and_it_is_awake_until_the_target_is_gone() -> void:
	assert_bool(_wakes(func() -> void: _aim_at(_other()))).is_true()
	_frames(200)
	assert_float(_rig().calm_to).is_equal(-1.0)
	assert_float(_units._turret[_row]).is_not_equal(_units._heading[_row])
	_snap.target_row[_row] = -1  # It died, and the sim still holds its id: the turret stays.
	_frames(3)
	assert_float(_rig().calm_to).is_equal(-1.0)
	_snap.target[_row] = 0  # Let go: the turret turns back first, then the rig is calm.
	_frames(1)
	assert_float(_rig().calm_to).is_equal(-1.0)
	_frames(200)
	assert_float(_rig().calm_to).is_greater(0.0)
	assert_float(_units._turret[_row]).is_equal(_units._heading[_row])


func test_a_shot_without_a_target_wakes_it_and_turns_the_barrel() -> void:
	var fire: Callable = func() -> void: _units._shots._by_id[_snap.unit_id[_row]] = 2.0
	assert_bool(_wakes(fire)).is_true()
	assert_float(_units._turret[_row]).is_equal(2.0)
	assert_float(_rig().calm_to).is_equal(-1.0)


func test_the_fog_wakes_an_enemy_it_hides_and_shows() -> void:
	_units.reveal_enemies = false
	var player: int = FogLayer.local_player_of(_arena.runner)
	var enemy: int = 0
	while _units._rigs[enemy] == null or _snap.owner[enemy] == player or not _stands(enemy):
		enemy += 1
	_row = enemy
	var cell: int = _snap.cell_of(_snap.pos_x[_row], _snap.pos_y[_row])
	var at: int = (player - 1) * _snap.fog.cells + cell
	for seen: int in [1, 0, 1]:
		_snap.fog.visible[at] = seen
		_frames(4)
		assert_float(_rig().calm_to).is_greater(0.0)
		assert_bool(_rig().visible).is_equal(seen == 1)
		assert_bool(_wakes(func() -> void: _snap.fog.visible[at] = 1 - seen)).is_true()
		assert_bool(_rig().visible).is_equal(seen == 0)


func test_the_view_wakes_it_when_it_leaves_or_comes_in_not_when_it_only_pans() -> void:
	var camera: RtsCamera = _arena.camera
	assert_bool(_wakes(func() -> void: camera.position.x += 2.0)).is_false()
	assert_bool(_wakes(func() -> void: _units.camera = _far_camera())).is_true()
	assert_bool(_wakes(func() -> void: _units.camera = camera)).is_true()


func test_the_end_of_its_idle_span_wakes_it() -> void:
	var to: float = _rig().calm_to
	assert_float(to).is_equal(_rig().idle.look_to)
	assert_float(to).is_less(INF)
	var now: float = LifeClock.ms(_snap, _arena.runner.alpha())
	_snap.tick += ceili((to - now) * Sim.TICK_RATE / 1000.0) + 1
	_frames(2)  # The stagger may make it wait for one.
	assert_float(_rig().calm_to).is_greater(to)


func test_a_squad_wakes_for_its_idle_pose() -> void:
	for tick: int in 120:  # They walk at first.
		_tick()
	_row = _calm_row(false)
	var to: float = _rig().calm_to
	assert_float(to).is_equal(_rig().idle.pose_to)
	var now: float = LifeClock.ms(_snap, _arena.runner.alpha())
	_snap.tick += ceili((to - now) * Sim.TICK_RATE / 1000.0) + 1
	_frames(2)
	assert_float(_rig().calm_to).is_greater(to)


func test_reduced_effects_wake_it_both_ways() -> void:
	assert_bool(_wakes(func() -> void: _data.reduced = true)).is_true()
	assert_bool(_wakes(func() -> void: _data.reduced = false)).is_true()


func test_a_new_relief_wakes_it() -> void:
	var sort: WorldSort = _arena.world_sort
	assert_bool(_wakes(func() -> void: sort.set_relief(ReliefField.new()))).is_true()


func test_setting_up_wakes_it() -> void:
	assert_bool(_wakes(func() -> void: _snap.deploy_cell[_row] = 5)).is_true()


func test_a_dock_wakes_it() -> void:
	var docks: DockView = DockedRow.new()
	_units.docks = docks
	assert_bool(_wakes(func() -> void: docks.set(&"row", _row))).is_true()


func test_a_wall_by_it_keeps_it_awake_and_new_walls_wake_it() -> void:
	var walls: WallLayer = _arena.wall_layer
	assert_bool(_wakes(func() -> void: walls._cover += 1)).is_true()
	var cell: int = 0
	while not walls.is_near(cell):
		cell += 1
	_snap.pos_x[_row] = cell % _snap.map_cols * 1000 + 500
	_snap.pos_y[_row] = cell / _snap.map_cols * 1000 + 500
	_snap.prev_pos_x[_row] = _snap.pos_x[_row]
	_snap.prev_pos_y[_row] = _snap.pos_y[_row]
	_snap.tick += 1
	_frames(6)
	assert_bool(_rig().silhouette.near).is_true()
	assert_float(_rig().calm_to).is_equal(-1.0)


## Its calm is the rig's, not the row's: a unit before it goes, and it is calm in its new row.
func test_it_stays_calm_when_its_row_moves() -> void:
	var rig: UnitRig = _rig()
	var world: World = _arena.runner.world
	world.hp[0] = 0
	assert_int(_row).is_greater(0)
	_tick()
	assert_object(_units._rigs[_row - 1]).is_same(rig)
	_row -= 1
	_frames(3)
	assert_float(rig.calm_to).is_greater(0.0)
	assert_bool(_wakes(func() -> void: pass)).is_false()


func test_a_rig_out_of_the_pool_is_awake() -> void:
	var rig: UnitRig = _rig()
	rig.calm_to = MARK
	_units._pool_rig(rig)
	var none: Array[Sprite2D] = []
	var sheets: Array[IsoSheetDef] = []
	var made: Node2D = _units._new_rig(_snap, _row, none, sheets, PackedInt32Array())
	assert_object(made).is_same(rig)
	assert_float(rig.calm_to).is_equal(-1.0)
	_units._rigs[_row] = null
	rig.free()  # It has no parent: the merge gives a new rig one.


func test_a_new_match_wakes_them_all() -> void:
	for row: int in _units._rigs.size():
		if _units._rigs[row] != null:
			(_units._rigs[row] as UnitRig).calm_to = MARK
	_arena.runner.start()
	_arena.runner.paused = true
	_frames(1)
	for row: int in _units._rigs.size():
		if _units._rigs[row] != null:
			assert_float((_units._rigs[row] as UnitRig).calm_to).is_not_equal(MARK)


## Whether `change` sends the calm rig of `_row` through the full pass in the next frame.
func _wakes(change: Callable) -> bool:
	_frames(4)
	assert_float(_rig().calm_to).is_greater(0.0)
	_rig().calm_to = MARK
	change.call()
	_units._process(FRAME_S)
	var woken: bool = _rig().calm_to != MARK
	if not woken:
		_rig().calm_to = -1.0
	return woken


func _rig() -> UnitRig:
	return _units._rigs[_row] as UnitRig


func _frames(count: int) -> void:
	for frame: int in count:
		_units._process(FRAME_S)


func _tick() -> void:
	_arena.runner.paused = false
	_arena.runner.run_ticks(1)
	_arena.runner.paused = true
	_snap = _arena.runner.snapshot
	_frames(2)


func _stands(row: int) -> bool:
	return (_units._rigs[row] as UnitRig).calm_to > 0.0


## The last calm vehicle with a turret in view, or the last calm squad; its idle span ends.
func _calm_row(vehicle: bool) -> int:
	for row: int in range(_units._rigs.size() - 1, 0, -1):
		var rig: UnitRig = _units._rigs[row] as UnitRig
		if rig == null or rig.calm_to <= 0.0 or rig.calm_to == INF:
			continue
		if rig.calm_walks != vehicle and (rig.calm_in_view or not vehicle):
			return row
	fail("no calm rig")
	return -1


## A row well aside of where `_row`'s hull points.
func _other() -> int:
	for row: int in _snap.unit_count():
		var to: Vector2 = Vector2(
			_snap.pos_x[row] - _snap.pos_x[_row], _snap.pos_y[row] - _snap.pos_y[_row]
		)
		if row != _row and absf(angle_difference(to.angle(), _units._heading[_row])) > 0.8:
			return row
	return 0


func _aim_at(row: int) -> void:
	_snap.target[_row] = _snap.unit_id[row]
	_snap.target_row[_row] = row


func _far_camera() -> RtsCamera:
	var camera: RtsCamera = auto_free(RtsCamera.new())
	add_child(camera)
	camera.position = Vector2(-90000.0, -90000.0)
	return camera
