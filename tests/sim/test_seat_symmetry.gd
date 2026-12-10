extends GdUnitTestSuite
## Seat probes of the sim (plan row P195, the diagnosis of the top seat's 98% in the first balance
## run): is anything in the sim itself a reason for player 1 to win? The map, the spawns, a duel of
## mirrored groups and a march are symmetric, and since ADR 0033 so are the refinery's dock and the
## factory's exit (they face the map centre). These cases pin it.

const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")
const Transpose: GDScript = preload("res://tests/sim/support/transpose_world.gd")

const MAP_PATH: String = "res://data/maps/kestrel_flats.tres"
## A tanker's capacity (`type_harvest`), the step in which a refinery's income moves.
const ONE_LOAD: int = 500
const SIDE: int = 64
const SIDE_MILLI: int = 63999


func test_the_map_is_its_own_half_turn() -> void:
	var map: MapDef = load(MAP_PATH) as MapDef
	assert_int(map.rows.size()).is_equal(SIDE)
	for line: int in SIDE:
		var turned: String = ""
		for column: int in SIDE:
			turned += map.rows[SIDE - 1 - line][SIDE - 1 - column]
		assert_str(map.rows[line]).is_equal(turned)


func test_the_fossil_mirror_spawns_are_half_turns_of_each_other() -> void:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	var first: Array[Vector2i] = _centres(world, 1)
	var second: Array[Vector2i] = _centres(world, 2)
	assert_int(first.size()).is_equal(second.size())
	var turned: Array[Vector2i] = []
	for centre: Vector2i in first:
		turned.append(Vector2i(SIDE * 1000 - centre.x, SIDE * 1000 - centre.y))
	for centre: Vector2i in turned:
		assert_bool(second.has(centre)).is_true()


## What each player has explored after the first fog turns is a half turn of the other's (209 tiles
## each). It stops being one within 30 ticks of an AI match: the rifles' formation slots and the
## one-tick fog turn put 12 tiles apart (measured in a no-combat match), so a placement slot on the
## edge of the explored area, like (3, 3) for player 1, is open to one player and not the other.
func test_the_explored_tiles_start_as_half_turns() -> void:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	var none: Array[Command] = []
	for _tick: int in 12:
		Sim.step(world, none)
	var cells: int = world.fog.cells
	var seen: PackedByteArray = world.fog.explored
	var first: int = 0
	for cell: int in cells:
		first += 1 if seen[cell] != 0 else 0
		assert_bool(seen[cell] != 0).is_equal(seen[cells + cells - 1 - cell] != 0)
	assert_int(first).is_equal(209)


## Twelve of one type each, mirrored, attack-moving at each other on open ground: the survivors
## differ by at most 2 whichever player's rows come first. (Measured: rifle 4-4, heavy tank 6-6 and
## 6-5; the rocket squad's duel flips with the row order, 3-6 against 6-3, so it is no case here.)
func test_a_duel_of_mirrored_groups_is_not_decided_by_the_seat() -> void:
	for type_id: String in ["rifle_squad", "heavy_tank"]:
		for second_first: bool in [false, true]:
			var left: Vector2i = _duel(type_id, second_first)
			assert_int(absi(left.x - left.y)).is_less_equal(2)


## One group of eight marches the same way from either corner: the arrival ticks differ by at most
## 6 (measured: rifle 726 and 729, heavy tank 675 and 671).
func test_a_march_takes_as_long_from_either_corner() -> void:
	for type_id: String in ["rifle_squad", "heavy_tank"]:
		var first: int = _march(1, type_id)
		var second: int = _march(2, type_id)
		assert_int(first).is_greater(0)
		assert_int(second).is_greater(0)
		assert_int(absi(first - second)).is_less_equal(6)


