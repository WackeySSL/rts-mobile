extends GdUnitTestSuite
## A refinery its tankers cannot walk to (plan row P697i, docs/plans/2026-12-04-p697i-refinery-slot-
## reach.md): when the first legal spiral slot of a refinery head has no walk from any known own-
## kind ore to its dock point (`AiEconomy._no_walk`), the head leaves the spiral for the dense set
## in walk order (`_dense_by_walk`); a slot with a walk places as before. River Valley seed 3 is the
## case: a corner base whose last legal slot lies across the water from every field. The rig is the
## fossil mirror on Kestrel Flats with the fog opened, as the layout suite's.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")


## With water all round the first refinery slot's footprint (no ore on that ring), its dock has no
## walk: the refinery goes to another tile, one whose dock the walk reaches; on open ground the same
## economy takes that slot.
func test_a_slot_with_no_walk_to_ore_is_left_for_a_reachable_tile() -> void:
	var open_world: World = _flats()
	var open_place: Vector2i = _place_refinery(open_world, 1)
	assert_int(open_place.x).is_greater_equal(0)
	var world: World = _flats()
	var view: PlayerView = PlayerView.of(world, 1)
	var head: int = view.type_index_of(&"refinery")
	var size: Vector2i = Vector2i(view.type_foot_w[head], view.type_foot_h[head])
	for at: int in ProductionSpawn.ring_length(size):
		var ring: Vector2i = ProductionSpawn.ring_tile(open_place, size, at)
		assert_bool(world.ore_cell.has(ring.y * world.map_cols + ring.x)).is_false()
	var water: int = world.terrain_ids.find(&"water")
	assert_int(water).is_greater_equal(0)
	for at: int in ProductionSpawn.ring_length(size):
		var ring: Vector2i = ProductionSpawn.ring_tile(open_place, size, at)
		world.set_terrain(ring.y * world.map_cols + ring.x, water)
	var economy: AiEconomy = _economy(1)
	var placed: Vector2i = _place_with(world, economy, 1)
	assert_int(placed.x).is_greater_equal(0)
	assert_bool(placed == open_place).is_false()
	var after: PlayerView = PlayerView.of(world, 1)
	assert_bool(economy._no_walk(after, head, open_place)).is_true()
	assert_int(economy._tile_walk(after, head, placed)).is_greater_equal(0)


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


func _flats() -> World:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	AiRig.explore_all(world)
	return world


func _economy(player: int) -> AiEconomy:
	return AiEconomy.create(Rig.def_of("fossil"), Rig.level_of("normal"), player)


## The tile a fresh Normal fossil economy of `player` places its first refinery on in `world`
## ((-1, -1) when none within 40 thinks).
func _place_refinery(world: World, player: int) -> Vector2i:
	return _place_with(world, _economy(player), player)


## The top-left tile `economy` places a ready refinery on (its PLACE is applied, so the refinery
## then stands in `world`); (-1, -1) when none within 40 thinks.
@warning_ignore("integer_division")
func _place_with(world: World, economy: AiEconomy, player: int) -> Vector2i:
	var type: int = AiRig.type_of(world, "refinery")
	var queue: int = player * World.TABS + World.Tab.STRUCTURES
	world.queue_type[queue * world.queue_slots] = type
	world.queue_count[queue] = 1
	world.queue_progress[queue] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK
	var mind: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	for _think: int in 40:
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
				return Vector2i(col, line)
	return Vector2i(-1, -1)
