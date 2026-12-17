extends GdUnitTestSuite
## A refinery its tankers cannot walk to (plan row P697i, docs/plans/2026-12-04-p697i-refinery-slot-
## reach.md): when the first legal spiral slot of a refinery head has no walk from any known own-
## kind ore to its dock point (`AiEconomy._no_walk`), the head leaves the spiral for the dense set
## in walk order (`_dense_by_walk`); a slot with a walk places as before. River Valley seed 3 is the
## case: a corner base whose last legal slot lies across the water from every field. Here a moat of
## water one tile out round the slot (its ring stays dry, so the slot is legal) cuts it off. The rig
## is the fossil mirror on Kestrel Flats with the fog opened, as the layout suite's.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")


## A moat round the first refinery slot: the slot is still legal, but its dock has no walk, so the
## refinery goes to another tile, one whose dock the walk reaches; on open ground the same economy
## takes that slot.
func test_a_slot_with_no_walk_to_ore_is_left_for_a_reachable_tile() -> void:
	var open_place: Vector2i = _place_refinery(_flats(), 1)
	assert_int(open_place.x).is_greater_equal(0)
	var world: World = _moated(open_place)
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	assert_int(view.placement(head, open_place.x, open_place.y)).is_equal(Placement.Reason.OK)
	var economy: AiEconomy = _economy(1)
	var placed: Vector2i = _place_with(world, economy, 1)
	assert_int(placed.x).is_greater_equal(0)
	assert_bool(placed == open_place).is_false()
	var after: PlayerView = PlayerView.of(world, 1)
	assert_bool(economy._no_walk(after, head, open_place)).is_true()
	assert_int(economy._tile_walk(after, head, placed)).is_greater_equal(0)


## With no tile of the dense set reaching known ore either (Highlands seed 30: the only known
## field lies beyond the base's reach), a slot with no walk keeps the spiral: leaving it would only
## delay the refinery.
func test_a_slot_with_no_walk_stays_when_no_tile_in_reach_has_one() -> void:
	var open_place: Vector2i = _place_refinery(_flats(), 1)
	var world: World = _moated(open_place)
	var economy: AiEconomy = _economy(1)
	_place_with(world, economy, 1)
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	assert_bool(economy._no_walk(view, head, open_place)).is_true()
	assert_bool(economy._dense_reaches).is_true()
	economy._dense_reaches = false
	assert_bool(economy._no_walk(view, head, open_place)).is_false()


## With the only known ore cell walled in by water far from the base, no tile of the dense set has
## a walk (`_dense_reaches` false), so no slot is left for it.
@warning_ignore("integer_division")
func test_no_tile_reaches_ore_that_is_walled_in_far_away() -> void:
	var world: World = _flats()
	var economy: AiEconomy = _economy(1)
	var placed: Vector2i = _place_with(world, economy, 1)
	var cols: int = world.map_cols
	var far: int = -1
	var most: int = -1
	for cell: int in world.ore_cell:
		var gap: int = absi(cell % cols - placed.x) + absi(cell / cols - placed.y)
		if gap > most:
			most = gap
			far = cell
	assert_int(most).is_greater(40)
	for cell: int in world.ore_cell:
		if cell != far:
			world.fog.explored[cell] = 0
	var water: int = world.terrain_ids.find(&"water")
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var x: int = far % cols + dx
			var y: int = far / cols + dy
			if (dx != 0 or dy != 0) and x >= 0 and y >= 0 and x < cols and y < world.map_rows:
				world.set_terrain(y * cols + x, water)
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	economy._dense_for = Vector3i(-1, -1, -1)
	assert_bool(economy._dense_by_walk(view, head).is_empty()).is_false()
	assert_bool(economy._dense_reaches).is_false()
	assert_bool(economy._no_walk(view, head, placed)).is_false()


