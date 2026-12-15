extends GdUnitTestSuite
## The INTEGRATE lockstep (ADR 0013 section 4) of P1215-1c: an ATTACK_MOVE unit on its group's
## complete field that names no next tile keeps that field (`Movement._take_own_field` returns
## false) while its goal is within `attack_rekey_milli` of the field's key and the line from where
## it stands to its goal is clear (`FixedMath.line_clear`); otherwise it takes the field of its own
## goal tile, as before. Each World is built twice (the GDScript twin and the C++ kernel, through
## tests/sim/support/lockstep_rig.gd) and compared: the state hash and the full state.

const LockstepRig: GDScript = preload("res://tests/sim/support/lockstep_rig.gd")
const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const TRACKED: int = World.MoveClass.TRACKED
const ATTACK_MOVE: int = World.Order.ATTACK_MOVE
const FIELD: int = World.NavMode.FIELD
const BIG: int = 100000
## The group key: tile (30, 20) of a 60 x 40 map, its centre (30500, 20500).
const KEY_X: int = 30
const KEY_Y: int = 20
## A wall of rock in column 33, rows 14 to 26, three tiles east of the key.
const WALL_X: int = 33


## Units on the key tile with goals on a ring at the re-key distance (exactly it, one milli past
## it, one short, on the axes and the 3-4-5 diagonals) and goals behind the wall, for the limits
## 4000 and 2500. Both implementations give the same state, and a unit keeps slot 0 exactly when
## its goal is within the limit of the key's centre and its line is clear.
func test_a_goal_near_the_key_on_a_clear_line_keeps_the_group_field() -> void:
	for limit: int in [4000, 2500]:
		var offsets: Array[Vector2i] = _offsets(limit)
		var pair: Array[World] = _pair(_world.bind(offsets, limit))
		for world: World in pair:
			Movement.integrate(world)
		_assert_same(pair, "limit %d" % limit)
		var twin: World = pair[0]
		var kept_some: bool = false
		var took_some: bool = false
		for index: int in offsets.size():
			var gx: int = twin.goal_x[index]
			var gy: int = twin.goal_y[index]
			var dx: int = gx - (KEY_X * 1000 + 500)
			var dy: int = gy - (KEY_Y * 1000 + 500)
			var near: bool = dx * dx + dy * dy <= limit * limit
			var clear: bool = FixedMath.line_clear(
				twin, twin.pos_x[index], twin.pos_y[index], gx, gy, TRACKED
			)
			var own_tile: bool = twin.cell_of(gx, gy) == KEY_Y * 60 + KEY_X
			var kept: bool = twin.field[index] == 0
			var label: String = "limit %d, offset %s" % [limit, offsets[index]]
			assert_bool(kept).override_failure_message(label).is_equal(own_tile or (near and clear))
			kept_some = kept_some or (kept and not own_tile)
			took_some = took_some or not kept
		assert_bool(kept_some and took_some).is_true()  # Both sides of the rule are reached.


## A wave of eight ATTACK_MOVE tanks, in formation round a group target east of a wall with a gap,
## walks there over 300 ticks under both implementations: the same state after every tick, some of
## the wave arrived, and few slots ever taken (the members near the target keep the group field).
func test_a_wave_walks_to_its_target_alike_and_mostly_on_the_group_field() -> void:
	var pair: Array[World] = _pair(_wave_world)
	for tick: int in 300:
		for world: World in pair:
			world.tick = tick
			Movement.run(world)
			Movement.integrate(world)
			FlowCache.run(world, 512)
		var found: String = LockstepRig.difference(pair[0], pair[1])
		assert_str(found).override_failure_message("tick %d" % tick).is_empty()
		if not found.is_empty():
			return
	var arrived: int = 0
	for row: int in pair[0].unit_count():
		arrived += int(pair[0].order[row] == World.Order.IDLE)
	assert_int(arrived).is_greater(0)
	# The group field and few own fields: at most a third of the 24 slots were ever taken.
	assert_int(pair[0].flow.status.count(FlowCache.Status.FREE)).is_greater_equal(16)


