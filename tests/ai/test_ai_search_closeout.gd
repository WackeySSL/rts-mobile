extends "res://tests/ai/support/intel_suite.gd"
## The close-out search on generated maps (the lead's row after the generated sweep 49512552123):
## Normal's `search_explored_percent` 90 and `search_stale_ticks` 900. A sector is searched once
## 90 % of its cells is explored, not its centre; the wave walks to the sector's unexplored cell
## nearest its goal that the Headquarters' ground reaches (ties to the lower offset toward the
## enemy); a sector with no such cell is given up at once; the own half follows the enemy half; with
## nothing left and no enemy seen for 900 ticks the re-sweep runs from the mirror point. The rig's
## map is 40 x 40 tiles in sectors of 8 (5 x 5), player 1's Headquarters on tile (7, 7), the mirror
## (32, 32).

const SIDE: int = 40
const CELLS: int = SIDE * SIDE
## The mirror point's sector: tiles 32-39 on both axes.
const MIRROR_SECTOR: int = 24
const HOME_TILE: Vector2i = Vector2i(7, 7)


func _explore(tile: Vector2i, player: int = 1) -> void:
	_world.fog.explored[(player - 1) * CELLS + tile.y * SIDE + tile.x] = 1


## Explores every cell of the sector `sector` (sectors of 8, 5 per row) but `left` of them, the last
## ones in row-major order.
@warning_ignore("integer_division")
func _explore_sector(sector: int, left: int = 0) -> void:
	var origin: Vector2i = Vector2i(sector % 5 * 8, sector / 5 * 8)
	var count: int = 64 - left
	for at: int in count:
		_explore(origin + Vector2i(at % 8, at / 8))


func _base() -> Vector2i:
	return Vector2i(_memory.base_x, _memory.base_y)


func test_the_levels_carry_the_close_out_numbers() -> void:
	for level: String in ["normal", "hard"]:
		var chosen: AiDifficultyDef = Rig.level_of(level)
		assert_int(chosen.search_explored_percent).is_equal(90)
		assert_int(chosen.search_stale_ticks).is_equal(900)
	assert_int(Rig.level_of("easy").search_explored_percent).is_equal(0)
	assert_int(_intel.search.explored_percent).is_equal(90)


## The mirror sector's centre is explored, but not 90 % of it: it is still searched, and the goal
## is its unexplored cell nearest the mirror point, the tie (32, 33) / (33, 32) going to the lower
## offset toward the enemy, (0, 1).
func test_an_explored_centre_does_not_mark_a_sector_searched() -> void:
	_settle()
	_explore(MIRROR)
	_explore(Vector2i(36, 36))
	_run(10)
	assert_array([_base()]).is_equal([Vector2i(32, 33)])
	assert_int(_memory.search_sector).is_equal(MIRROR_SECTOR)
	assert_int(_intel.search.picks).is_equal(1)


func test_the_goal_cell_holds_until_explored_then_the_next_one_in_the_sector() -> void:
	_settle()
	_explore(MIRROR)
	_run(10)
	assert_array([_base()]).is_equal([Vector2i(32, 33)])
	_run(20)
	assert_array([_base()]).is_equal([Vector2i(32, 33)])
	_explore(Vector2i(32, 33))
	_run(30)
	# Nearest the goal it had, (32, 33): (32, 34) and (33, 33) tie, the lower offset is (0, 1).
	assert_array([_base()]).is_equal([Vector2i(32, 34)])
	assert_int(_intel.search.picks).is_equal(1)


func test_ninety_percent_explored_marks_the_sector_searched_for_good() -> void:
	_settle()
	_explore(MIRROR)
	_run(10)
	_explore_sector(MIRROR_SECTOR, 7)  # 57 of 64: under 90 %.
	_run(20)
	assert_int(_memory.search_sector).is_equal(MIRROR_SECTOR)
	_explore_sector(MIRROR_SECTOR, 6)  # 58 of 64: 90.6 %.
	_run(30)
	assert_int(_memory.search_done[MIRROR_SECTOR]).is_equal(1)
	assert_int(_memory.search_sector).is_not_equal(MIRROR_SECTOR)
	assert_int(_intel.search.picks).is_equal(2)


## A sector whose unexplored cells the Headquarters' ground does not reach is given up at once.
func test_a_sector_the_ground_does_not_reach_is_given_up_at_once() -> void:
	_settle()
	_explore(MIRROR)
	var relief: ReliefFacts = ReliefFacts.new()
	relief.active = true
	relief.ground.resize(CELLS)
	relief.ground.fill(10)
	for line: int in range(32, 40):
		for col: int in range(32, 40):
			relief.ground[line * SIDE + col] = ReliefFacts.NONE
	_memory.relief = relief
	_run(10)
	assert_int(_memory.search_skipped[MIRROR_SECTOR]).is_equal(1)
	assert_int(_memory.search_sector).is_not_equal(MIRROR_SECTOR)
	assert_int(relief.ground[_base().y * SIDE + _base().x]).is_greater_equal(0)


