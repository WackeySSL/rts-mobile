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
const TransposeMatch: GDScript = preload("res://tests/ai/support/transpose_match.gd")

const SIDE: int = 64
const REFINERY: Dictionary[String, String] = {"fossil": "refinery", "renew": "renew_refinery"}
const REFINERY_HARVESTER: Dictionary[String, String] = {
	"fossil": "harvester", "renew": "renew_tanker"
}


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


func test_a_base_that_has_explored_only_the_other_kind_still_aims_at_its_cell() -> void:
	# P814b: at the first PLACE a base may have seen one cell of its field, of the other kind. The
	# nearest explored cell of any kind is the aim then, not (-1, -1). A second other-kind cell, the
	# one nearest the enemy's Headquarters, is explored too: the fallback ranks from its own
	# Headquarters, so the nearer of the two wins.
	for entry: Array in [["fossil", 1, "renew"], ["renew", 2, "fossil"]]:
		var world: World = _world(SmokeRun.FLATS)
		var own: int = world.type_harvest_kind[AiRig.type_of(world, REFINERY_HARVESTER[entry[0]])]
		var other: int = 1 - own
		var economy: AiEconomy = _latch(world, entry[0], entry[1])
		var enemy: AiEconomy = _latch(world, entry[2], 3 - entry[1])
		var cell: int = _nearest_cell(world, economy, other, -1)
		var far: int = _nearest_cell(world, enemy, other, -1)
		assert_int(_gap(world, economy, _tile(far))).is_greater(_gap(world, economy, _tile(cell)))
		_explore_only(world, entry[1], [far, cell])
		var latched: AiEconomy = _latch(world, entry[0], entry[1])
		assert_object(latched._ore).override_failure_message(entry[0]).is_equal(_tile(cell))


func test_an_own_kind_cell_beats_a_nearer_cell_of_the_other_kind() -> void:
	for entry: Array in [["fossil", 1], ["renew", 2]]:
		var world: World = _world(SmokeRun.FLATS)
		var own: int = world.type_harvest_kind[AiRig.type_of(world, REFINERY_HARVESTER[entry[0]])]
		var economy: AiEconomy = _latch(world, entry[0], entry[1])
		var near: int = _nearest_cell(world, economy, 1 - own, -1)
		var far: int = _nearest_cell(world, economy, own, _gap(world, economy, _tile(near)))
		assert_int(_gap(world, economy, _tile(far))).is_greater(_gap(world, economy, _tile(near)))
		_explore_only(world, entry[1], [near, far])
		var latched: AiEconomy = _latch(world, entry[0], entry[1])
		assert_object(latched._ore).override_failure_message(entry[0]).is_equal(_tile(far))


func test_a_mirror_match_ranks_the_nearer_cell_whatever_its_kind() -> void:
	var world: World = _world(SmokeRun.FOSSIL_MIRROR)
	assert_int(world.ore_mixed).is_equal(0)
	var economy: AiEconomy = _latch(world, "fossil", 1)
	var near: int = _nearest_cell(world, economy, -1, -1)
	var far: int = _nearest_cell(world, economy, -1, _gap(world, economy, _tile(near)))
	var own: int = world.type_harvest_kind[AiRig.type_of(world, "harvester")]
	# The kinds are ignored in a match of one kind: the nearer cell wins though it is the other kind.
	world.ore_kind[world.ore_cell.find(near)] = 1 - own
	world.ore_kind[world.ore_cell.find(far)] = own
	_explore_only(world, 1, [near, far])
	assert_object(_latch(world, "fossil", 1)._ore).is_equal(_tile(near))


func test_the_fallback_cell_is_latched_with_the_turn_and_not_recomputed() -> void:
	var world: World = _world(SmokeRun.FLATS)
	var economy: AiEconomy = _latch(world, "fossil", 1)
	var other: int = _nearest_cell(world, economy, 1, -1)
	_explore_only(world, 1, [other])
	var fresh: AiEconomy = _latch(world, "fossil", 1)
	assert_object(fresh._ore).is_equal(_tile(other))
	# Later the fog opens on an own-kind cell: the aim and the turn stay as they were latched.
	AiRig.explore_all(world)
	var turns: int = fresh._turns
	_place_again(world, fresh, "fossil", 1)
	assert_object(fresh._ore).is_equal(_tile(other))
	assert_int(fresh._turns).is_equal(turns)


func test_the_tie_rule_of_the_fallback_picks_mirrored_cells_for_both_seats() -> void:
	# Two other-kind cells at the same distance from each Headquarters (as the layout suite's tie
	# test), the only ones explored: both seats take the mirrored one.
	var ring: Array[Vector2i] = [Vector2i(14, 8), Vector2i(8, 14)]
	for entry: Array in [["fossil", 1], ["renew", 2]]:
		var world: World = _world(SmokeRun.FLATS)
		var own: int = world.type_harvest_kind[AiRig.type_of(world, REFINERY_HARVESTER[entry[0]])]
		var other: int = 1 - own
		var cells: PackedInt32Array = PackedInt32Array()
		for cell: Vector2i in ring:
			if entry[1] == 1:
				cells.append(cell.y * SIDE + cell.x)
			else:
				cells.append((SIDE - 1 - cell.y) * SIDE + SIDE - 1 - cell.x)
		world.ore_cell = cells
		world.ore_kind = PackedByteArray([other, other])
		var latched: AiEconomy = _latch(world, entry[0], entry[1])
		var want: Vector2i = ring[0] if entry[1] == 1 else Vector2i(SIDE - 15, SIDE - 9)
		assert_object(latched._ore).override_failure_message(entry[0]).is_equal(want)


