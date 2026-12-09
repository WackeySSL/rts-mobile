extends GdUnitTestSuite
## P814 (ADR 0061 section 5): in a cross match (`ore_mixed` 1) `AiEconomy._orient` ranks only the
## ore cells of its harvester's kind (its `harvester_type`'s `type_harvest_kind`), so the refinery
## goes by a cell its tankers will take; P827 withdrew P814b's any-kind fallback, so a base that has
## seen no own cell yet leaves the aim unset and takes it at a later PLACE. The tie rule and the
## distance are unchanged. Seats are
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


func test_an_explored_field_of_the_other_side_is_never_the_aim() -> void:
	# P827 (withdrawing P814b's any-kind fallback): a base that has explored only cells of the other
	# side's kind, the one nearest its Headquarters among them, keeps its aim unset. The turn is
	# latched all the same.
	for entry: Array in [["fossil", 1, "renew"], ["renew", 2, "fossil"]]:
		var world: World = _world(SmokeRun.FLATS)
		var own: int = world.type_harvest_kind[AiRig.type_of(world, REFINERY_HARVESTER[entry[0]])]
		var other: int = 1 - own
		var economy: AiEconomy = _latch(world, entry[0], entry[1])
		var enemy: AiEconomy = _latch(world, entry[2], 3 - entry[1])
		var cell: int = _nearest_cell(world, economy, other, -1)
		var far: int = _nearest_cell(world, enemy, other, -1)
		_explore_only(world, entry[1], [far, cell])
		var latched: AiEconomy = _latch(world, entry[0], entry[1])
		var note: String = String(entry[0])
		assert_int(latched._turns).override_failure_message(note).is_equal(economy._turns)
		assert_object(latched._ore).override_failure_message(note).is_equal(Vector2i(-1, -1))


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


func test_with_no_own_cell_explored_the_aim_is_taken_at_the_first_later_place_that_sees_one(
) -> void:
	for entry: Array in [["fossil", 1], ["renew", 2]]:
		var world: World = _world(SmokeRun.FLATS)
		var own: int = world.type_harvest_kind[AiRig.type_of(world, REFINERY_HARVESTER[entry[0]])]
		var economy: AiEconomy = _latch(world, entry[0], entry[1])
		var other: int = _nearest_cell(world, economy, 1 - own, -1)
		var near: int = _nearest_cell(world, economy, own, -1)
		var far: int = _nearest_cell(world, economy, own, _gap(world, economy, _tile(near)))
		var note: String = String(entry[0])
		_explore_only(world, entry[1], [other])
		var fresh: AiEconomy = _latch(world, entry[0], entry[1])
		var turns: int = fresh._turns
		assert_int(turns).override_failure_message(note).is_greater_equal(0)
		assert_object(fresh._ore).override_failure_message(note).is_equal(Vector2i(-1, -1))
		# A later PLACE still sees no own cell: the aim stays unset. It estimates the enemy at its own
		# corner, behind it: the turn is not found again.
		var corner: Vector2i = Vector2i(0, 0) if entry[1] == 1 else Vector2i(SIDE - 1, SIDE - 1)
		_place_again(world, fresh, entry[0], entry[1], corner)
		assert_int(fresh._turns).override_failure_message(note).is_equal(turns)
		assert_object(fresh._ore).override_failure_message(note).is_equal(Vector2i(-1, -1))
		# The fog opens on the farther own cell: the next PLACE takes it, with the turn as latched.
		_explore_only(world, entry[1], [other, far])
		_place_again(world, fresh, entry[0], entry[1])
		assert_object(fresh._ore).override_failure_message(note).is_equal(_tile(far))
		assert_int(fresh._turns).override_failure_message(note).is_equal(turns)
		# The live levels rank the aim again at each refinery (row 104, `ore_stage_aware`): a nearer
		# own cell seen later takes it (one at the nearest gap: a tie goes by the frame rule of
		# `test_the_tie_rule_picks_mirrored_own_cells_for_both_seats`), the turn still as latched.
		AiRig.explore_all(world)
		_place_again(world, fresh, entry[0], entry[1])
		var aim: int = fresh._ore.y * world.map_cols + fresh._ore.x
		assert_int(world.ore_cell.find(aim)).override_failure_message(note).is_greater_equal(0)
		(
			assert_int(world.ore_kind[world.ore_cell.find(aim)])
			. override_failure_message(note)
			. is_equal(own)
		)
		assert_int(_gap(world, fresh, fresh._ore)).override_failure_message(note).is_equal(
			_gap(world, fresh, _tile(near))
		)
		assert_int(fresh._turns).override_failure_message(note).is_equal(turns)