## Lens 2: in a partly reachable sector the goal skips the cells the ground does not reach. The
## mirror sector's columns 32-33 are walled off, so (32, 33), the goal on open ground, is passed
## over for a reached cell, and the sector is kept.
func test_a_partly_reached_sector_walks_only_to_reached_cells() -> void:
	_settle()
	_explore(MIRROR)
	var relief: ReliefFacts = ReliefFacts.new()
	relief.active = true
	relief.ground.resize(CELLS)
	relief.ground.fill(10)
	for line: int in range(32, 40):
		for col: int in range(32, 34):
			relief.ground[line * SIDE + col] = ReliefFacts.NONE
	_memory.relief = relief
	_run(10)
	assert_int(_memory.search_sector).is_equal(MIRROR_SECTOR)
	assert_int(_memory.search_skipped[MIRROR_SECTOR]).is_equal(0)
	assert_int(_base().x).is_greater_equal(34)
	assert_int(relief.ground[_base().y * SIDE + _base().x]).is_greater_equal(0)


## With the enemy half searched, the own half follows: sector 10 (tiles 0-7 x 16-23) is nearer home,
## the only cells left unexplored.
func test_the_own_half_is_searched_once_the_enemy_half_is_done() -> void:
	_settle()
	_world.fog.explored.fill(1)
	for line: int in range(16, 24):
		for col: int in range(0, 8):
			_world.fog.explored[line * SIDE + col] = 0
	_run(10)
	assert_int(_memory.search_sector).is_equal(10)
	assert_int(_intel.sector_at(_base().x, _base().y)).is_equal(10)


## Nothing left to search and no enemy seen for 900 ticks: the re-sweep runs from the mirror point,
## with no HQ vehicle seen. Before 900 ticks the estimate stays the mirror point.
func test_a_stale_close_out_re_sweeps_from_the_mirror_point() -> void:
	_settle()
	_world.fog.explored.fill(1)
	_run(10)  # The first think sizes the sightings.
	_memory.seen_last_tick.fill(100)
	_run(999)
	assert_array([_base()]).is_equal([MIRROR])
	assert_int(_intel.search.sweeps).is_equal(0)
	_run(1000)
	assert_int(_intel.search.sweeps).is_equal(1)
	assert_int(_memory.sweep_sector).is_equal(MIRROR_SECTOR)  # Nearest the mirror point first.


## Lens 1, A1: a stale sweep held through a sighting charges its hold only for the thinks that
## sweep. The wave marches (the hold counts), an enemy shows at 1100 and the AI goes stale again at
## 4000: the 3000-tick gap would pass Normal's `sweep_hold_ticks` 2700 and give the sector up
## unvisited.
func test_a_stale_sweep_held_through_a_sighting_counts_no_gap() -> void:
	_settle()
	_world.fog.explored.fill(1)
	_run(10)  # The first think sizes the sightings.
	_memory.squad_role[AiArmy.WAVE] = 0
	_memory.squad_state[AiArmy.WAVE] = AiMemory.SquadState.WAVE
	_memory.seen_last_tick.fill(100)
	_run(1000)
	assert_int(_memory.sweep_sector).is_equal(MIRROR_SECTOR)
	_memory.seen_last_tick.fill(1100)  # An enemy row seen: not stale.
	_run(1100)
	assert_int(_memory.sweep_last).is_equal(AiMemory.NONE)
	_run(4000)
	assert_int(_memory.sweep_sector).is_equal(MIRROR_SECTOR)
	assert_int(_memory.search_swept[MIRROR_SECTOR]).is_equal(0)
	assert_int(_memory.sweep_spent).is_equal(0)


func test_with_stale_ticks_off_nothing_is_re_swept() -> void:
	_settle()
	_intel.search.stale_ticks = 0
	_world.fog.explored.fill(1)
	_run(5000)
	assert_array([_base()]).is_equal([MIRROR])
	assert_int(_intel.search.sweeps).is_equal(0)


