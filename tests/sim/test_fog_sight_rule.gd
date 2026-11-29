extends GdUnitTestSuite
## The sight rule of the highland landscape (plan row P682, ADR 0055 section 4): a cell of height
## HIGH or CLIFF is stamped into a player's sight only by a viewer that sees up (its own cell is
## RAMP, HIGH or CLIFF, or its type flies), and every viewer sees LOW and RAMP cells as before.
## Sight is shared per player, so one spotter lets the whole army acquire a target up there, and
## `Targeting.sees` needs no change. Every case runs under both implementations (ADR 0013 section
## 3): the GDScript FogGrid.stamp and the FOG kernel. The expected cells come from a brute force
## over the map from World.height and the sight, never from FogGrid.
##
## The map is the 12 x 12 plateau of relief_maps.gd: rows 0 to 7 high (row 7 cliffs, cells of
## row 6 and 7 at the ramp's columns 5 to 7 ramp), rows 8 to 11 low. Types: 0 rifle squad (sight
## 6000), 1 light tank (7000), 2 drone (6000, flies).

const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const FogStamper: GDScript = preload("res://tests/sim/support/fog_stamper.gd")
const Rig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const FOG: int = SimProbe.Phase.FOG
const COLS: int = 12
const RIFLE: int = 0
const TANK: int = 1
const DRONE: int = 2
const SIGHT: int = 6000
const ROSTER: Array[String] = [
	"res://data/units/rifle_squad.tres",
	"res://data/units/light_tank.tres",
	"res://data/units/renew_drone.tres"
]


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## A prepared World on the plateau (or on `heights`) with the roster above and the fog cadence at 1,
## so each player has its turn every tick.
func _world(impl: int, heights: Array[String] = Maps.plateau()) -> World:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = Maps.map(Maps.grass(), heights)
	scenario.player_count = 2
	for path: String in ROSTER:
		scenario.roster.append(load(path) as UnitDef)
	var world: World = World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
	world.fog_period_ticks = 1
	world.retarget_period_ticks = 1
	assert_array(SimImpls.attach(world, impl, FOG)).is_empty()
	return world


func _centre(tile: int) -> int:
	return tile * World.MILLI_PER_TILE + World.TILE_CENTRE


## A unit of `player` and `type` on tile (x, y), left blind until the FOG phase of the next step.
func _add(world: World, player: int, type: int, x: int, y: int) -> int:
	return world.add_unit(player, type, _centre(x), _centre(y))


## Moves unit `id` onto tile (x, y) and runs one tick: the FOG phase restamps it there.
func _put(world: World, id: int, x: int, y: int) -> void:
	var row: int = world.index_of(id)
	world.pos_x[row] = _centre(x)
	world.pos_y[row] = _centre(y)
	Sim.step(world, [])


## The cells a viewer on tile (x, y) with `sight` sees by the rule: the in-map tiles of its disc,
## less the HIGH and CLIFF ones unless `up`. Ascending.
func _expect(levels: PackedByteArray, x: int, y: int, sight: int, up: bool) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for ty: int in COLS:
		for tx: int in COLS:
			var dx: int = (tx - x) * 1000
			var dy: int = (ty - y) * 1000
			if dx * dx + dy * dy > sight * sight:
				continue
			if not up and levels[ty * COLS + tx] >= MapRelief.HIGH:
				continue
			out.append(ty * COLS + tx)
	return out


