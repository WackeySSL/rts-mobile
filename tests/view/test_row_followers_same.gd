extends GdUnitTestSuite
## Row 274, part 9a: the layers that keep something per row (`UnitLayer`, `DockView`, `AirLayer`,
## `GroundFx`, `PuffFx`, `FxRows`, the health bars) each walked every row of the snapshot
## when one unit died. They take the rows that went out of their tables instead (`RowDrops`). What
## they keep must be what the walk leaves: each perf arena is played twice, once with
## `RowDrops.on` false, and every table is compared after every tick. On the way units and buildings
## die alone, together, first and last, with a spawn in the same tick, a squad leaves the rows and
## comes back, and a new match starts. The walks and the searches are pinned in counts.

const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const TICKS: int = 450
const FRAME_S: float = 1.0 / 60.0
## The files under game/view that read `rows_version`: whoever follows the rows asks `RowDrops`, or
## is a named exception here. A new follower has to be added, so that it is looked at.
const FOLLOWERS: Array[String] = [
	"AirLayer", "DockView", "FxRows", "GroundFx", "HealthBarLayer", "PuffFx", "UnitLayer"
]
const EXCEPTIONS: Array[String] = [
	"BuildingLayer",  # Looks its own entries up, one search a building (part 2).
	"DeployView",  # Lists the vehicles that set up, once a tick.
	"RowDrops",
]

var _arena: Node2D = null
var _calls: Array[String] = []
var _aboard: Array[int] = []  ## A squad that left the rows: id, owner, type, hp, x, y.
var _changes: int = 0  ## Ticks of the last run whose rows changed.
var _deaths: int = 0  ## Those in which rows only went.
var _walks: int = 0  ## Walks over every row in those.
var _searches: int = 0  ## Searches in those.
var _steps: int = 0  ## Rows renumbered in those.
var _rows: int = 0  ## Rows of the arena, summed over those.


func after_test() -> void:
	RowDrops.on = true
	_close()
	CommandQueue.clear()


func test_the_air_arena_keeps_the_same_tables() -> void:
	_same(PerfHud.ARENA_AIR, 20)


func test_the_bases_arena_keeps_the_same_tables() -> void:
	_same(PerfHud.ARENA_BASES, 30)


func test_the_support_arena_keeps_the_same_tables() -> void:
	_same(PerfHud.ARENA_SUPPORT, 30)


func test_the_ai_arena_keeps_the_same_tables() -> void:
	_same(PerfHud.ARENA_AI_4B, 5)


func test_every_view_file_that_follows_the_rows_is_known() -> void:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at("res://game/view"):
		if not file.ends_with(".gd"):
			continue
		var code: String = FileAccess.get_file_as_string("res://game/view/" + file)
		if code.contains("rows_version"):
			found.append(file.get_basename())
			if found[-1] not in EXCEPTIONS:
				assert_bool(code.contains("RowDrops.")).override_failure_message(file).is_true()
	assert_array(found).contains(FOLLOWERS)
	for file: String in found:
		(
			assert_bool(file in FOLLOWERS or file in EXCEPTIONS)
			. override_failure_message(file)
			. is_true()
		)


## Plays arena `kind` both ways; rows only went in more than `least` ticks.
func _same(kind: String, least: int) -> void:
	var want: Array[Array] = _play(kind, true)
	_close()
	var got: Array[Array] = _play(kind, false)
	for tick: int in TICKS:
		for table: int in want[tick].size():
			if got[tick][table] != want[tick][table]:
				fail("%s: table %d of tick %d is not the walk's" % [kind, table, tick + 1])
				return
	var line: String = "FOLLOWERS %s: %d changes, %d deaths alone, %d walks, %d steps of %d rows"
	print(line % [kind, _changes, _deaths, _walks, _steps, _rows])
	assert_int(_deaths).is_greater(least)
	assert_int(_changes).is_greater(_deaths)
	# Seven a change before; one is left, `DockView`'s when a refinery goes with its bay.
	assert_int(_walks).is_less_equal(1)
	assert_int(_searches).is_less_equal(_deaths)  # One for all of them.
	assert_int(_steps).is_less(_rows * 3)


func _play(kind: String, walking: bool) -> Array[Array]:
	RowDrops.on = not walking
	_arena = ArenaRig.make(_calls)
	_arena.arena_kind = kind
	# No sounds: the audio server frees one that is cut off later, in the next suite's object count.
	_arena.get_node(^"BattleSounds").free()
	add_child(_arena)
	_arena.wall_layer._process(FRAME_S)  # The match's relief: without it every map is flat.
	var runner: MatchRunner = _arena.runner
	runner.paused = true
	runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK / 2
	_arena._select_own_units()
	_frame()
	_changes = 0
	_deaths = 0
	_walks = 0
	_searches = 0
	_steps = 0
	_rows = 0
	var tables: Array[Array] = []
	var ids: PackedInt32Array = runner.snapshot.unit_id
	for tick: int in TICKS:
		_disturb(tick, runner)
		var before: Array[int] = [RowDrops.walks, RowDrops.searches, RowDrops.steps]
		runner.paused = false
		runner.run_ticks(1)
		runner.paused = true
		_frame()
		var now: PackedInt32Array = runner.snapshot.unit_id
		if now != ids and tick != 400:
			_changes += 1
			if _only_went(ids, now):
				_deaths += 1
				_walks += RowDrops.walks - before[0]
				_searches += RowDrops.searches - before[1]
				_steps += RowDrops.steps - before[2]
				_rows += now.size()
		ids = now
		tables.append(_tables())
	return tables


