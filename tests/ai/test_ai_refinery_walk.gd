extends GdUnitTestSuite
## The refinery site by the tankers' walk (plan row P697g, docs/plans/2026-12-04-p697g-refinery-
## walk.md): `AiEconomy._walk_first` ranks the refinery head's slots by the walk from the aim ore
## cell to the point its tankers would unload at there (the sim's own `Harvest.dock_point`), over
## the ground the player knows (`KnownGround`). The rig is the fossil mirror on Kestrel Flats with
## the fog opened, as the layout suite's.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")


## Two mirrored seats rank the same slots in the same order (the slots are in each base's frame).
func test_mirrored_seats_rank_their_slots_alike() -> void:
	var world: World = _flats()
	var first: AiEconomy = _ranked(world, 1)
	var second: AiEconomy = _ranked(_flats(), 2)
	assert_int(first._ore_order.size()).is_greater(4)
	assert_array(second._ore_order).is_equal(first._ore_order)


## Water all round a slot's footprint (its dock and every ring tile; a slot whose ring holds no ore
## cell, so its tankers cannot load beside it) leaves them no way in: the slot, high in the order
## on open ground, goes after every slot whose dock the walk reaches.
func test_a_slot_whose_ring_is_all_water_goes_after_the_reachable_ones() -> void:
	var before: AiEconomy = _ranked(_flats(), 1)
	var world: World = _flats()
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	var size: Vector2i = Vector2i(view.type_foot_w[head], view.type_foot_h[head])
	var target: int = -1
	var tile: Vector2i = Vector2i.ZERO
	for at: int in before._ore_order.size():
		var slot: int = before._ore_order[at]
		tile = before._slot_tile(view, head, slot)
		var on_ore: bool = false
		for step: int in ProductionSpawn.ring_length(size):
			var ring: Vector2i = ProductionSpawn.ring_tile(tile, size, step)
			on_ore = on_ore or world.ore_cell.has(ring.y * world.map_cols + ring.x)
		if not on_ore:
			target = slot
			break
	assert_int(target).is_greater_equal(0)
	var was: int = before._ore_order.find(target)
	assert_int(was).is_less(before._ore_order.size() / 2)
	var water: int = world.terrain_ids.find(&"water")
	assert_int(water).is_greater_equal(0)
	for at: int in ProductionSpawn.ring_length(size):
		var ring: Vector2i = ProductionSpawn.ring_tile(tile, size, at)
		world.set_terrain(ring.y * world.map_cols + ring.x, water)
	var after: AiEconomy = _ranked(world, 1)
	assert_int(after._ore_order.find(target)).is_greater_equal(after._ore_order.size() / 2)


## The walk counts only buildings the player knows: an enemy building on the best slot's dock
## changes the order when the player sees it, and changes nothing when it is under fog the
## player's units do not see (and never saw: no last-seen record).
func test_an_unseen_enemy_building_does_not_change_the_ranking() -> void:
	var base: AiEconomy = _ranked(_blind(_flats()), 1)
	var best: int = base._ore_order[0]
	var probe: World = _flats()
	var view: PlayerView = PlayerView.of(probe, 1)
	var head: int = view.type_index_of(&"refinery")
	var dock: Vector2i = _dock_tile(base, view, head, best)
	var plant: int = AiRig.type_of(probe, "power_plant")
	assert_int(plant).is_greater_equal(0)
	var seen: World = _flats()
	seen.add_building(2, plant, dock.x, dock.y)
	var unseen: World = _flats()
	unseen.add_building(2, plant, dock.x, dock.y)
	assert_array(_ranked(_blind(unseen), 1)._ore_order).is_equal(base._ore_order)
	assert_array(_ranked(seen, 1)._ore_order).is_not_equal(_ranked(_flats(), 1)._ore_order)


## The AI's dock point over the costs it knows is the sim's dock (`Harvest._dock`) for a refinery
## it has placed: one rule, two callers.
func test_the_ai_dock_point_is_the_sims_dock_for_a_placed_refinery() -> void:
	var world: World = _flats()
	var economy: AiEconomy = _ranked(world, 1)  # Places the refinery.
	var type: int = AiRig.type_of(world, "refinery")
	var row: int = -1
	for at: int in world.unit_count():
		if world.owner[at] == 1 and world.type_index[at] == type:
			row = at
	assert_int(row).is_greater_equal(0)
	var view: PlayerView = PlayerView.of(world, 1)
	var move_class: int = world.type_move_class[economy._harvester_type]
	var costs: PackedByteArray = KnownGround.costs_of(view, move_class)
	var origin: Vector2i = Buildings.footprint_origin(world, row)
	var point: Vector3i = Harvest.dock_point(
		origin,
		Vector2i(world.type_foot_w[type], world.type_foot_h[type]),
		Buildings.turned_at(world, row, view.dock_of(type)),
		Buildings.walks_back(world, row),
		costs,
		move_class,
		world.map_cols,
		world.map_rows
	)
	var dock: Vector2i = Harvest._dock(world, row, move_class)
	assert_array([point.x * 1000 + 500, point.y * 1000 + 500]).is_equal([dock.x, dock.y])


func _flats() -> World:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	AiRig.explore_all(world)
	return world


## `world` with nothing visible to player 1 (the fog stays explored, so the map is known, but no
## enemy row is seen and none has a last-seen record).
func _blind(world: World) -> World:
	var cells: int = world.fog.cells
	for cell: int in cells:
		world.fog.visible[cell] = 0
	return world


## A fresh Normal fossil economy of `player` after one refinery search in `world` (its PLACE is
## applied, so the refinery then stands in `world`); its `_ore_order` is the ranking.
@warning_ignore("integer_division")
func _ranked(world: World, player: int) -> AiEconomy:
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), Rig.level_of("normal"), player)
	var type: int = AiRig.type_of(world, "refinery")
	var queue: int = player * World.TABS + World.Tab.STRUCTURES
	world.queue_type[queue * world.queue_slots] = type
	world.queue_count[queue] = 1
	world.queue_progress[queue] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK
	var mind: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	for _think: int in 12:
		mind.commands_left = 99
		var out: Array[Command] = []
		economy.run(
			PlayerView.of(world, player), mind, DetRandom.create(1, DetRandom.STREAM_AI_BASE), out
		)
		for command: Command in out:
			if command.type == Command.Type.PLACE:
				var col: int = (command.target_x - world.type_foot_w[type] * 500) / 1000
				var line: int = (command.target_y - world.type_foot_h[type] * 500) / 1000
				world.add_building(player, type, col, line)
				return economy
	return economy


## The dock tile of `head` on slot `slot` as the ranking turns it (the raw tile, before any ring
## fallback).
func _dock_tile(economy: AiEconomy, view: PlayerView, head: int, slot: int) -> Vector2i:
	var tile: Vector2i = economy._slot_tile(view, head, slot)
	var size: Vector2i = Vector2i(view.type_foot_w[head], view.type_foot_h[head])
	var facing: int = Buildings.facing(
		view.map_cols,
		view.map_rows,
		tile.x * 1000 + size.x * 500,
		tile.y * 1000 + size.y * 500,
		view.map_symmetry
	)
	return tile + Buildings.turned(view.dock_of(head), size.x, facing)