## The goals of the ring sweep for `limit` (offsets from the key's centre) and three behind the
## wall: 2000 and 2400 east of the key on rows 20 and 22 (inside 2500 and 4000, line blocked) and
## one in the gap's row, 27, 2000 east and 6000 south (beyond both limits).
@warning_ignore("integer_division")
func _offsets(limit: int) -> Array[Vector2i]:
	var unit: int = limit / 5
	var found: Array[Vector2i] = [Vector2i(-limit, 0), Vector2i(0, -limit)]
	found.append_array([Vector2i(-3 * unit, 4 * unit), Vector2i(-4 * unit, -3 * unit)])
	found.append_array([Vector2i(-limit - 1, 0), Vector2i(0, -limit - 1)])
	found.append_array([Vector2i(-3 * unit, 4 * unit + 1), Vector2i(-limit + 1, 0)])
	found.append_array([Vector2i(3000, 0), Vector2i(3000, 2000), Vector2i(2000, 7000)])
	return found


## The 60 x 40 map with the wall, a cache of 24 slots (so no own field is refused), slot 0 the
## complete field keyed on the key tile, and one ATTACK_MOVE tank per offset standing on the key
## tile's centre, FIELD on slot 0 with no next tile looked up yet.
func _world(offsets: Array[Vector2i], limit: int) -> World:
	var world: World = _map()
	world.attack_rekey_milli = limit
	assert_int(world.flow.acquire(KEY_Y * 60 + KEY_X, TRACKED, world.map_version, 0)).is_equal(0)
	FlowCache.run(world, BIG)
	for offset: Vector2i in offsets:
		var row: int = world.add_unit(1, 0, KEY_X * 1000 + 500, KEY_Y * 1000 + 500) - 1
		world.order[row] = ATTACK_MOVE
		world.nav_mode[row] = FIELD
		world.field[row] = 0
		world.group_cell[row] = KEY_Y * 60 + KEY_X
		world.goal_x[row] = KEY_X * 1000 + 500 + offset.x
		world.goal_y[row] = KEY_Y * 1000 + 500 + offset.y
	FlowCache.run(world, 0)
	world.tick = 9
	return world


@warning_ignore("integer_division")
## The map with eight tanks in a block at the west, on an ATTACK_MOVE group order (Formation) to a
## target four tiles east of the wall.
func _wave_world() -> World:
	var world: World = _map()
	var rows: PackedInt32Array = PackedInt32Array()
	for index: int in 8:
		rows.append(world.add_unit(1, 0, 20500 + (index % 4) * 1000, 18500 + index / 4 * 1000) - 1)
	for row: int in rows:
		world.order[row] = ATTACK_MOVE
	Formation.assign(world, rows, (WALL_X + 4) * 1000 + 500, KEY_Y * 1000 + 500)
	Movement.reset_nav(world, rows, World.NavMode.DIRECT)
	return world


## 60 x 40 grass with the wall (column 33, rows 14 to 26) and a cache of 24 slots.
func _map() -> World:
	var rock: Array[Vector2i] = []
	for row: int in range(14, 27):
		rock.append(Vector2i(WALL_X, row))
	var world: World = GridWorld.from_rows(GridWorld.grass(60, 40, rock), [TRACKED])
	world.flow_cache_size = 24
	world.flow.configure(world.map_cols, world.map_rows, World.MoveClass.size(), 24)
	return world


func _pair(build: Callable) -> Array[World]:
	var problems: Array[String] = []
	var found: Array[World] = LockstepRig.pair(build, false, problems)
	assert_array(problems).is_empty()
	return found


func _assert_same(pair: Array[World], label: String) -> void:
	assert_str(LockstepRig.difference(pair[0], pair[1])).override_failure_message(label).is_empty()