## A refinery and its two tankers at mirrored footprints earn the same in 3000 ticks: the dock
## faces the map centre for both players (ADR 0033), so the half turn of a refinery has the half
## turn of its dock. Measured credits harvested with two tankers each: footprint at (11, 3) and
## its half turn 9500 and 9600, at (3, 11) and its half turn 10000 and 10000; within 5 %.
## Row 99 (FlowCache serves every working field an equal share, so the first load lands at
## another tick): (11, 3) 10000 and 9675, (3, 11) 9000 and 9500. The ids' cadences ((tick + id) %
## period) still put one load (a tanker's capacity, 500) between two seats at the end of a run, so
## the bound is the larger of 5 % and one load: one load is the smallest step the income takes. The
## id-based cadence is the next neutral-key row (the line-check stagger, P195g's link).
func test_a_refinerys_dock_faces_the_centre_so_the_same_site_earns_the_same_for_both() -> void:
	for origin: Vector2i in [Vector2i(11, 3), Vector2i(3, 11)]:
		var earned: Vector2i = _harvest(origin)
		assert_int(earned.x).is_greater(5000)
		assert_int(absi(earned.x - earned.y)).override_failure_message(str(origin)).is_less_equal(
			maxi(earned.x / 20, ONE_LOAD)
		)


## A vehicle factory at (3, 7) and at its half turn each make one light tank, which then walks to
## its side's staging point. The exit faces the map centre for both (ADR 0033), so the two walks
## are the same within 6 ticks (measured: 63 and 59 from (3, 7), 5 and 5 from (11, 7)).
func test_a_factorys_exit_faces_the_centre_so_both_players_units_leave_the_same_way() -> void:
	for origin: Vector2i in [Vector2i(3, 7), Vector2i(11, 7)]:
		var walks: Vector2i = _exit_walk(origin)
		assert_int(walks.x).is_greater(0)
		assert_int(walks.y).is_greater(0)
		assert_int(absi(walks.x - walks.y)).override_failure_message(str(origin)).is_less_equal(6)


## Two mirrored bases of the AI's first 11 buildings (player 1's first valid slots, player 2 the
## half turn), 100000 credits and the same queue each: 1500 ticks give both the same count, so
## production itself has no seat bias when the layout is mirrored.
func test_mirrored_bases_make_the_same_number_of_units() -> void:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	var none: Array[Command] = []
	var spiral: PackedInt32Array = PlacementSpiral.cells(64)
	for id: String in [
		"power_plant", "refinery", "barracks", "power_plant", "vehicle_factory", "fossil_radar"
	]:
		var view: PlayerView = PlayerView.of(world, 1)
		var type: int = view.type_index_of(StringName(id))
		for slot: int in 64:
			var col: int = 7 + spiral[slot * 2] * 4
			var line: int = 7 + spiral[slot * 2 + 1] * 4
			if view.placement(type, col, line) == Placement.Reason.OK:
				var wide: int = view.type_foot_w[type]
				world.add_building(1, type, col, line)
				world.add_building(2, type, SIDE - col - wide, SIDE - line - wide)
				break
		for _tick: int in 6:
			Sim.step(world, none)
	world.credits[1] = 100000
	world.credits[2] = 100000
	var rifle: int = PlayerView.of(world, 1).type_index_of(&"rifle_squad")
	var loop: MatchLoop = MatchLoop.create(null, "", 1, world)
	var orders: Array[Command] = []
	for tick: int in 1500:
		if tick % 60 == 0:
			for player: int in [1, 2]:
				orders.append(Command.queue(player, rifle))
		loop.step(world, orders)
		orders.clear()
	var counts: Array[int] = [0, 0, 0]
	for row: int in world.unit_count():
		counts[world.owner[row]] += 1 if world.type_speed[world.type_index[row]] > 0 else 0
	assert_int(counts[1]).is_greater(5)
	assert_int(counts[1]).is_equal(counts[2])


