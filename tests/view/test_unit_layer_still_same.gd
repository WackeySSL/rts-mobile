extends GdUnitTestSuite
## Row 274, part 3: `UnitLayer._update_rigs` leaves a rig alone that stands where the last frame put
## it, and takes the bearing of two standing units without interpolating. Every rig must stand, face
## and show what it did: each perf arena is played twice, once with the old pass
## (`tests/support/moving_units.gd`), four frames to a tick, and all the layer holds and draws is
## compared byte for byte after every frame. On the way the view zooms, pans and is resized, the
## selection comes and goes, fog and reduced effects switch, units die and spawn, a squad boards and
## comes back, and a new match starts. The rows left alone are pinned in a count, and so is the work
## on tick frames (the dearest ones): no look for a wall more than the old pass did there, and no
## rest field written for a rig that drives on.

const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const MovingUnits: GDScript = preload("res://tests/support/moving_units.gd")
const OldSquadPoses: GDScript = preload("res://tests/support/old_squad_poses.gd")
const HillMatch: GDScript = preload("res://tests/support/hill_match.gd")
const TICKS: int = 450
const FRAMES: int = 4
const FRAME_S: float = 1.0 / 60.0

var _arena: Node2D = null
var _calls: Array[String] = []
var _now: Array[int] = [0]
var _rows: int = 0  ## Rows with a rig, over the frames of the last run.
var _kept: int = 0  ## Those of them left where they stood.
var _walled: int = 0  ## Those of them asked for a silhouette.
var _looks: PackedInt32Array = PackedInt32Array()  ## Per tick frame: rigs whose wall was read.
var _tick_rows: int = 0  ## Rows with a rig on the tick frames.
var _tick_kept: int = 0  ## Rows left alone on the tick frames.
var _tick_calm: int = 0  ## Those of them that took the short way (`RigCalm`).
var _rests: int = 0  ## Rigs that came to rest or left it on the tick frames.
var _waste: int = 0  ## Rigs that wrote rest fields there, though they had no rest and got none.
var _aboard: Array[int] = []  ## A squad that left the rows: id, owner, type, hp, x, y.
var _data: LifeSettings = load("res://data/life_settings.tres")  ## The one the arenas share.


func after_test() -> void:
	_close()
	_data.reduced = false
	CommandQueue.clear()


func test_the_air_arena_stands_the_same() -> void:
	_same(PerfHud.ARENA_AIR, 0.3, 0.2)


func test_the_bases_arena_stands_the_same() -> void:
	_same(PerfHud.ARENA_BASES, 0.4, 0.35)


func test_the_support_arena_stands_the_same() -> void:
	_same(PerfHud.ARENA_SUPPORT, 0.3, 0.3)


func test_the_ai_arena_stands_the_same() -> void:
	_same(PerfHud.ARENA_AI_4B, 0.2, 0.15)


func test_a_rig_that_is_moved_away_and_back_is_placed_again() -> void:
	_open(PerfHud.ARENA_AIR, false)
	var units: UnitLayer = _arena.unit_layer
	var snap: MatchSnapshot = _arena.runner.snapshot
	var row: int = 0
	while units._rigs[row] == null:
		row += 1
	_stand(snap, row, 9000, 9000)
	units._process(FRAME_S)
	units._process(FRAME_S)
	assert_int((units._rigs[row] as UnitRig).rest_x).is_equal(9000)
	snap.pos_x[row] = 9400  # One tick away, one back, both drawn.
	units._process(FRAME_S)
	assert_int((units._rigs[row] as UnitRig).rest_x).is_equal(-1)
	_stand(snap, row, 9000, 9000)
	units._process(FRAME_S)
	assert_vector(units._rigs[row].position).is_equal(IsoProjection.ground_to_px(9000, 9000))
	_stand(snap, row, 9000, 9001)  # A tick the frame did not see: it stands elsewhere.
	units._process(FRAME_S)
	assert_vector(units._rigs[row].position).is_equal(IsoProjection.ground_to_px(9000, 9001))