## A refinery that reaches the plain dense fallback (a full cycle of spiral misses, as a corner base
## on Highlands) tries the tiles ring by ring as before, not in walk order: the AI knows little ore
## that early in a match.
@warning_ignore("integer_division")
func test_the_plain_dense_fallback_keeps_its_ring_order_for_a_refinery() -> void:
	var scout: AiEconomy = _economy(1)
	_place_with(_flats(), scout, 1)
	var world: World = _flats()
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	var expected: Vector2i = Vector2i(-1, -1)
	for at: int in scout._dense.size() / 2:
		var offset: Vector2i = Vector2i(scout._dense[at * 2], scout._dense[at * 2 + 1])
		var tile: Vector2i = scout._frame_tile(view, head, offset)
		if view.placement(head, tile.x, tile.y) == Placement.Reason.OK:
			expected = tile
			break
	assert_int(expected.x).is_greater_equal(0)
	var economy: AiEconomy = _economy(1)
	economy._miss_head = head
	economy._misses = 1 << 20
	var placed: Vector2i = _place_with(world, economy, 1)
	assert_bool(economy._dense_now).is_false()
	assert_array([placed.x, placed.y]).is_equal([expected.x, expected.y])
	scout._dense_for = Vector3i(-1, -1, -1)
	var by_walk: PackedInt32Array = scout._dense_by_walk(view, head)
	var first: int = by_walk[0]
	var walk_first: Vector2i = scout._frame_tile(
		view, head, Vector2i(scout._dense[first * 2], scout._dense[first * 2 + 1])
	)
	assert_bool(walk_first == expected).is_false()


## Row 106: once a refinery stands complete, a refinery that reaches the plain dense fallback tries
## the tiles in walk order where the level asks for it (Normal), and ring by ring where it does not.
@warning_ignore("integer_division")
func test_after_a_complete_refinery_the_plain_fallback_goes_by_the_walk() -> void:
	assert_int(Rig.level_of("normal").walk_after_refinery).is_equal(1)
	var world: World = _flats()
	var first: Vector2i = _place_refinery(world, 1)  # Complete: `add_building` stands it at once.
	assert_int(first.x).is_greater_equal(0)
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	var scout: AiEconomy = _economy(1)
	_place_with(_flats(), scout, 1)  # Its anchor and frame, as the economy's own run sets them.
	scout._dense_for = Vector3i(-1, -1, -1)
	var by_walk: PackedInt32Array = scout._dense_by_walk(view, head)
	var walk_pick: Vector2i = _first_ok(scout, view, head, by_walk)
	var ring_pick: Vector2i = _first_ok(scout, view, head, PackedInt32Array())
	assert_bool(walk_pick == ring_pick).is_false()
	var economy: AiEconomy = _economy(1)
	economy._miss_head = head
	economy._misses = 1 << 20
	var placed: Vector2i = _place_with(world, economy, 1)
	assert_bool(economy._dense_now).is_false()
	assert_array([placed.x, placed.y]).is_equal([walk_pick.x, walk_pick.y])


## The same with the level's switch off: ring order, as before row 106.
@warning_ignore("integer_division")
func test_with_the_switch_off_the_plain_fallback_keeps_its_ring_order() -> void:
	var world: World = _flats()
	_place_refinery(world, 1)
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	var scout: AiEconomy = _economy(1)
	_place_with(_flats(), scout, 1)
	var ring_pick: Vector2i = _first_ok(scout, view, head, PackedInt32Array())
	var level: AiDifficultyDef = Rig.level_of("normal").duplicate()
	level.walk_after_refinery = 0
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), level, 1)
	economy._miss_head = head
	economy._misses = 1 << 20
	var placed: Vector2i = _place_with(world, economy, 1)
	assert_array([placed.x, placed.y]).is_equal([ring_pick.x, ring_pick.y])