func test_the_tie_rule_picks_mirrored_own_cells_for_both_seats() -> void:
	# Two own-kind cells at the same distance from each Headquarters (as the layout suite's tie
	# test), with two other-kind cells nearer still: both seats take the mirrored own cell.
	var ring: Array[Vector2i] = [Vector2i(14, 8), Vector2i(8, 14), Vector2i(11, 9), Vector2i(9, 11)]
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
		world.ore_kind = PackedByteArray([own, own, other, other])
		var economy: AiEconomy = _latch(world, entry[0], entry[1])
		assert_int(_gap(world, economy, ring[2] if entry[1] == 1 else _tile(cells[2]))).is_less(
			_gap(world, economy, ring[0] if entry[1] == 1 else _tile(cells[0]))
		)
		var want: Vector2i = ring[0] if entry[1] == 1 else Vector2i(SIDE - 15, SIDE - 9)
		assert_object(economy._ore).override_failure_message(entry[0]).is_equal(want)


## The real scenario (P814b's, kept under P827): Kestrel Flats cross, the full controllers, the
## real start fog. Each economy aims at a cell of its own kind by 1500 ticks, and the two aims and
## the two first refineries are point mirrors of each other.
func test_each_cross_ai_aims_its_first_refinery_at_its_own_ore_and_the_two_are_mirrors() -> void:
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
		var economy: AiEconomy = (controller as OpponentAi).economy
		aims[(controller as OpponentAi).player_id] = economy._ore
		assert_int(_kind_of(world, economy._ore)).is_equal(
			world.type_harvest_kind[economy._harvester_type]
		)
	assert_object(aims[2]).is_equal(Vector2i(SIDE - 1 - aims[1].x, SIDE - 1 - aims[1].y))
	assert_int(wide[1]).is_equal(wide[2])
	assert_object(sites[2]).is_equal(
		Vector2i(SIDE - sites[1].x - wide[1], SIDE - sites[1].y - wide[1])
	)


## On a transpose map (the P684 fixture, its seat 2 in the reflected frame), made a cross match:
## with every ore cell of the other kind neither seat aims at all; with every cell of its own kind
## the tie (the fixture's field and its extra cell are as near the Headquarters) goes the same way
## in both frames, so seat 2's aim is the transpose of seat 1's.
func test_on_a_transpose_map_the_seats_take_transposed_own_cells_and_never_the_other_kind() -> void:
	var aims: Array[Vector2i] = []
	for player: int in [1, 2]:
		for same: bool in [false, true]:
			var world: World = (
				TransposeMatch.start(1, ["normal", "normal"] as Array[String])["world"]
			)
			assert_int(world.map_symmetry).is_equal(MapRelief.SYM_TRANSPOSE)
			AiRig.explore_all(world)
			world.ore_mixed = 1
			var own: int = world.type_harvest_kind[AiRig.type_of(world, "harvester")]
			world.ore_kind.fill(own if same else 1 - own)
			var economy: AiEconomy = _latch(world, "fossil", player)
			assert_bool(economy._reflect).is_equal(player == 2)
			if same:
				aims.append(economy._ore)
			else:
				assert_object(economy._ore).is_equal(Vector2i(-1, -1))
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


## Runs `economy` (already latched) again until it PLACEs its refinery, with the enemy base
## estimated at `estimate` (none by default).
func _place_again(
	world: World,
	economy: AiEconomy,
	faction: String,
	player: int,
	estimate: Vector2i = Vector2i(AiMemory.NONE, AiMemory.NONE)
) -> void:
	var type: int = AiRig.type_of(world, REFINERY[faction])
	var queue: int = player * World.TABS + World.Tab.STRUCTURES
	world.queue_type[queue * world.queue_slots] = type
	world.queue_count[queue] = 1
	world.queue_progress[queue] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK
	var memory: AiMemory = AiMemory.create(Rig.def_of(faction))
	memory.base_x = estimate.x
	memory.base_y = estimate.y
	for _think: int in 12:
		memory.commands_left = 99
		var out: Array[Command] = []
		economy.run(
			PlayerView.of(world, player), memory, DetRandom.create(1, DetRandom.STREAM_AI_BASE), out
		)
		for command: Command in out:
			if command.type == Command.Type.PLACE:
				return