## Both seats of the half-turn rig, in mirrored situations, walk mirrored cells in the same order.
func test_both_seats_search_mirrored_cells_in_the_same_order() -> void:
	_settle()
	var hq: int = _type("headquarters")
	var mine: int = -1
	var theirs: int = -1
	for row: int in _world.unit_count():
		if _world.type_index[row] == hq:
			if _world.owner[row] == 1:
				mine = row
			elif _world.owner[row] == 2:
				theirs = row
	_world.pos_x[theirs] = SIDE * 1000 - _world.pos_x[mine]
	_world.pos_y[theirs] = SIDE * 1000 - _world.pos_y[mine]
	_world.fog.explored.fill(0)
	_world.fog.visible.fill(0)
	var def: OpponentDef = Rig.def_of("fossil")
	var intel2: AiIntel = AiIntel.create(def, Rig.level_of("normal"), 2)
	var memory2: AiMemory = AiMemory.create(def)
	var seen: Array[Vector2i] = [HOME_TILE, MIRROR]
	var order1: Array[Vector2i] = []
	var order2: Array[Vector2i] = []
	for step: int in 4:
		for tile: Vector2i in seen:
			_explore(tile)
			_explore(Vector2i(SIDE - 1 - tile.x, SIDE - 1 - tile.y), 2)
		_run(10 + step)
		memory2.commands_left = 8
		var out2: Array[Command] = []
		intel2.run(PlayerView.of(_world, 2), memory2, _rng, out2)
		order1.append(_base())
		order2.append(Vector2i(SIDE - 1 - memory2.base_x, SIDE - 1 - memory2.base_y))
		seen.append(_base())
	assert_array(order2).is_equal(order1)
	assert_int(order1.size()).is_equal(4)


## Lens 2: on a transpose map (map_2, map_3 and Kestrel Flats are) the two seats, in transposed
## situations, walk transposed cells in the same order: the tie key is reflected for the seat whose
## enemy lies to the west, as the sweep's is. Homes on tiles (7, 32) and (32, 7); each seat has
## explored a disc of radius 3 round its first goal, so the nearest unexplored cells tie on the
## circle.
func test_both_seats_search_transposed_cells_in_the_same_order() -> void:
	_settle()
	_world.map_symmetry = MapRelief.SYM_TRANSPOSE
	var hq: int = _type("headquarters")
	for row: int in _world.unit_count():
		if _world.type_index[row] == hq and _world.owner[row] == 1:
			_world.pos_x[row] = 7500
			_world.pos_y[row] = 32500
		elif _world.type_index[row] == hq and _world.owner[row] == 2:
			_world.pos_x[row] = 32500
			_world.pos_y[row] = 7500
	_world.fog.explored.fill(0)
	_world.fog.visible.fill(0)
	var def: OpponentDef = Rig.def_of("fossil")
	var intel2: AiIntel = AiIntel.create(def, Rig.level_of("normal"), 2)
	var memory2: AiMemory = AiMemory.create(def)
	var seen: Array[Vector2i] = [Vector2i(7, 32), Vector2i(32, 7)]
	var order1: Array[Vector2i] = []
	var order2: Array[Vector2i] = []
	for step: int in 4:
		for tile: Vector2i in seen:
			for dy: int in range(-3, 4):
				for dx: int in range(-3, 4):
					var at: Vector2i = tile + Vector2i(dx, dy)
					if (
						dx * dx + dy * dy > 9
						or at.x < 0
						or at.y < 0
						or at.x >= SIDE
						or at.y >= SIDE
					):
						continue
					_explore(at)
					_explore(Vector2i(at.y, at.x), 2)
		_run(10 + step)
		memory2.commands_left = 8
		var out2: Array[Command] = []
		intel2.run(PlayerView.of(_world, 2), memory2, _rng, out2)
		order1.append(_base())
		order2.append(Vector2i(memory2.base_y, memory2.base_x))
		seen.append(_base())
	assert_array(order2).is_equal(order1)
	assert_int(order1.size()).is_equal(4)


## Lens 2: the sector pick breaks its ties the same way for both seats of a transpose map. Each
## seat gives up its picked sector at once; the picks, sector by sector, are transposed.
@warning_ignore("integer_division")
func test_both_seats_pick_transposed_sectors_in_the_same_order() -> void:
	_settle()
	_world.map_symmetry = MapRelief.SYM_TRANSPOSE
	var hq: int = _type("headquarters")
	for row: int in _world.unit_count():
		if _world.type_index[row] == hq:
			var mine: bool = _world.owner[row] == 1
			_world.pos_x[row] = 7500 if mine else 32500
			_world.pos_y[row] = 32500 if mine else 7500
	_world.fog.explored.fill(0)
	_explore(Vector2i(32, 7))
	_explore(Vector2i(7, 32), 2)
	var def: OpponentDef = Rig.def_of("fossil")
	var intel2: AiIntel = AiIntel.create(def, Rig.level_of("normal"), 2)
	var memory2: AiMemory = AiMemory.create(def)
	var picks1: Array[int] = []
	var picks2: Array[int] = []
	for step: int in 6:
		_run(10 + step)
		memory2.commands_left = 8
		var out2: Array[Command] = []
		intel2.run(PlayerView.of(_world, 2), memory2, _rng, out2)
		var one: int = _memory.search_sector
		var two: int = memory2.search_sector
		picks1.append(one)
		picks2.append(two % 5 * 5 + two / 5)  # The transposed sector (5 x 5 sectors).
		_memory.search_skipped[one] = 1
		_memory.search_sector = AiMemory.NONE
		memory2.search_skipped[two] = 1
		memory2.search_sector = AiMemory.NONE
	assert_array(picks2).is_equal(picks1)
