extends GdUnitTestSuite
## P814 (ADR 0061 section 5): in a cross match (`ore_mixed` 1) `AiEconomy._orient` ranks only the
## ore cells of its harvester's kind (its `harvester_type`'s `type_harvest_kind`), so the refinery
## goes by a cell its tankers will take. The tie rule and the distance are unchanged. Seats are
## mirrored: Kestrel Flats with Fossil on seat 1 and Renew on seat 2, and the same map with the
## seats swapped, give each faction the half turn of its cell. A match of one kind, and a view
## without the kinds, rank every cell as before. The fog is opened in every case.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")

const SIDE: int = 64
const REFINERY: Dictionary[String, String] = {"fossil": "refinery", "renew": "renew_refinery"}


func test_in_a_cross_match_each_ai_latches_the_nearest_cell_of_its_own_kind() -> void:
	var world: World = _world(SmokeRun.FLATS)
	assert_int(world.ore_mixed).is_equal(1)
	for entry: Array in [["fossil", 1], ["renew", 2]]:
		var economy: AiEconomy = _latch(world, entry[0], entry[1])
		var note: String = String(entry[0])
		var kind: int = _kind_of(world, economy._ore)
		var own: int = world.type_harvest_kind[economy._harvester_type]
		assert_int(kind).override_failure_message(note).is_equal(own)
		assert_int(_gap(world, economy, economy._ore)).override_failure_message(note).is_equal(
			_least_gap(world, economy, own)
		)
	# The two factions take different kinds: their cells are of different kinds.
	var fossil: AiEconomy = _latch(_world(SmokeRun.FLATS), "fossil", 1)
	var renew: AiEconomy = _latch(_world(SmokeRun.FLATS), "renew", 2)
	assert_int(_kind_of(world, fossil._ore)).is_not_equal(_kind_of(world, renew._ore))


func test_swapped_seats_give_each_faction_the_half_turn_of_its_cell() -> void:
	for faction: String in ["fossil", "renew"]:
		var on_flats: int = 1 if faction == "fossil" else 2
		var one: AiEconomy = _latch(_world(SmokeRun.FLATS), faction, on_flats)
		var two: AiEconomy = _latch(_world(SmokeRun.FLATS_MIRRORED), faction, 3 - on_flats)
		assert_int(one._ore.x).override_failure_message(faction).is_greater_equal(0)
		assert_object(two._ore).override_failure_message(faction).is_equal(
			Vector2i(SIDE - 1 - one._ore.x, SIDE - 1 - one._ore.y)
		)


func test_a_match_of_one_kind_or_a_view_without_kinds_ranks_every_cell() -> void:
	var mirror: World = _world(SmokeRun.FOSSIL_MIRROR)
	assert_int(mirror.ore_mixed).is_equal(0)
	var economy: AiEconomy = _latch(mirror, "fossil", 1)
	assert_int(_gap(mirror, economy, economy._ore)).is_equal(_least_gap(mirror, economy, -1))
	# With `ore_mixed` 0 the kinds are not read, whatever they hold: all LITHIUM, the same cell.
	var scrambled: World = _world(SmokeRun.FOSSIL_MIRROR)
	scrambled.ore_kind.fill(World.HarvestKind.LITHIUM)
	assert_object(_latch(scrambled, "fossil", 1)._ore).is_equal(economy._ore)
	# A cross match whose view carries no kinds (`ore_kind` empty): every cell, not a crash.
	var bare: World = _world(SmokeRun.FLATS)
	bare.ore_kind = PackedByteArray()
	var renew: AiEconomy = _latch(bare, "renew", 2)
	assert_int(_gap(bare, renew, renew._ore)).is_equal(_least_gap(bare, renew, -1))
	# And with the kinds the renew AI's nearest own cell is no nearer than the nearest of all.
	var cross: World = _world(SmokeRun.FLATS)
	var own: AiEconomy = _latch(cross, "renew", 2)
	assert_int(_gap(cross, own, own._ore)).is_greater_equal(_least_gap(cross, own, -1))


# --- Helpers ---------------------------------------------------------------------------------


## The scenario at `path` with the fog open.
func _world(path: String) -> World:
	var world: World = SmokeRun.world_of(1, path)
	AiRig.explore_all(world)
	return world


## A fresh Normal economy of `faction` for `player`, run until it PLACEs its refinery, which latches
## its ore cell (`_orient` at the first PLACE).
func _latch(world: World, faction: String, player: int) -> AiEconomy:
	var economy: AiEconomy = AiEconomy.create(Rig.def_of(faction), Rig.level_of("normal"), player)
	var type: int = AiRig.type_of(world, REFINERY[faction])
	var queue: int = player * World.TABS + World.Tab.STRUCTURES
	world.queue_type[queue * world.queue_slots] = type
	world.queue_count[queue] = 1
	world.queue_progress[queue] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK
	var memory: AiMemory = AiMemory.create(Rig.def_of(faction))
	for _think: int in 12:
		memory.commands_left = 99
		var out: Array[Command] = []
		economy.run(
			PlayerView.of(world, player), memory, DetRandom.create(1, DetRandom.STREAM_AI_BASE), out
		)
		if economy._turns >= 0:
			break
	world.queue_count[queue] = 0
	return economy


## The kind of the ore cell at `tile`, -1 for none.
func _kind_of(world: World, tile: Vector2i) -> int:
	var index: int = world.ore_cell.find(tile.y * world.map_cols + tile.x)
	return world.ore_kind[index] if index >= 0 else -1


## `_orient`'s distance (squared, in half tiles) from `economy`'s Headquarters centre to `tile`.
func _gap(world: World, economy: AiEconomy, tile: Vector2i) -> int:
	var hq: int = economy._hq_type
	var centre: Vector2i = Vector2i(
		economy._anchor.x * 2 + world.type_foot_w[hq], economy._anchor.y * 2 + world.type_foot_h[hq]
	)
	var off: Vector2i = Vector2i(tile.x * 2 + 1 - centre.x, tile.y * 2 + 1 - centre.y)
	return off.x * off.x + off.y * off.y


## The least `_gap` among the ore cells of `kind` (-1: every cell).
@warning_ignore("integer_division")
func _least_gap(world: World, economy: AiEconomy, kind: int) -> int:
	var least: int = 1 << 40
	for index: int in world.ore_cell.size():
		if kind >= 0 and world.ore_kind[index] != kind:
			continue
		var cell: int = world.ore_cell[index]
		var tile: Vector2i = Vector2i(cell % world.map_cols, cell / world.map_cols)
		least = mini(least, _gap(world, economy, tile))
	return least