## The first tile of `economy`'s dense set, in `order` (ring order when empty), a refinery may stand
## on in `view`.
@warning_ignore("integer_division")
func _first_ok(
	economy: AiEconomy, view: PlayerView, head: int, order: PackedInt32Array
) -> Vector2i:
	for step: int in economy._dense.size() / 2:
		var at: int = step if order.is_empty() else order[step]
		var offset: Vector2i = Vector2i(economy._dense[at * 2], economy._dense[at * 2 + 1])
		var tile: Vector2i = economy._frame_tile(view, head, offset)
		if view.placement(head, tile.x, tile.y) == Placement.Reason.OK:
			return tile
	return Vector2i(-1, -1)


## `_no_walk` answers false for a head that is no refinery, and for a refinery slot whose dock the
## walk reaches; the dense order is empty for a head that is no refinery.
func test_only_a_refinery_with_no_walk_leaves_the_spiral() -> void:
	var world: World = _flats()
	var economy: AiEconomy = _economy(1)
	var placed: Vector2i = _place_with(world, economy, 1)
	var view: PlayerView = PlayerView.of(world, 1)
	var refinery: int = view.type_index_of(&"refinery")
	var plant: int = AiRig.type_of(world, "power_plant")
	assert_int(plant).is_greater_equal(0)
	assert_bool(economy._no_walk(view, plant, placed)).is_false()
	assert_bool(economy._dense_by_walk(view, plant).is_empty()).is_true()
	assert_bool(economy._dense_by_walk(view, refinery).is_empty()).is_false()
	assert_bool(economy._no_walk(view, refinery, placed)).is_false()


## The dense order puts every tile whose dock the walk reaches first, by walk (the least first), and
## a tile whose dock is on ore (walk 0) has a walk: it never leaves the spiral.
@warning_ignore("integer_division")
func test_the_dense_order_goes_by_the_walk_and_a_dock_on_ore_has_one() -> void:
	var world: World = _flats()
	var economy: AiEconomy = _economy(1)
	_place_with(world, economy, 1)
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	var order: PackedInt32Array = economy._dense_by_walk(view, head)
	assert_int(order.size()).is_equal(economy._dense.size() / 2)
	var last: int = 0
	var reached: bool = true
	var zero: Vector2i = Vector2i(-1, -1)
	for at: int in order:
		var offset: Vector2i = Vector2i(economy._dense[at * 2], economy._dense[at * 2 + 1])
		var tile: Vector2i = economy._frame_tile(view, head, offset)
		var steps: int = economy._tile_walk(view, head, tile)
		if steps < 0:
			reached = false
			continue
		assert_bool(reached).override_failure_message("reached after unreached").is_true()
		assert_int(steps).is_greater_equal(last)
		last = steps
		if steps == 0 and zero.x < 0:
			zero = tile
	assert_int(zero.x).override_failure_message("no tile with its dock on ore").is_greater_equal(0)
	assert_bool(economy._no_walk(view, head, zero)).is_false()
	assert_bool(reached).override_failure_message("no unreached tile to rank last").is_false()


## With one `placement` call a think, the head that left its spiral slot keeps searching the dense
## set on the next thinks: with the first dense tiles taken by units, it still gets past them (it
## does not go back to the slot and start the dense set again each think).
@warning_ignore("integer_division")
func test_a_head_that_left_the_spiral_stays_on_the_dense_set() -> void:
	var open_place: Vector2i = _place_refinery(_flats(), 1)
	var twin: World = _moated(open_place)
	var scout: AiEconomy = _economy(1)
	scout._tries_max = 1
	_place_with(twin, scout, 1)
	var view: PlayerView = PlayerView.of(twin, 1)
	var head: int = view.type_index_of(&"refinery")
	assert_int(scout._dense_order.size()).is_greater(4)
	var world: World = _moated(open_place)
	for step: int in 4:
		var at: int = scout._dense_order[step]
		var offset: Vector2i = Vector2i(scout._dense[at * 2], scout._dense[at * 2 + 1])
		var tile: Vector2i = scout._frame_tile(view, head, offset)
		AiRig.add_unit_of(world, 1, "rifle_squad", tile.x * 1000 + 1000, tile.y * 1000 + 1000)
		(
			assert_int(PlayerView.of(world, 1).placement(head, tile.x, tile.y))
			. override_failure_message("dense step %d at %s" % [step, tile])
			. is_not_equal(Placement.Reason.OK)
		)
	var economy: AiEconomy = _economy(1)
	economy._tries_max = 1
	var placed: Vector2i = _place_with(world, economy, 1)
	assert_int(placed.x).is_greater_equal(0)
	assert_bool(placed == open_place).is_false()
	assert_int(economy._tile_walk(PlayerView.of(world, 1), head, placed)).is_greater_equal(0)