## P684 (ADR 0055 section 8, ADR 0033): the transpose of a map swaps SOUTH with EAST and NORTH with
## WEST, so a building's mirror image must face the mirrored side. Off the diagonals the rule is
## geometric and holds as it is. On the anti-diagonal, where the starts lie, the rule's half turn
## ties ((+, -) EAST, (-, +) WEST) are not the transpose's (EAST and SOUTH), so a transpose map
## takes SOUTH for the second tie: every tile of the 64 x 64 map but the main diagonal (a tile that
## is its own transpose) then faces as the mirror image of its transpose.
func test_the_facing_rule_is_equivariant_under_the_transpose() -> void:
	var checked: int = 0
	for row: int in SIDE:
		for column: int in SIDE:
			if column == row:
				continue
			var here: int = _facing_at(column, row, MapRelief.SYM_TRANSPOSE)
			var there: int = _facing_at(row, column, MapRelief.SYM_TRANSPOSE)
			assert_int(there).override_failure_message("(%d, %d)" % [column, row]).is_equal(
				_transposed_side(here)
			)
			checked += 1
	assert_int(checked).is_equal(SIDE * SIDE - SIDE)


## A half turn map keeps ADR 0033's rule exactly: the same tile on the anti-diagonal faces EAST or
## WEST by its half, whatever the other arguments, and the transpose argument changes no tile that
## is not the second anti-diagonal tie.
func test_a_half_turn_map_keeps_the_rule_and_only_the_second_tie_moves() -> void:
	var moved: int = 0
	for row: int in SIDE:
		for column: int in SIDE:
			var half: int = _facing_at(column, row, MapRelief.SYM_HALF_TURN)
			var turned: int = _facing_at(SIDE - 1 - column, SIDE - 1 - row, MapRelief.SYM_HALF_TURN)
			assert_int(turned).is_equal((half + 2) % 4)
			if _facing_at(column, row, MapRelief.SYM_TRANSPOSE) != half:
				moved += 1
				assert_int(column + row).is_equal(SIDE - 1)
				assert_int(half).is_equal(Buildings.Facing.WEST)
	assert_int(moved).is_equal(SIDE >> 1)


## A refinery of each seat on the anti-diagonal tie (player 1's at (16, 45), player 2's on its
## transpose (45, 16)), the fixture's ore beside each base and two tankers each: both earn within
## 5 % in 3000 ticks, or within one load of each other. Under the half turn's tie rule the measured
## earnings were 6000 and 8000 at (16, 45) (the fixture's first ore layout): a seat bias that the
## transpose tie removes. Row 125 (line-check stagger): (20, 41) earned 5500 and 5500 and now earns
## 5500 and 6000, one load apart (an earning is a whole number of loads, and the harvest turns stay
## on the id until the Harvest follow-up row, so a delivery can land a few ticks before or after
## the sample); 500 is more than 5 % of 5500, hence the one-load allowance.
func test_a_refinery_on_the_anti_diagonal_earns_alike_for_both_seats() -> void:
	for origin: Vector2i in [Vector2i(16, 45), Vector2i(20, 41)]:
		var earned: Vector2i = _harvest_transposed(origin)
		assert_int(earned.x).is_greater(3000)
		(
			assert_int(absi(earned.x - earned.y))
			. override_failure_message("%s: %s" % [origin, earned])
			. is_less_equal(maxi(earned.x / 20, ONE_LOAD))
		)


## The centres of player `player`'s rows at the start, in milli-tiles, sorted.
func _centres(world: World, player: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for row: int in world.unit_count():
		if world.owner[row] == player:
			found.append(Vector2i(world.pos_x[row], world.pos_y[row]))
	found.sort_custom(
		func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y)
	)
	return found


## The survivors (player 1, player 2) after 900 ticks of two mirrored groups of 12 around the map's
## centre. With `second_first` player 2's rows get the lower ids in the odd places.
func _duel(type_id: String, second_first: bool) -> Vector2i:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	var type: int = PlayerView.of(world, 1).type_index_of(StringName(type_id))
	var ids_1: PackedInt32Array = PackedInt32Array()
	var ids_2: PackedInt32Array = PackedInt32Array()
	for at: int in 12:
		var x: int = 32000 - 4000 - (at % 4) * 1500
		var y: int = 32000 - 4000 - at / 4 * 1500
		if second_first and at % 2 == 1:
			ids_2.append(world.add_unit(2, type, SIDE_MILLI - x, SIDE_MILLI - y))
			ids_1.append(world.add_unit(1, type, x, y))
		else:
			ids_1.append(world.add_unit(1, type, x, y))
			ids_2.append(world.add_unit(2, type, SIDE_MILLI - x, SIDE_MILLI - y))
	var orders: Array[Command] = [
		Command.attack_move(1, ids_1, 60000, 60000), Command.attack_move(2, ids_2, 3000, 3000)
	]
	var loop: MatchLoop = MatchLoop.create(null, "", 1, world)
	for _tick: int in 900:
		loop.step(world, orders)
		orders.clear()
	var left: Vector2i = Vector2i.ZERO
	for row: int in world.unit_count():
		if world.type_index[row] == type:
			left += Vector2i(1 if world.owner[row] == 1 else 0, 1 if world.owner[row] == 2 else 0)
	return left