## A unit that comes to rest by a wall in a tick no frame drew, first seen on a frame its half of
## the stagger skips: its wall is still read on the next frame.
func test_a_rig_that_rests_on_a_skipped_frame_still_reads_its_wall() -> void:
	_open(PerfHud.ARENA_BASES, false)
	var units: UnitLayer = _arena.unit_layer
	var snap: MatchSnapshot = _arena.runner.snapshot
	var row: int = 0
	while units._rigs[row] == null:
		row += 1
	var spots: Array[Vector2i] = []  # One by a wall, one away from every wall.
	for by_wall: bool in [true, false]:
		var cell: int = 0
		while _arena.wall_layer.is_near(cell) != by_wall:
			cell += 1
		var wide: int = snap.map_cols
		spots.append(Vector2i(cell % wide, cell / wide) * 1000 + Vector2i(500, 500))
		assert_int(snap.cell_of(spots[-1].x, spots[-1].y)).is_equal(cell)
	var skipped: Array[int] = [0, 0]
	units._process(FRAME_S)
	for jump: int in 8:
		var away: int = (jump / 2 + jump) % 2  # Both ways on both halves.
		_stand(snap, row, spots[away].x, spots[away].y)
		snap.tick += 1
		units._process(FRAME_S)
		skipped[away] += units._flips.owed[row]
		units._process(FRAME_S)
		assert_bool((units._rigs[row] as UnitRig).silhouette.near).is_equal(away == 0)
	assert_int(skipped[0]).is_greater(0)
	assert_int(skipped[1]).is_greater(0)


## A real map: tanks on a plateau, on a ramp and below stand and are left alone, one drives up a
## ramp, stops and drives on, and the relief itself changes under them all.
func test_rigs_on_high_ground_stand_the_same() -> void:
	var want: Array[int] = _climb(HillMatch.HIGHLAND, true)
	_close()
	assert_array(_climb(HillMatch.HIGHLAND, false)).is_equal(want)


## Row 283: the loop asks the relief only for a point whose cell is not low. Over every edge between
## a low cell and a ramp or high ground, both ways, a rig has the lift of the point it is drawn at.
func test_a_rig_that_crosses_an_edge_has_the_lift_of_its_point() -> void:
	_open(PerfHud.ARENA_UNITS, false, load(HillMatch.HIGHLAND) as ScenarioDef)
	var units: UnitLayer = _arena.unit_layer
	var runner: MatchRunner = _arena.runner
	var snap: MatchSnapshot = runner.snapshot
	var field: ReliefField = _arena.world_sort.relief
	var row: int = 0
	while units._rigs[row] == null:
		row += 1
	var edges: int = 0
	var lifted: int = 0
	for cell: int in field.height.size():
		if field.height[cell] == MapRelief.LOW:
			continue
		var here: Vector2i = Vector2i(cell % field.cols, cell / field.cols)
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var there: Vector2i = here + side
			var beside: int = there.y * field.cols + there.x
			if there.x < 0 or there.x >= field.cols or beside < 0 or beside >= field.height.size():
				continue
			if field.height[beside] != MapRelief.LOW:
				continue
			edges += 1
			var a: Vector2i = there * 1000 + Vector2i(500, 500) + side * -300
			var b: Vector2i = here * 1000 + Vector2i(500, 500) + side * 300
			if edges % 2 == 0:  # The other way.
				a = b
				b = there * 1000 + Vector2i(500, 500) + side * -300
			snap.prev_pos_x[row] = a.x
			snap.prev_pos_y[row] = a.y
			snap.pos_x[row] = b.x
			snap.pos_y[row] = b.y
			for frame: int in FRAMES:
				runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK * frame / FRAMES
				units._process(FRAME_S)
				var want: int = field.lift_between(a.x, a.y, b.x, b.y, runner.alpha())
				if (units._rigs[row] as UnitRig).lift != want:
					fail(
						(
							"cell %s to %s, frame %d: the lift is not its point's"
							% [there, here, frame]
						)
					)
					return
				lifted += int(want > 0)
	assert_int(edges).is_greater(50)
	assert_int(lifted).is_greater(50)