## Row 251 (River Valley seed 11 at 56): before any own-kind ore is explored, the first legal
## spiral slot lay on a plateau sealed off by cliffs; the guard had no ore to walk from, so the
## refinery stood there and its harvester could never dock. The walk now starts from home while no
## ore is known: the sealed slot is passed over for the next legal spiral slot with a walk (the
## spiral's own grid, not a tile pressed against the HQ).
func test_with_no_ore_known_a_slot_on_a_sealed_plateau_is_left() -> void:
	var open_place: Vector2i = _first_spiral(_unseen_ore(_flats()), false)
	assert_int(open_place.x).is_greater_equal(0)
	assert_array(_xy(_place_refinery(_unseen_ore(_flats()), 1))).is_equal(_xy(open_place))
	var expected: Vector2i = _first_spiral(_plateau(_unseen_ore(_flats()), open_place), true)
	assert_int(expected.x).is_greater_equal(0)
	assert_bool(expected == open_place).is_false()
	var world: World = _plateau(_unseen_ore(_flats()), open_place)
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	assert_int(view.placement(head, open_place.x, open_place.y)).is_equal(Placement.Reason.OK)
	var economy: AiEconomy = _economy(1)
	var placed: Vector2i = _place_with(world, economy, 1)
	assert_array(_xy(placed)).is_equal(_xy(expected))
	var after: PlayerView = PlayerView.of(world, 1)
	assert_bool(economy._known_ore(after).is_empty()).is_true()
	assert_bool(economy._walk_home).is_true()
	assert_bool(economy._dense_now).is_false()
	assert_bool(economy._no_walk(after, head, open_place)).is_true()
	assert_int(economy._tile_walk(after, head, placed)).is_greater_equal(0)


## With no ore known and open ground, the walk from home reaches the first legal spiral slot: the
## refinery stands where it stood before row 251.
func test_with_no_ore_known_an_open_slot_places_as_before() -> void:
	var expected: Vector2i = _first_spiral(_unseen_ore(_flats()), false)
	assert_int(expected.x).is_greater_equal(0)
	var world: World = _unseen_ore(_flats())
	var economy: AiEconomy = _economy(1)
	var placed: Vector2i = _place_with(world, economy, 1)
	assert_array(_xy(placed)).is_equal(_xy(expected))
	assert_bool(economy._walk_home).is_true()