## The tick at which all eight units of `player` stand within 4 tiles of the far base's corner.
func _march(player: int, type_id: String) -> int:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	var type: int = PlayerView.of(world, 1).type_index_of(StringName(type_id))
	var ids: PackedInt32Array = PackedInt32Array()
	for at: int in 8:
		var x: int = 14500 + at % 4 * 1200
		var y: int = 14500 + at / 4 * 1200
		ids.append(
			world.add_unit(
				player,
				type,
				x if player == 1 else SIDE_MILLI - x,
				y if player == 1 else SIDE_MILLI - y
			)
		)
	var goal: int = 50500 if player == 1 else SIDE_MILLI - 50500
	var orders: Array[Command] = [Command.move(player, ids, goal, goal)]
	var loop: MatchLoop = MatchLoop.create(null, "", 1, world)
	for tick: int in 3000:
		loop.step(world, orders)
		orders.clear()
		var near: int = 0
		for id: int in ids:
			var row: int = world.index_of(id)
			var dx: int = world.pos_x[row] - goal
			var dy: int = world.pos_y[row] - goal
			near += 1 if dx * dx + dy * dy < 4000 * 4000 else 0
		if near == ids.size():
			return tick
	return -1


## The credits harvested after 3000 ticks by (player 1, player 2) with a finished refinery and its
## free tanker twice: player 1's at `origin`, player 2's on the half turn of that footprint.
func _harvest(origin: Vector2i) -> Vector2i:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	var type: int = PlayerView.of(world, 1).type_index_of(&"refinery")
	var turned: Vector2i = Vector2i(SIDE - origin.x - 3, SIDE - origin.y - 3)
	var first: int = world.index_of(world.add_building(1, type, origin.x, origin.y))
	var second: int = world.index_of(world.add_building(2, type, turned.x, turned.y))
	for row: int in [first, first, second, second]:
		assert_bool(ProductionSpawn.spawn_free(world, row)).is_true()
	# The tankers of one seat spawn on the one dock point. Separation splits them by the per-owner
	# stagger, turned over in the far half of a half-turn map (row 145), so the tankers of the two
	# seats stand on exact half turns of each other after the first split.
	_assert_mirrored(
		world, func(x: int, y: int) -> Vector2i: return Vector2i(SIDE * 1000 - x, SIDE * 1000 - y)
	)
	var none: Array[Command] = []
	for _tick: int in 3000:
		Sim.step(world, none)
	return Vector2i(world.stat_harvested[1], world.stat_harvested[2])


## The row of the first tanker `player` has (its two are the next two rows after its refinery).
func first_tanker(world: World, player: int) -> int:
	for row: int in world.unit_count():
		if world.owner[row] == player and world.type_harvest[world.type_index[row]] > 0:
			return row
	return -1