func _seen(world: World, player: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for cell: int in world.fog.cells:
		if world.fog.is_visible(player, cell):
			out.append(cell)
	return out


func _cell(x: int, y: int) -> int:
	return y * COLS + x


func test_a_walker_on_low_ground_stamps_no_high_or_cliff_cell(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world(impl)
	var id: int = _add(world, 1, RIFLE, 3, 11)
	Sim.step(world, [])
	_put(world, id, 3, 10)
	var levels: PackedByteArray = world.height
	var want: PackedInt32Array = _expect(levels, 3, 10, SIGHT, false)
	assert_array(_seen(world, 1)).is_equal(want)
	# The disc reaches the cliff row, the plateau and the ramp; only the ramp is in sight.
	var full: PackedInt32Array = _expect(levels, 3, 10, SIGHT, true)
	assert_int(full.size() - want.size()).is_equal(19)
	assert_bool(world.fog.is_visible(1, _cell(3, 7))).is_false()
	assert_bool(world.fog.is_visible(1, _cell(3, 5))).is_false()
	assert_bool(world.fog.is_visible(1, _cell(3, 8))).is_true()
	assert_bool(world.fog.is_visible(1, _cell(5, 6))).is_true()
	assert_bool(world.fog.is_visible(1, _cell(6, 7))).is_true()
	# A cell that never turned visible is not explored either.
	assert_bool(world.fog.is_explored(1, _cell(3, 7))).is_false()
	assert_bool(world.fog.is_explored(1, _cell(5, 6))).is_true()
	# The other player has no unit, so sees nothing of it.
	assert_array(_seen(world, 2)).is_empty()


func test_a_viewer_on_a_ramp_on_high_ground_or_in_the_air_sees_every_height(
	impl: int, _test_parameters := _both()
) -> void:
	# [type, x, y]: a walker on a ramp cell, on the plateau, on a cliff cell (a unit can be put
	# there by a test), and a drone over low ground.
	var cases: Array[Array] = [[RIFLE, 6, 6], [RIFLE, 3, 3], [RIFLE, 0, 7], [DRONE, 3, 10]]
	for entry: Array in cases:
		var world: World = _world(impl)
		var id: int = _add(world, 1, entry[0], 11, 11)
		Sim.step(world, [])
		_put(world, id, entry[1], entry[2])
		var want: PackedInt32Array = _expect(world.height, entry[1], entry[2], SIGHT, true)
		assert_array(_seen(world, 1)).override_failure_message("viewer %s" % [entry]).is_equal(want)
		assert_bool(world.fog.is_visible(1, _cell(entry[1], 5))).is_true()


func test_a_grid_stamped_directly_follows_the_rule_too() -> void:
	# FogGrid.stamp itself, which World.prepare and World.remove_dead call (GDScript in both).
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = Maps.map(Maps.grass(), Maps.plateau())
	var world: World = World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
	var fresh: FogGrid = FogGrid.new()
	fresh.configure(COLS, COLS, 1, world.height)
	fresh.add_mask(SIGHT)
	fresh.add_mask(SIGHT, 1)
	fresh.stamp(1, _cell(3, 10), 0, 1)
	fresh.stamp(1, _cell(3, 10), 1, 1)
	assert_int(fresh.visible[_cell(3, 5)]).is_equal(1)
	assert_int(fresh.visible[_cell(3, 8)]).is_equal(2)
	assert_int(fresh.visible[_cell(3, 7)]).is_equal(1)


## A walk from low ground up the ramp, over the plateau and down again, with the counts rebuilt
## from the rule after every step; then the unit dies (on the plateau, then on low ground, then a
## drone over a cliff) and every count is back to 0.
func test_stamp_and_unstamp_stay_symmetric_up_and_down_and_after_a_death(
	impl: int, _test_parameters := _both()
) -> void:
	var path: Array[Vector2i] = [
		Vector2i(6, 11),
		Vector2i(6, 9),
		Vector2i(6, 8),
		Vector2i(6, 7),
		Vector2i(6, 6),
		Vector2i(6, 5),
		Vector2i(6, 3),
		Vector2i(2, 3),
		Vector2i(6, 6),
		Vector2i(6, 8),
		Vector2i(6, 11)
	]
	for kind: int in [RIFLE, TANK, DRONE]:
		for die_at: int in [-1, 6, 10]:
			var world: World = _world(impl)
			var id: int = _add(world, 1, kind, path[0].x, path[0].y)
			Sim.step(world, [])
			for step: int in path.size():
				_put(world, id, path[step].x, path[step].y)
				var up: bool = kind == DRONE or world.height[_cell(path[step].x, path[step].y)] != 0
				var sight: int = 7000 if kind == TANK else SIGHT
				var want: PackedInt32Array = _expect(
					world.height, path[step].x, path[step].y, sight, up
				)
				(
					assert_array(_seen(world, 1))
					. override_failure_message("type %d step %d" % [kind, step])
					. is_equal(want)
				)
				assert_int(world.fog.visible.count(-1)).is_equal(0)
				if step == die_at:
					world.hp[world.index_of(id)] = 0
					Sim.step(world, [])
					assert_int(world.unit_count()).is_equal(0)
					break
			# Walked all the way back, or dead where it stood: nothing is left in its player's block.
			if die_at < 0:
				world.hp[world.index_of(id)] = 0
				Sim.step(world, [])
			var left: int = 0
			for count: int in world.fog.visible:
				left += absi(count)
			assert_int(left).is_equal(0)


## One viewer from every cell of the map, which includes the four corners and edges, the ramp's
## columns and the cliffs, of three masks (a walker, a flier, a short walker), stamped through the
## implementation and unstamped through FogGrid.stamp, as World.remove_dead does.
func test_every_cell_as_a_viewer_stamps_by_the_rule_and_unstamps_to_zero(
	impl: int, _test_parameters := _both()
) -> void:
	var levels: PackedByteArray = Maps.derived(Maps.plateau())
	var grid: FogGrid = FogGrid.new()
	grid.configure(COLS, COLS, 1, levels)
	assert_int(grid.raised).is_equal(Maps.count(levels, 2) + Maps.count(levels, 3))
	var sights: Array[int] = [SIGHT, SIGHT, 2000]
	var flies: Array[int] = [0, 1, 0]
	for mask: int in 3:
		grid.add_mask(sights[mask], flies[mask])
	var stamper: RefCounted = FogStamper.new(impl)
	for mask: int in 3:
		for cell: int in COLS * COLS:
			var x: int = cell % COLS
			var y: int = cell / COLS
			stamper.stamp(grid, 1, cell, mask)
			var up: bool = flies[mask] == 1 or levels[cell] != MapRelief.LOW
			var seen: PackedInt32Array = PackedInt32Array()
			for at: int in grid.cells:
				if grid.is_visible(1, at):
					seen.append(at)
			(
				assert_array(seen)
				. override_failure_message("mask %d cell (%d, %d)" % [mask, x, y])
				. is_equal(_expect(levels, x, y, sights[mask], up))
			)
			grid.stamp(1, cell, mask, -1)
			assert_int(grid.visible.count(0)).is_equal(grid.visible.size())
	assert_array(stamper.problems).is_empty()


## A viewer and its mask cross the ramp: a walker on the ramp's first cell and on its last see the
## plateau, a walker one cell south of it does not.
func test_a_mask_crossing_the_ramp_stamps_the_plateau_from_the_ramp_only(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world(impl)
	var id: int = _add(world, 1, RIFLE, 0, 11)
	Sim.step(world, [])
	var tops: Array[Vector2i] = [Vector2i(5, 6), Vector2i(7, 7), Vector2i(6, 8)]
	var expected_high: Array[bool] = [true, true, false]
	for index: int in tops.size():
		_put(world, id, tops[index].x, tops[index].y)
		assert_bool(world.fog.is_visible(1, _cell(6, 3))).is_equal(expected_high[index])
		# Low and ramp cells are seen from all three.
		assert_bool(world.fog.is_visible(1, _cell(6, 9))).is_true()
		assert_bool(world.fog.is_visible(1, _cell(6, 7))).is_true()


## One spotter on the ramp lets the whole army acquire what stands on the plateau: the rifle on low
## ground does not acquire it alone, and does once a spotter stands on the ramp; the shared sight
## goes again when the spotter walks back down. Targeting itself is untouched.
func test_a_spotter_lets_a_low_unit_acquire_a_high_target(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world(impl)
	var shooter: int = _add(world, 1, RIFLE, 3, 10)
	var spotter: int = _add(world, 1, RIFLE, 9, 11)
	var enemy: int = _add(world, 2, RIFLE, 3, 6)
	Sim.step(world, [])
	var row: int = world.index_of(shooter)
	var enemy_row: int = world.index_of(enemy)
	# The enemy on the plateau is 4000 away, inside the rifle's range of 4000 and sight, and unseen.
	assert_bool(Targeting.sees(world, 1, world.pos_x[enemy_row], world.pos_y[enemy_row])).is_false()
	Rig.acquire(world)
	assert_int(world.target[row]).is_equal(0)
	# The spotter walks onto the ramp (a cell it does not have to cross a cliff for, in a test).
	_put(world, spotter, 6, 7)
	assert_bool(Targeting.sees(world, 1, world.pos_x[enemy_row], world.pos_y[enemy_row])).is_true()
	world.target[row] = 0
	Rig.acquire(world)
	assert_int(world.target[row]).is_equal(enemy)
	# Sight goes with the spotter; the plateau side sees down all along.
	_put(world, spotter, 9, 11)
	assert_bool(Targeting.sees(world, 1, world.pos_x[enemy_row], world.pos_y[enemy_row])).is_false()
	assert_bool(Targeting.sees(world, 2, world.pos_x[row], world.pos_y[row])).is_true()


## On a flat map the rule is off: `raised` is 0, the counts are those of the old stamp, and the
## cells walked are the same as on a relief map for the same moves (stats[FOG_CELLS] does not
## move with the rule).
func test_a_flat_map_takes_the_old_path_and_the_cells_walked_do_not_move(
	impl: int, _test_parameters := _both()
) -> void:
	var counts: Array[int] = []
	for heights: Array[String] in [Maps.NONE, Maps.plateau()]:
		var world: World = _world(impl, heights)
		assert_int(world.fog.raised).is_equal(
			0 if heights.is_empty() else Maps.count(world.height, 2) + Maps.count(world.height, 3)
		)
		var id: int = _add(world, 1, RIFLE, 3, 11)
		Sim.step(world, [])
		world.stats.fill(0)
		_put(world, id, 3, 10)
		_put(world, id, 3, 6)
		counts.append(world.stats[World.Stat.FOG_CELLS])
		if heights.is_empty():
			assert_array(_seen(world, 1)).is_equal(_expect(world.height, 3, 6, SIGHT, true))
	assert_int(counts[0]).is_greater(0)
	assert_int(counts[1]).is_equal(counts[0])


func test_the_grid_builds_its_flies_bytes_and_height_copy() -> void:
	var grid: FogGrid = FogGrid.new()
	var levels: PackedByteArray = Maps.derived(Maps.plateau())
	grid.configure(COLS, COLS, 2, levels)
	assert_array([grid.add_mask(SIGHT), grid.add_mask(SIGHT, 1), grid.add_mask(0)]).is_equal(
		[0, 1, 2]
	)
	assert_array(Array(grid.mask_flies)).is_equal([0, 1, 0])
	assert_int(grid.raised).is_equal(Maps.count(levels, 2) + Maps.count(levels, 3))
	assert_int(grid.height.size()).is_equal(COLS * COLS)
	# The grid keeps its own copy: a packed array shares on assignment, and World.height is in
	# the map digest of the hash.
	var before: int = levels[0]
	grid.height[0] = before + 7
	assert_int(levels[0]).is_equal(before)
	grid.height[0] = before
	var copy: FogGrid = FogGrid.new()
	grid.copy_into(copy)
	assert_array(Array(copy.height)).is_equal(Array(grid.height))
	assert_array(Array(copy.mask_flies)).is_equal([0, 1, 0])
	assert_int(copy.raised).is_equal(grid.raised)
	# A height layer that is not the map's size, or none, is a flat map.
	grid.configure(COLS, COLS, 2, PackedByteArray([2, 2]))
	assert_int(grid.raised).is_equal(0)
	assert_int(grid.height.size()).is_equal(0)
	grid.stamp(1, 0, 0, 1)
	assert_int(grid.visible.count(1)).is_greater(0)
	# The masks are kept by configure, with their bytes.
	assert_array(Array(grid.mask_flies)).is_equal([0, 1, 0])