## Under the home walk the anchor's own cells are no start and no tile on them counts as reached:
## the starts are the HQ's open ring, a tile on the HQ covers closed ground, and with the HQ's whole
## ring closed nothing reaches at all, so no slot is left (`_dense_reaches` false).
@warning_ignore("integer_division")
func test_the_home_walk_never_counts_the_hq_itself() -> void:
	var world: World = _unseen_ore(_flats())
	var economy: AiEconomy = _economy(1)
	_place_with(world, economy, 1)
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	economy._dense_for = Vector3i(-1, -1, -1)
	economy._dense_by_walk(view, head)
	assert_bool(economy._dense_reaches).is_true()
	var move_class: int = view.type_move_class[economy._harvester_type]
	var costs: PackedByteArray = economy._walk_costs
	assert_bool(AiHomeWalk.covers_closed(costs, move_class, view, head, economy._anchor)).is_true()
	var starts: PackedInt32Array = AiHomeWalk.ring_cells(
		costs, move_class, view, economy._anchor, economy._anchor_size
	)
	assert_int(starts.size()).is_greater(0)
	for cell: int in starts:
		var at: Vector2i = Vector2i(cell % view.map_cols, cell / view.map_cols)
		assert_bool(Rect2i(economy._anchor, economy._anchor_size).has_point(at)).is_false()
	var water: int = world.terrain_ids.find(&"water")
	var size: Vector2i = economy._anchor_size
	for at: int in ProductionSpawn.ring_length(size):
		var ring: Vector2i = ProductionSpawn.ring_tile(economy._anchor, size, at)
		world.set_terrain(ring.y * world.map_cols + ring.x, water)
	var closed: PlayerView = PlayerView.of(world, 1)
	economy._dense_for = Vector3i(-1, -1, -1)
	economy._dense_by_walk(closed, head)
	assert_bool(economy._walk_home).is_true()
	assert_bool(economy._dense_reaches).is_false()


## A walk order that changes during a dense search (ore seen, a building placed) starts again at
## its best rank instead of carrying the old resume index into the new order.
func test_a_new_walk_order_starts_at_its_best_rank() -> void:
	var open_place: Vector2i = _place_refinery(_flats(), 1)
	var scout: AiEconomy = _economy(1)
	var expected: Vector2i = _place_with(_moated(open_place), scout, 1)
	var world: World = _moated(open_place)
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	scout._dense_for = Vector3i(-1, -1, -1)
	var order: PackedInt32Array = scout._dense_by_walk(view, head)
	var rank: int = -1
	for at: int in order.size():
		var offset: Vector2i = Vector2i(
			scout._dense[order[at] * 2], scout._dense[order[at] * 2 + 1]
		)
		if scout._frame_tile(view, head, offset) == expected:
			rank = at
	assert_int(rank).is_greater_equal(0)
	var economy: AiEconomy = _economy(1)
	economy._miss_head = head
	economy._dense_now = true
	economy._dense_resume = rank + 1  # A stale index past the best tile of the new order.
	var placed: Vector2i = _place_with(world, economy, 1)
	assert_array(_xy(placed)).is_equal(_xy(expected))


## The first slot of a fresh Normal fossil economy's spiral (no aim: no ore known) that a refinery
## may stand on in `world`, passing over a slot with no walk when `need_walk`. The economy's
## census and frame come from one run on `world` (its commands are not applied).
@warning_ignore("integer_division")
func _first_spiral(world: World, need_walk: bool) -> Vector2i:
	var scout: AiEconomy = _economy(1)
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	var mind: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	mind.commands_left = 99
	var out: Array[Command] = []
	scout.run(view, mind, DetRandom.create(1, DetRandom.STREAM_AI_BASE), out)
	scout._orient(view, mind, true)
	for slot: int in scout._spiral.size() / 2:
		var tile: Vector2i = scout._slot_tile(view, head, slot)
		if view.placement(head, tile.x, tile.y) != Placement.Reason.OK:
			continue
		if scout._cuts_lane(view, head, tile) or scout._cuts_exit(view, head, tile):
			continue
		if need_walk and scout._no_walk(view, head, tile):
			continue
		return tile
	return Vector2i(-1, -1)


func _xy(tile: Vector2i) -> Array[int]:
	return [tile.x, tile.y]


## `world` with every ore cell unexplored (the rest of the map stays open).
func _unseen_ore(world: World) -> World:
	for cell: int in world.ore_cell:
		world.fog.explored[cell] = 0
	return world