func test_rigs_on_kestrel_flats_stand_the_same() -> void:
	var want: Array[int] = _climb(HillMatch.KESTREL, true)
	_close()
	assert_array(_climb(HillMatch.KESTREL, false)).is_equal(want)


## The picture of every frame of the climb.
func _climb(scenario: String, old: bool) -> Array[int]:
	_open(PerfHud.ARENA_UNITS, old, load(scenario) as ScenarioDef)
	var units: UnitLayer = _arena.unit_layer
	var runner: MatchRunner = _arena.runner
	var hill: HillMatch = HillMatch.new(runner)
	var lifts: Dictionary[int, bool] = {}
	var kept: PackedInt32Array = PackedInt32Array()
	var shown: Array[int] = []
	for tick: int in 240:
		match tick:
			5:
				units.set_selected(runner.snapshot.unit_id)
			20:
				hill.drive_to_slope()
			120:
				hill.drive_to_top()
			200:
				_arena.world_sort.set_relief(ReliefField.new())
			210:
				_arena.world_sort.set_relief(HillMatch.all_high(runner.snapshot))
			220:
				_arena.world_sort.set_relief(HillMatch.own_field(runner.snapshot))
		runner.paused = false
		runner.run_ticks(1)
		runner.paused = true
		for frame: int in FRAMES:
			runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK * frame / FRAMES
			_now[0] += 16
			var before: int = units.still_rows
			units._process(FRAME_S)
			kept.append(units.still_rows - before)
			shown.append(hash(_picture(units)))
			if tick < 200:
				lifts[_rig_of(hill.ids[3]).lift] = true
		if tick == 199 and scenario == HillMatch.HIGHLAND:  # High, on the slope, low.
			assert_int(_rig_of(hill.ids[0]).lift).is_equal(Relief.LIFT_PX)
			assert_int(_rig_of(hill.ids[1]).lift).is_between(1, Relief.LIFT_PX - 1)
			assert_int(_rig_of(hill.ids[2]).lift).is_equal(0)
	if scenario == HillMatch.HIGHLAND:
		assert_bool(lifts.has(0) and lifts.has(Relief.LIFT_PX)).is_true()
		assert_int(lifts.size()).is_greater(5)  # The driver's way up the slope.
	assert_bool(hill.on_top(runner.snapshot)).is_true()
	if not old:
		assert_int(kept[199 * FRAMES]).is_equal(units.rig_count())  # All stand: all are left alone.
		for tick: int in [200, 210, 220]:  # A new relief places them all again, once.
			assert_int(kept[tick * FRAMES]).is_equal(0)
			assert_int(kept[tick * FRAMES + 1]).is_equal(units.rig_count())
	return shown


func _rig_of(id: int) -> UnitRig:
	return _arena.unit_layer.rig(_arena.runner.snapshot.index_of(id)) as UnitRig


func _stand(snap: MatchSnapshot, row: int, x: int, y: int) -> void:
	snap.pos_x[row] = x
	snap.pos_y[row] = y
	snap.prev_pos_x[row] = x
	snap.prev_pos_y[row] = y