## P814b on the real scenario: Kestrel Flats cross, the full controllers, the real start fog. Each
## economy aims at an ore cell (before the fix the fossil one stayed at (-1, -1) and its refinery
## went by the plain spiral), and the two first refineries are point mirrors of each other.
func test_each_cross_ai_aims_its_first_refinery_at_ore_and_the_two_are_mirrors() -> void:
	var levels: Array[String] = ["normal", "normal"]
	var match_setup: Dictionary = SmokeRun.start(1, "cross", levels)
	var world: World = match_setup["world"]
	var controllers: Array[AiController] = match_setup["controllers"]
	SmokeRun.run(world, match_setup["loop"], controllers, 1500)
	var sites: Dictionary[int, Vector2i] = {}
	var wide: Dictionary[int, int] = {}
	for row: int in world.unit_count():
		var id: String = world.type_ids[world.type_index[row]]
		if id == "refinery" or id == "renew_refinery":
			var owner: int = world.owner[row]
			if not sites.has(owner):
				sites[owner] = world.footprint_origin(row)
				wide[owner] = world.type_foot_w[world.type_index[row]]
	assert_bool(sites.has(1) and sites.has(2)).is_true()
	for controller: AiController in controllers:
		var ai: OpponentAi = controller as OpponentAi
		(
			assert_int(ai.economy._ore.x)
			. override_failure_message("seat %d" % ai.player_id)
			. is_greater_equal(0)
		)
	var aims: Dictionary[int, Vector2i] = {}
	for controller: AiController in controllers:
		aims[(controller as OpponentAi).player_id] = (controller as OpponentAi).economy._ore
	assert_object(aims[2]).is_equal(Vector2i(SIDE - 1 - aims[1].x, SIDE - 1 - aims[1].y))
	assert_int(wide[1]).is_equal(wide[2])
	assert_object(sites[2]).is_equal(
		Vector2i(SIDE - sites[1].x - wide[1], SIDE - sites[1].y - wide[1])
	)


## P814b on a transpose map (the P684 fixture, its seat 2 in the reflected frame), made a cross
## match with every ore cell of the other kind: the fallback ranks them, and its tie (the fixture's
## field and its extra cell are as near the Headquarters) goes the same way in both frames, so
## seat 2's aim is the transpose of seat 1's.
func test_on_a_transpose_map_the_fallback_tie_gives_transposed_cells() -> void:
	var aims: Array[Vector2i] = []
	for player: int in [1, 2]:
		var world: World = TransposeMatch.start(1, ["normal", "normal"] as Array[String])["world"]
		assert_int(world.map_symmetry).is_equal(MapRelief.SYM_TRANSPOSE)
		AiRig.explore_all(world)
		world.ore_mixed = 1
		var own: int = world.type_harvest_kind[AiRig.type_of(world, "harvester")]
		world.ore_kind.fill(1 - own)
		var economy: AiEconomy = _latch(world, "fossil", player)
		assert_bool(economy._reflect).is_equal(player == 2)
		aims.append(economy._ore)
	assert_int(aims[0].x).is_greater_equal(0)
	assert_object(aims[1]).is_equal(Vector2i(aims[0].y, aims[0].x))


# --- Helpers ---------------------------------------------------------------------------------


## The scenario at `path` with the fog open.
func _world(path: String) -> World:
	var world: World = SmokeRun.world_of(1, path)
	AiRig.explore_all(world)
	return world


## A fresh Normal economy of `faction` for `player`, run until it PLACEs its refinery, which latches
## its ore cell (`_orient` at the first PLACE).
func _latch(world: World, faction: String, player: int) -> AiEconomy:
	var economy: AiEconomy = _economy_of(faction, player)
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


## A fresh Normal economy of `faction` for `player`.
func _economy_of(faction: String, player: int) -> AiEconomy:
	return AiEconomy.create(Rig.def_of(faction), Rig.level_of("normal"), player)


## Closes the fog and explores only the ore `cells`.
func _explore_only(world: World, player: int, cells: Array[int]) -> void:
	world.fog.explored.fill(0)
	for cell: int in cells:
		world.fog.explored[(player - 1) * world.map_cols * world.map_rows + cell] = 1


func _tile(cell: int) -> Vector2i:
	return Vector2i(cell % SIDE, cell / SIDE)


## The ore cell of `kind` (-1: any) nearest `economy`'s Headquarters, leaving out the cells at a
## gap of `beyond` or less.
func _nearest_cell(world: World, economy: AiEconomy, kind: int, beyond: int) -> int:
	var best: int = -1
	var least: int = 1 << 40
	for index: int in world.ore_cell.size():
		var cell: int = world.ore_cell[index]
		if kind >= 0 and world.ore_kind[index] != kind:
			continue
		var gap: int = _gap(world, economy, _tile(cell))
		if gap > beyond and gap < least:
			least = gap
			best = cell
	return best


## Runs `economy` (already latched) again until it PLACEs its refinery.
func _place_again(world: World, economy: AiEconomy, faction: String, player: int) -> void:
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
		for command: Command in out:
			if command.type == Command.Type.PLACE:
				return