## `world` with a plateau under the refinery footprint at `tile` and its ring (HIGH), walled by a
## ring of CLIFF round that (`ProductionSpawn.ring_tile` gives the ring outside a box; cost 0 for
## every ground class, as `WorldLoad` writes a cliff): the footprint is still legal, but no ground
## unit reaches its dock.
func _plateau(world: World, tile: Vector2i) -> World:
	var type: int = AiRig.type_of(world, "refinery")
	var size: Vector2i = Vector2i(world.type_foot_w[type], world.type_foot_h[type])
	var cols: int = world.map_cols
	var cells: int = cols * world.map_rows
	for y: int in range(tile.y - 1, tile.y + size.y + 1):
		for x: int in range(tile.x - 1, tile.x + size.x + 1):
			world.height[y * cols + x] = MapRelief.HIGH
	var outer: Vector2i = tile - Vector2i.ONE
	var wide: Vector2i = size + Vector2i(2, 2)
	for at: int in ProductionSpawn.ring_length(wide):
		var rim: Vector2i = ProductionSpawn.ring_tile(outer, wide, at)
		if rim.x < 0 or rim.y < 0 or rim.x >= cols or rim.y >= world.map_rows:
			continue
		var cell: int = rim.y * cols + rim.x
		assert_bool(world.ore_cell.has(cell)).is_false()
		world.height[cell] = MapRelief.CLIFF
		for move_class: int in World.GROUND_CLASSES:
			world.move_cost[move_class * cells + cell] = 0
	return world


func _flats() -> World:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	AiRig.explore_all(world)
	return world


## The Kestrel world with a moat of water round the refinery footprint at `tile`, one tile out: the
## footprint's own ring stays dry, the ring round that is water.
func _moated(tile: Vector2i) -> World:
	var world: World = _flats()
	var type: int = AiRig.type_of(world, "refinery")
	var size: Vector2i = Vector2i(world.type_foot_w[type], world.type_foot_h[type])
	var water: int = world.terrain_ids.find(&"water")
	var outer: Vector2i = tile - Vector2i.ONE
	var wide: Vector2i = size + Vector2i(2, 2)
	for at: int in ProductionSpawn.ring_length(size):
		var ring: Vector2i = ProductionSpawn.ring_tile(tile, size, at)
		assert_bool(world.ore_cell.has(ring.y * world.map_cols + ring.x)).is_false()
	for at: int in ProductionSpawn.ring_length(wide):
		var moat: Vector2i = ProductionSpawn.ring_tile(outer, wide, at)
		if moat.x >= 0 and moat.y >= 0 and moat.x < world.map_cols and moat.y < world.map_rows:
			world.set_terrain(moat.y * world.map_cols + moat.x, water)
	return world


func _economy(player: int) -> AiEconomy:
	return AiEconomy.create(Rig.def_of("fossil"), Rig.level_of("normal"), player)


## The tile a fresh Normal fossil economy of `player` places its first refinery on in `world`.
func _place_refinery(world: World, player: int) -> Vector2i:
	return _place_with(world, _economy(player), player)


## The top-left tile `economy` places a ready refinery on (its PLACE is applied, so the refinery
## then stands in `world`); (-1, -1) when none within 1200 thinks.
@warning_ignore("integer_division")
func _place_with(world: World, economy: AiEconomy, player: int) -> Vector2i:
	var type: int = AiRig.type_of(world, "refinery")
	var queue: int = player * World.TABS + World.Tab.STRUCTURES
	world.queue_type[queue * world.queue_slots] = type
	world.queue_count[queue] = 1
	world.queue_progress[queue] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK
	var mind: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	for _think: int in 1200:
		mind.commands_left = 99
		var out: Array[Command] = []
		economy.run(
			PlayerView.of(world, player), mind, DetRandom.create(1, DetRandom.STREAM_AI_BASE), out
		)
		for command: Command in out:
			if command.type == Command.Type.PLACE:
				# The PLACE point is the centre of the footprint's top-left tile (`_placed_at`).
				var col: int = command.target_x / 1000
				var line: int = command.target_y / 1000
				world.add_building(player, type, col, line)
				return Vector2i(col, line)
	return Vector2i(-1, -1)