## Plays arena `kind` with the old pass and the new; at least the part `least` of the rigs seen
## was left alone, and at least the part `calm` of those on the tick frames took the short way.
func _same(kind: String, least: float, calm: float) -> void:
	var want: Array[int] = _play(kind, true)
	var looks: PackedInt32Array = _looks
	assert_int(_kept).is_equal(0)
	_close()
	var got: Array[int] = _play(kind, false)
	assert_int(got.size()).is_equal(want.size())
	for frame: int in got.size():
		if got[frame] != want[frame]:
			fail("%s: frame %d does not show the old pass's" % [kind, frame])
			return
	print("STILL ROWS %s: %d of %d, by a wall %d" % [kind, _kept, _rows, _walled])
	var sums: Array[int] = [0, 0]
	var more: int = 0
	for tick: int in looks.size():
		sums[0] += looks[tick]
		sums[1] += _looks[tick]
		more += int(_looks[tick] > looks[tick])
	var line: String = "TICK FRAMES %s: looks %d, before %d; kept %d of %d; rests %d, wasted %d"
	print(line % [kind, sums[1], sums[0], _tick_kept, _tick_rows, _rests, _waste])
	print("CALM %s: %d of the tick frames' %d" % [kind, _tick_calm, _tick_rows])
	assert_float(float(_tick_calm) / float(_tick_rows)).is_greater(calm)
	assert_float(float(sums[1]) / float(sums[0])).is_less(0.25)  # Only in a new cell (row 283).
	assert_int(more).is_equal(0)  # Nothing moved onto the dearest frame.
	assert_int(_waste).is_equal(0)
	assert_int(_rests).is_between(1, _tick_rows / 10)
	assert_float(float(_walled) / float(_rows)).is_between(0.01, 0.35)  # The others are not asked.
	assert_float(float(_kept) / float(_rows)).is_greater(least)


func _open(kind: String, old: bool, scenario: ScenarioDef = null) -> void:
	_now[0] = 1000
	_arena = ArenaRig.make(_calls)
	_arena.arena_kind = kind
	if scenario != null:
		_arena.scenario = scenario
	# No sounds: the audio server frees one that is cut off later, in the next suite's object count.
	_arena.get_node(^"BattleSounds").free()
	if old:
		var layer: UnitLayer = _arena.unit_layer
		var kept: Dictionary = {}
		for property: StringName in [&"runner", &"camera", &"world_sort", &"walls"]:
			kept[property] = layer.get(property)
		for property: StringName in [&"reveal_enemies", &"stagger", &"turn_rate", &"life"]:
			kept[property] = layer.get(property)
		layer.set_script(MovingUnits)
		for property: StringName in kept:
			layer.set(property, kept[property])
	add_child(_arena)
	_arena.runner.paused = true
	_arena.wall_layer._process(FRAME_S)  # The match's relief: without it every map is flat.
	assert_bool(_arena.world_sort.relief.flat()).is_equal(kind == PerfHud.ARENA_AIR)
	_arena.unit_layer.clock = func() -> int: return _now[0]
	if old:
		var units: UnitLayer = _arena.unit_layer
		units._poses = OldSquadPoses.new(units.world_sort, units._rig_life)


func _play(kind: String, old: bool) -> Array[int]:
	_open(kind, old)
	var units: UnitLayer = _arena.unit_layer
	var runner: MatchRunner = _arena.runner
	assert_bool(units.get_script() == MovingUnits).is_equal(old)
	_rows = 0
	_kept = 0
	_walled = 0
	_looks = PackedInt32Array()
	_tick_kept = 0
	_tick_rows = 0
	_tick_calm = 0
	_rests = 0
	_waste = 0
	var before: int = units.still_rows
	var shown: Array[int] = []
	for tick: int in TICKS:
		_disturb(tick, units, runner)
		runner.paused = false
		runner.run_ticks(1)
		runner.paused = true
		var frames: int = 1 if tick >= 140 and tick < 175 else FRAMES  # One: every frame has a tick.
		_tick_rows += units.rig_count()
		for frame: int in frames:
			runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK * frame / FRAMES
			_now[0] += 16
			var rests: Dictionary = _rests_of(units) if frame == 0 else {}
			var still: int = units.still_rows
			var calm: int = units._calm.rows
			units._process(FRAME_S)
			if frame == 0:
				_tick_kept += units.still_rows - still
				_tick_calm += units._calm.rows - calm
				_count_tick_frame(units, rests)
			_arena.wall_layer._process(FRAME_S)  # After the units, as in the scene.
			_rows += units.rig_count()
			_walled += units._walled_count
			shown.append(hash(_picture(units)))
	_kept = units.still_rows - before
	return shown


## The rest fields of every rig, by rig.
func _rests_of(units: UnitLayer) -> Dictionary:
	var all: Dictionary = {}
	for node: Node2D in units._rigs:
		var rig: UnitRig = node as UnitRig
		if rig != null:
			all[rig] = [rig.rest_x, rig.rest_y, rig.rest_at, rig.rest_field]
	return all


