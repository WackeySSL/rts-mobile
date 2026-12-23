extends GdUnitTestSuite
## Row 274, second part: when units only die, `UnitLayer` takes their rows out of its tables
## (`RowDrops`) and `BuildingLayer` looks its entries' rows up, where both walked every row of the
## snapshot before. The tables must be what the walk leaves: each perf arena is played twice, once
## with the walk forced on every change, and every table is compared after every tick, with every
## unit of the local player selected and the rigs turning. The walks are pinned in counts.

const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const WalkingUnits: GDScript = preload("res://tests/support/walking_units.gd")
const TICKS: int = 900
const FRAME_S: float = 1.0 / 60.0

var _arena: Node2D = null
var _calls: Array[String] = []
var _now: Array[int] = [0]
var _counts: Array[int] = [0, 0, 0, 0]  ## Changes, deaths alone, both layers' walks before the run.


func after_test() -> void:
	_close()
	CommandQueue.clear()


func test_the_air_arena_keeps_the_same_tables() -> void:
	_same(PerfHud.ARENA_AIR, 100)


func test_the_bases_arena_keeps_the_same_tables() -> void:
	_same(PerfHud.ARENA_BASES, 40)


func test_the_support_arena_keeps_the_same_tables() -> void:
	_same(PerfHud.ARENA_SUPPORT, 40)


func test_the_ai_arena_keeps_the_same_tables() -> void:
	_same(PerfHud.ARENA_AI_4B, 20)


func test_find_names_only_rows_that_went_and_nothing_else() -> void:
	var ids: PackedInt32Array = PackedInt32Array([1, 3, 4, 7, 9])
	var owners: PackedInt32Array = PackedInt32Array([1, 2, 1, 2, 1])
	assert_array(_find(ids, owners, [3, 7], [2, 2])).is_equal([0, 2, 4])
	assert_array(_find(ids, owners, [1, 3, 4, 7], [1, 2, 1, 2])).is_equal([4])
	assert_array(_find(ids, owners, [], [])).is_equal([0, 1, 2, 3, 4])
	assert_array(_find(ids, owners, [1, 3, 4, 7, 9], [1, 2, 1, 2, 1])).is_empty()  # Nothing went.
	assert_array(_find(ids, owners, [1, 3, 4, 10], [1, 2, 1, 2])).is_empty()  # One came as well.
	assert_array(_find(ids, owners, [1, 2, 4, 9], [1, 2, 1, 1])).is_empty()  # Between two.
	assert_array(_find(ids, owners, [1, 3, 4, 9], [1, 1, 1, 1])).is_empty()  # A claim as well.
	var rows: PackedInt32Array = PackedInt32Array([0, 2, 3, 4])
	RowDrops.follow(rows, PackedInt32Array([1, 2]))
	assert_array(rows).is_equal([0, 1, 2])
	RowDrops.follow(rows, PackedInt32Array([3, 5]))  # Behind them all.
	assert_array(rows).is_equal([0, 1, 2])


func _find(
	ids: PackedInt32Array, owners: PackedInt32Array, now: Array, now_owners: Array
) -> PackedInt32Array:
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.unit_id = PackedInt32Array(now)
	snap.owner = PackedInt32Array(now_owners)
	return RowDrops.find(ids, owners, snap)


## Plays arena `kind` with the walks and without, and compares every tick. At least `deaths` changes
## of the rows were deaths alone, and none of those walked the rows.
func _same(kind: String, deaths: int) -> void:
	var want: Array[PackedByteArray] = _play(kind, true)
	_close()
	var got: Array[PackedByteArray] = _play(kind, false)
	for tick: int in TICKS:
		if got[tick] != want[tick]:
			fail("%s: the tables of tick %d are not the walk's" % [kind, tick + 1])
			return
	assert_int(_counts[1]).is_greater(deaths)
	assert_int(_arena.unit_layer.row_walks - _counts[2]).is_less_equal(_counts[0] - _counts[1])
	assert_int(_arena.building_layer._row_walks - _counts[3]).is_less_equal(_counts[0] - _counts[1])
	print("ROWS GONE %s: %d changes, %d deaths alone" % [kind, _counts[0], _counts[1]])