func _frame() -> void:
	for layer: Node in [_arena.unit_layer, _arena.building_layer, _arena.air_layer]:
		layer._process(FRAME_S)
	_arena.life_fx.air._process(FRAME_S)
	_arena.life_fx.ground._process(FRAME_S)
	_arena.bar_layer._process(FRAME_S)


func _only_went(before: PackedInt32Array, now: PackedInt32Array) -> bool:
	for id: int in now:
		if before.bsearch(id) == before.size() or before[before.bsearch(id)] != id:
			return false
	return now.size() < before.size()


## Deaths and spawns on top of the arena's own, the same in both runs.
func _disturb(tick: int, runner: MatchRunner) -> void:
	var world: World = runner.world
	var last: int = world.unit_id.size() - 1
	match tick:
		20:
			_kill(world, 0)  # The first row.
		30:
			_kill(world, last)  # The last one.
		40:  # Several at once, the first and the last among them.
			for row: int in [0, 7, 8, 30, last]:
				_kill(world, row)
		50:
			_kill_building(world, "dock")
		60:
			_kill_building(world, "")
		70:  # A death and a spawn in the same tick.
			_kill(world, 5)
			world.add_unit(1, _mobile(world, last), 20500, 20500)
		80:  # A spawn alone.
			world.add_unit(2, _mobile(world, last), 21500, 20500)
		90:
			_board(world)
		120:
			var a: Array[int] = _aboard
			assert_int(world.insert_row(a[0], a[1], a[2], a[3], a[4], a[5])).is_greater_equal(0)
		130:  # Back and another gone in one tick.
			_board(world)
		140:
			var a: Array[int] = _aboard
			assert_int(world.insert_row(a[0], a[1], a[2], a[3], a[4], a[5])).is_greater_equal(0)
			_kill(world, last)
		400:
			runner.start()
			runner.paused = true


## The type of the first mobile row from `row` down.
func _mobile(world: World, row: int) -> int:
	while (
		world.type_foot_w[world.type_index[row]] > 0 or world.type_speed[world.type_index[row]] <= 0
	):
		row -= 1
	return world.type_index[row]


## Ends the unit of row `row`, not a player's last building: the match would end.
func _kill(world: World, row: int) -> void:
	var left: int = 0
	for other: int in world.unit_id.size():
		var same: bool = world.owner[other] == world.owner[row] and world.hp[other] > 0
		left += int(same and world.type_foot_w[world.type_index[other]] > 0)
	if left > 1 or world.type_foot_w[world.type_index[row]] <= 0:
		world.hp[row] = 0


## Ends the first building whose sheet has the emitter `named` (any building for "").
func _kill_building(world: World, named: String) -> void:
	if _arena.arena_kind == PerfHud.ARENA_AIR:
		return  # Its match ends with the building.
	for row: int in world.unit_id.size():
		var type: int = world.type_index[row]
		if world.type_foot_w[type] <= 0:
			continue
		var sheet: IsoSheetDef = _arena.world_sort.sheet(world.type_ids[type])
		if named == "" or (sheet != null and sheet.emitters.has(named)):
			_kill(world, row)
			return


## Takes a squad on foot out of the rows, as a carrier does.
func _board(world: World) -> void:
	var row: int = 0
	while (
		world.type_foot_w[world.type_index[row]] > 0
		or world.type_armour[world.type_index[row]] != World.Armour.INFANTRY
	):
		row += 1
	_aboard = [world.unit_id[row], world.owner[row], world.type_index[row], world.hp[row]]
	_aboard.append_array([world.pos_x[row], world.pos_y[row]])
	world.hp[row] = 0


## What every follower keeps, as bytes, one entry a layer.
func _tables() -> Array[PackedByteArray]:
	var units: UnitLayer = _arena.unit_layer
	var docks: DockView = units.docks
	var fliers: AirLayer = _arena.air_layer
	var air: AirFx = _arena.life_fx.air
	var puffs: PuffFx = air.puffs()
	var ground: GroundFx = _arena.life_fx.ground
	var bars: HealthBarLayer = _arena.bar_layer
	var rigs: Array = []
	for rig: AirLayer.Rig in fliers._rigs:
		rigs.append_array([rig.position, rig.visible, rig.hull.region_rect])
	return [
		var_to_bytes([units._ids, units._owners, units._frames, units._walk, units._heading]),
		var_to_bytes([units._aim, units._turret, units._last_hp, units._ringed]),
		var_to_bytes([units._cargo_rows, units._live, units._flips.owed]),
		var_to_bytes([docks._bay_id, docks._bay_owner, docks._bay_x, docks._bay_y]),
		var_to_bytes([docks._bay_angle, docks._bay_cell, docks._bay_busy]),
		var_to_bytes([docks._ids, docks._at, docks._weight, docks._docked]),
		var_to_bytes([docks.touched, docks._rows.slice(0, docks._row_count)]),
		var_to_bytes([fliers._rows, fliers._fields, fliers._by_id.keys(), rigs]),
		var_to_bytes([fliers._pool.size(), fliers._falling.size()]),
		var_to_bytes([air._rows.ambient, air._rows.damage, air._rows.exhaust]),
		var_to_bytes([air._rows.buildings]),
		var_to_bytes([puffs._ids, puffs._moving, puffs._every, puffs._phase]),
		var_to_bytes([ground._ids, ground._travel]),
		var_to_bytes([bars._glyph_rows, bars._kinds, bars._glyphs]),
		var_to_bytes([bars._bars.slice(0, bars._bar_count)]),
		var_to_bytes([bars._geometry.slice(0, bars._rects * 4)]),
	]


func _close() -> void:
	if is_instance_valid(_arena):
		ArenaRig.close(self, _arena)
	_arena = null
