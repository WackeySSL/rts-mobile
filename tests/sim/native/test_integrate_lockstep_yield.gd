extends GdUnitTestSuite
## The field yield in lockstep (P697f; ADR 0008 section 2's note of 2026-12-04): the GDScript twin
## and the INTEGRATE kernel on the yield's own rigs, compared after every tick (state hash and the
## full state of StateDiff, through tests/sim/support/lockstep_rig.gd). The random states of
## test_integrate_lockstep.gd seldom keep a FIELD unit with a next tile in one place long enough to
## count to its limit, so these runs make it happen: two harvesters nose to nose at a refinery's
## corner (they yield, and the windows run to their end), the same pair set one tick short of the
## limit with equal windows, and a tank pushed back against its own intent, creeping (progress in
## the cell, every tick) and held (it yields). Each counts on the twin's side what it reached.

const LockstepRig: GDScript = preload("res://tests/sim/support/lockstep_rig.gd")
const Worlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")


## The corner pair on a half-turn map for 600 ticks with `stall_ticks` 6: one of the two yields
## (the other gains in its cell) and its window ends, and the kernel keeps step.
func test_two_harvesters_nose_to_nose_yield_alike_in_both() -> void:
	var rig: RefCounted = LockstepRig.new().setup(_corner_world.bind(6))
	assert_array(rig.problems).is_empty()
	var seen: Dictionary[StringName, int] = {&"yields": 0, &"ends": 0}
	assert_str(rig.run(600, _watch.bind(rig, seen))).is_empty()
	assert_int(seen[&"yields"]).is_greater_equal(1)
	assert_int(seen[&"ends"]).is_greater_equal(1)


## The same pair at tick 50, each one tick short of its limit with a record of 0, `stall_ticks` 14:
## both yield on the same tick with windows of 36 ticks, in both implementations.
func test_two_equal_windows_run_alike_in_both() -> void:
	var rig: RefCounted = LockstepRig.new().setup(_corner_world.bind(14))
	assert_array(rig.problems).is_empty()
	assert_str(rig.run(50)).is_empty()
	for world: World in rig.worlds:
		for row: int in [1, 2]:
			world.field_stall[row] = _limit(world, row) - 1
			world.field_near[row] = 0
	var seen: Dictionary[StringName, int] = {&"yields": 0, &"ends": 0}
	assert_str(rig.run(400, _watch.bind(rig, seen))).is_empty()
	assert_int(seen[&"yields"]).is_greater_equal(2)
	assert_int(seen[&"ends"]).is_greater_equal(2)


## A tank pushed back against its intent: creeping 8 milli a tick it makes progress in its cell
## every tick and never yields; held (creep 0) it yields and its windows end. Both implementations
## write the same nearness record, count and sign every tick.
func test_a_creeping_tank_and_a_held_one_count_alike_in_both() -> void:
	for creep: int in [8, 0]:
		var rig: RefCounted = LockstepRig.new().setup(_bridge_world, false, true)
		assert_array(rig.problems).is_empty()
		var seen: Dictionary[StringName, int] = {&"yields": 0, &"ends": 0, &"records": 0}
		assert_str(rig.run(240, _push_back.bind(rig, seen, creep))).is_empty()
		assert_int(seen[&"records"]).is_greater(20)
		if creep > 0:
			assert_int(seen[&"yields"]).is_equal(0)
		else:
			assert_int(seen[&"yields"]).is_greater_equal(1)
			assert_int(seen[&"ends"]).is_greater_equal(1)


## Two harvesters on a half-turn map head-on round a refinery's north-west corner (the rig of
## test_movement_field_yield.gd at its first start), with `stall_ticks` `stall`.
func _corner_world(stall: int) -> World:
	var world: World = Worlds.world(Worlds.grass(22, 22))
	world.line_check_period_ticks = 1
	world.map_symmetry = MapRelief.SYM_HALF_TURN
	world.field_stall_tiles = 3
	world.stall_ticks = stall
	Worlds.add_refinery(world, 1, 8, 8)
	var a: int = Worlds.add_harvester(world, 1, 7500, 9000, World.HarvestMode.IDLE)
	var b: int = Worlds.add_harvester(world, 1, 9000, 7500, World.HarvestMode.IDLE)
	world.order[world.index_of(a)] = World.Order.MOVE
	world.goal_x[world.index_of(a)] = 14500
	world.goal_y[world.index_of(a)] = 9500
	world.order[world.index_of(b)] = World.Order.MOVE
	world.goal_x[world.index_of(b)] = 8500
	world.goal_y[world.index_of(b)] = 11500
	Movement.reset_nav(world, PackedInt32Array([1, 2]), World.NavMode.DIRECT)
	return world


## A light tank north of a wall with one gap, ordered to a point beyond it: its line is blocked, so
## it follows a field south through the gap.
func _bridge_world() -> World:
	var rows: Array[String] = []
	for y: int in 22:
		var line: String = ""
		for x: int in 22:
			line += "#" if y == 10 and x != 2 else "."
		rows.append(line)
	var world: World = Worlds.world(rows, ["light_tank"])
	var tank: int = Worlds.type_of(world, "light_tank")
	var id: int = world.add_unit(1, tank, 2500, 2500)
	var row: int = world.index_of(id)
	world.order[row] = World.Order.MOVE
	world.goal_x[row] = 8500
	world.goal_y[row] = 18500
	Movement.reset_nav(world, PackedInt32Array([row]), World.NavMode.DIRECT)
	return world


## The orders of the corner runs (none); on the twin's World it counts yields and window ends.
func _watch(
	world: World, _tick: int, rig: RefCounted, seen: Dictionary[StringName, int]
) -> Array[Command]:
	if world == rig.worlds[0]:
		_count(world, seen)
	return [] as Array[Command]


## The orders of the tank runs (none): the hand push of this tick, the same on both Worlds, and the
## twin's counts.
func _push_back(
	world: World, _tick: int, rig: RefCounted, seen: Dictionary[StringName, int], creep: int
) -> Array[Command]:
	world.push_x[0] = 0
	world.push_y[0] = 0
	if world.nav_mode[0] == World.NavMode.FIELD and world.pos_y[0] >= 4000:
		world.push_y[0] = creep - world.type_speed[world.type_index[0]]
	if world == rig.worlds[0]:
		_count(world, seen)
		if world.field_near[0] >= 0 and world.field_near[0] < FlowField.UNREACHED:
			seen[&"records"] += 1
	return [] as Array[Command]


## Counts, before the tick, the mobile rows at or past their limit (a yield on) and the rows whose
## count went back to 0 from past their limit (a window that ended), by the twin's columns.
func _count(world: World, seen: Dictionary[StringName, int]) -> void:
	for row: int in world.unit_count():
		if world.type_speed[world.type_index[row]] <= 0:
			continue
		var limit: int = _limit(world, row)
		var key: StringName = StringName("past%d" % row)
		var past: bool = world.field_stall[row] > limit
		if past and seen.get(key, 0) == 0:
			seen[&"yields"] += 1
		if not past and seen.get(key, 0) == 1:
			seen[&"ends"] += 1
		seen[key] = 1 if past else 0


## The yield's limit of row `row`: `field_stall_tiles` tiles of its own travel time.
func _limit(world: World, row: int) -> int:
	var speed: int = world.type_speed[world.type_index[row]]
	return maxi(world.field_stall_tiles * World.MILLI_PER_TILE / speed, 1)