## The ticks a light tank from a factory at `origin` (player 1) and one from its half turn (player
## 2) need from the first tick they exist to within 1.5 tiles of their staging points.
func _exit_walk(origin: Vector2i) -> Vector2i:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	var view: PlayerView = PlayerView.of(world, 1)
	var factory: int = view.type_index_of(&"vehicle_factory")
	var tank: int = view.type_index_of(&"light_tank")
	world.add_building(1, factory, origin.x, origin.y)
	world.add_building(2, factory, SIDE - origin.x - 3, SIDE - origin.y - 3)
	world.credits[1] = 5000
	world.credits[2] = 5000
	var orders: Array[Command] = [Command.queue(1, tank), Command.queue(2, tank)]
	var loop: MatchLoop = MatchLoop.create(null, "", 1, world)
	var born: Array[int] = [0, -1, -1]
	var walked: Array[int] = [0, 0, 0]
	var ids: Array[int] = [0, 0, 0]
	for tick: int in 1500:
		loop.step(world, orders)
		orders.clear()
		for player: int in [1, 2]:
			if ids[player] == 0:
				for row: int in world.unit_count():
					if world.owner[row] == player and world.type_index[row] == tank:
						ids[player] = world.unit_id[row]
						born[player] = tick
						var stage: int = 12500 if player == 1 else SIDE_MILLI - 12500
						orders.append(
							Command.move(player, PackedInt32Array([ids[player]]), stage, stage)
						)
			elif walked[player] == 0:
				var at: int = world.index_of(ids[player])
				var stage: int = 12500 if player == 1 else SIDE_MILLI - 12500
				var dx: int = world.pos_x[at] - stage
				var dy: int = world.pos_y[at] - stage
				if dx * dx + dy * dy < 1500 * 1500:
					walked[player] = tick - born[player]
	return Vector2i(walked[1], walked[2])


## The side the transpose gives `side` (a `Buildings.Facing`): SOUTH and EAST swap, WEST and NORTH.
func _transposed_side(side: int) -> int:
	return [
		Buildings.Facing.EAST, Buildings.Facing.NORTH, Buildings.Facing.WEST, Buildings.Facing.SOUTH
	][side]


## The credits harvested after 3000 ticks by (player 1, player 2) on the transpose fixture with a
## finished refinery and its free tanker twice: player 1's at `origin`, player 2's on the transpose.
func _harvest_transposed(origin: Vector2i) -> Vector2i:
	var world: World = World.from_scenario(
		Transpose.scenario(), DetRandom.create(1, DetRandom.STREAM_SIM)
	)
	var type: int = PlayerView.of(world, 1).type_index_of(&"refinery")
	var first: int = world.index_of(world.add_building(1, type, origin.x, origin.y))
	var second: int = world.index_of(world.add_building(2, type, origin.y, origin.x))
	for row: int in [first, first, second, second]:
		assert_bool(ProductionSpawn.spawn_free(world, row)).is_true()
	_assert_mirrored(world, func(x: int, y: int) -> Vector2i: return Vector2i(y, x))
	var none: Array[Command] = []
	for _tick: int in 3000:
		Sim.step(world, none)
	return Vector2i(world.stat_harvested[1], world.stat_harvested[2])


## After one tick, player 2's two tankers stand on `mirror` of the points of player 1's, in the same
## order and with the same stagger (row 145: the tie of two units on one point is the stagger's,
## not the row's).
func _assert_mirrored(world: World, mirror: Callable) -> void:
	var none: Array[Command] = []
	Sim.step(world, none)
	var mine: int = first_tanker(world, 1)
	var theirs: int = first_tanker(world, 2)
	for at: int in 2:
		var turned: Vector2i = mirror.call(world.pos_x[mine + at], world.pos_y[mine + at])
		assert_int(world.stagger[theirs + at]).is_equal(world.stagger[mine + at])
		assert_int(world.pos_x[theirs + at]).override_failure_message("tanker %d x" % at).is_equal(
			turned.x
		)
		assert_int(world.pos_y[theirs + at]).override_failure_message("tanker %d y" % at).is_equal(
			turned.y
		)
	var first_point: Vector2i = Vector2i(world.pos_x[mine], world.pos_y[mine])
	var second_point: Vector2i = Vector2i(world.pos_x[mine + 1], world.pos_y[mine + 1])
	assert_object(first_point).is_not_equal(second_point)  # Split, on the axis the map's rule picks.


## `Buildings.facing` of the centre of tile (`column`, `row`) on the 64 x 64 map.
func _facing_at(column: int, row: int, symmetry: int) -> int:
	return Buildings.facing(SIDE, SIDE, column * 1000 + 500, row * 1000 + 500, symmetry)