## Counts the work of a tick's first frame: a look leaves the new tick in the silhouette, and the
## rest fields are compared with `before`.
func _count_tick_frame(units: UnitLayer, before: Dictionary) -> void:
	var looks: int = 0
	var after: Dictionary = _rests_of(units)
	for rig: UnitRig in after:
		if rig.silhouette != null and rig.silhouette.tick == _arena.runner.snapshot.tick:
			looks += 1
		if not before.has(rig) or before[rig] == after[rig]:
			continue
		if before[rig][0] == -1 and rig.rest_x == -1:
			_waste += 1
		else:
			_rests += 1
	_looks.append(looks)


## What changes under the layer on the way, the same in both runs.
func _disturb(tick: int, units: UnitLayer, runner: MatchRunner) -> void:
	var camera: RtsCamera = _arena.camera
	match tick:
		20:
			camera.zoom = Vector2.ONE * 1.5
		30:
			camera.position += Vector2(300.0, -200.0)
		40:
			units.set_selected(PackedInt32Array())
		60:
			units.set_selected(runner.snapshot.unit_id)
		80:
			units._resize_rings()
		100, 220:
			units.reveal_enemies = false
		130, 290:  # Shots of units with no target too: their turrets turn at once.
			for id: int in runner.snapshot.unit_id:
				units._shots._by_id[id] = 1.0
		250, 270:  # Units at rest go out of the view and come back.
			camera.position += Vector2(1500.0 if tick == 250 else -1500.0, 0.0)
		160, 240:
			units.reveal_enemies = true
		180:
			_data.reduced = true
		200:
			_data.reduced = false
		300:
			camera.zoom = Vector2.ONE * 0.75
		320:
			_board(runner.world)
		340:
			_leave(runner.world)
		360:
			_arena.world_sort.set_relief(HillMatch.all_high(runner.snapshot))
		380:
			_arena.world_sort.set_relief(HillMatch.own_field(runner.snapshot))
		400:
			runner.start()
			runner.paused = true


## Takes the first unit out of the rows, as a carrier does, and puts it back 20 ticks later with its
## old id (`World.insert_row`).
func _board(world: World) -> void:
	var row: int = 0
	while world.type_foot_w[world.type_index[row]] > 0:
		row += 1
	_aboard = [world.unit_id[row], world.owner[row], world.type_index[row], world.hp[row]]
	_aboard.append_array([world.pos_x[row], world.pos_y[row]])
	world.hp[row] = 0


func _leave(world: World) -> void:
	var a: Array[int] = _aboard
	assert_int(world.insert_row(a[0], a[1], a[2], a[3], a[4], a[5])).is_greater_equal(0)


## Everything the layer holds and shows of its rows, as bytes.
func _picture(units: UnitLayer) -> PackedByteArray:
	var all: Array = [units._ids, units._frames, units._walk, units._heading, units._aim]
	all.append_array([units._turret, units._ringed, units._flips.owed, units._rig_life.writes])
	for row: int in units._rigs.size():
		var rig: UnitRig = units._rigs[row] as UnitRig
		if rig == null:
			continue
		all.append_array([rig.position, rig.visible, rig.lift, rig.shift, rig.brace])
		if rig.silhouette != null:
			all.append_array([rig.silhouette.on, rig.silhouette.writes])
			for sil: Sprite2D in rig.silhouette.sprites:
				if sil != null and sil.visible:
					all.append_array([sil.region_rect, sil.offset, sil.scale])
		for part: int in UnitLayer.PARTS:
			var sprite: Sprite2D = units._layers[row * UnitLayer.PARTS + part]
			if sprite != null:
				all.append_array([sprite.region_rect, sprite.position, sprite.offset])
		if rig.ring != null and rig.ring.visible:
			all.append_array([rig.ring.position, rig.ring.scale])
	return var_to_bytes(all)


func _close() -> void:
	if is_instance_valid(_arena):
		ArenaRig.close(self, _arena)
	_arena = null