func _play(kind: String, walking: bool) -> Array[PackedByteArray]:
	_now[0] = 1000
	_arena = ArenaRig.make(_calls)
	_arena.arena_kind = kind
	# No sounds: the audio server frees one that is cut off later, in the next suite's object count.
	_arena.get_node(^"BattleSounds").free()
	if walking:
		var set_up: UnitLayer = _arena.unit_layer
		var kept: Dictionary = {}
		for property: StringName in [&"runner", &"camera", &"world_sort", &"walls"]:
			kept[property] = set_up.get(property)
		for property: StringName in [&"reveal_enemies", &"stagger", &"turn_rate", &"life"]:
			kept[property] = set_up.get(property)
		set_up.set_script(WalkingUnits)
		for property: StringName in kept:
			set_up.set(property, kept[property])
	add_child(_arena)
	_arena.wall_layer._process(FRAME_S)  # The match's relief: without it every map is flat.
	assert_bool(_arena.world_sort.relief.flat()).is_equal(kind == PerfHud.ARENA_AIR)
	var units: UnitLayer = _arena.unit_layer
	var buildings: BuildingLayer = _arena.building_layer
	assert_bool(units.get_script() == WalkingUnits).is_equal(walking)
	var runner: MatchRunner = _arena.runner
	runner.paused = true
	runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK / 2
	units.clock = func() -> int: return _now[0]
	_arena._select_own_units()
	units.sync_rows()  # The match's first rows are a walk, before the run.
	buildings.sync_rows()
	_counts = [0, 0, units.row_walks, buildings._row_walks]
	var tables: Array[PackedByteArray] = []
	var ids: PackedInt32Array = runner.snapshot.unit_id
	var version: int = runner.snapshot.rows_version
	for tick: int in TICKS:
		if walking:
			buildings._top_id = 0  # A building could be new: it walks.
		runner.paused = false
		runner.run_ticks(1)
		runner.paused = true
		_now[0] += 67
		units._process(FRAME_S)
		buildings._process(FRAME_S)
		var now: PackedInt32Array = runner.snapshot.unit_id
		if runner.snapshot.rows_version != version:
			version = runner.snapshot.rows_version
			_counts[0] += 1
			_counts[1] += int(now.size() < ids.size() and now[-1] <= ids[-1])
			ids = now
		tables.append(_tables(units, buildings))
	return tables


## Every per-row table of both layers as bytes; a node by its picture and its place.
func _tables(units: UnitLayer, buildings: BuildingLayer) -> PackedByteArray:
	var all: Array = [units._ids, units._owners, units._frames, units._walk, units._heading]
	all.append_array([units._aim, units._turret, units._last_hp, units._hit_ms])
	all.append_array([units._ringed, units._cargo_rows, units._live, units._flips.owed])
	all.append_array([units._rig_pool.made, units._damage_queue.size()])
	for row: int in units._rigs.size():
		var rig: UnitRig = units._rigs[row] as UnitRig
		var sheet: IsoSheetDef = units._sheets[row]
		all.append(sheet.art_id if sheet != null else &"")
		all.append(units._rings[row] != null and units._rings[row].visible)
		if rig == null:
			continue
		all.append_array([rig.position, rig.kind, rig.visible, units._rings[row] == rig.ring])
		for part: int in UnitLayer.PARTS:
			var layer: Sprite2D = units._layers[row * UnitLayer.PARTS + part]
			all.append(layer.region_rect if layer != null else Rect2())
			assert(layer == null or rig.is_ancestor_of(layer))
	for id: int in buildings._entries:
		var entry: BuildingLayer.Entry = buildings._entries[id]
		all.append_array([id, entry.row, entry.shown, entry.stage_want, entry.node.position])
	return var_to_bytes(all)


func _close() -> void:
	if is_instance_valid(_arena):
		ArenaRig.close(self, _arena)
	_arena = null
