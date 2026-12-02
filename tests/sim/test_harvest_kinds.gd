extends GdUnitTestSuite
## P812 and P825 (ADR 0061 sections 3, 4 and 10, as amended 2026-12-01): a harvester takes only
## the ore cells of its own kind in a mixed match, in SEEK, the auto-resume, HARVEST and a rescan,
## so it never takes the other side's field; with `ore_mixed` 0 (a mirror, a
## factionless or a hand-built World) the kinds are ignored and `ore_kind` is never read. Two runs
## hash alike, and a seat swap gives the mirrored totals. Fixed seed 42.

const RULES_PATH: String = "res://data/rules.tres"
const TERRAIN_PATH: String = "res://data/terrain/standard.tres"
const FOSSIL_PATH: String = "res://data/factions/fossil.tres"
const RENEW_PATH: String = "res://data/factions/renew.tres"
const FOSSIL: int = World.HarvestKind.FOSSIL
const LITHIUM: int = World.HarvestKind.LITHIUM


## A 2-player World of the map `rows` with `factions` listed by player (entry 0 unused) and, per
## player, one row of the unit in `anchors` (`[unit id, tile]`: the anchor that gives each field its
## kind).
func _world(
	rows: Array[String],
	factions: Array[FactionDef],
	anchors: Array = [["light_tank", Vector2i(1, 1)], ["light_tank", Vector2i(18, 1)]]
) -> World:
	var map: MapDef = MapDef.new()
	map.rows = PackedStringArray(rows)
	map.terrain = load(TERRAIN_PATH) as TerrainSetDef
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = map
	scenario.player_count = 2
	scenario.rules = load(RULES_PATH) as RulesDef
	scenario.factions = factions
	for player: int in anchors.size():
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = player + 1
		spawn.unit = load("res://data/units/%s.tres" % anchors[player][0]) as UnitDef
		spawn.count = 1
		spawn.origin_tile = anchors[player][1]
		scenario.spawns.append(spawn)
	return World.from_scenario(scenario, DetRandom.create(42, DetRandom.STREAM_SIM))


func _cross_factions() -> Array[FactionDef]:
	return [null, load(FOSSIL_PATH) as FactionDef, load(RENEW_PATH) as FactionDef]


func _fossil_mirror() -> Array[FactionDef]:
	return [null, load(FOSSIL_PATH) as FactionDef, load(FOSSIL_PATH) as FactionDef]


## A 20 x 8 map with two 4 x 2 fields at lines 3 and 4: columns 2 to 5 (nearer player 1's anchor,
## FOSSIL in a cross match) and 14 to 17 (nearer player 2's, LITHIUM), eight tiles apart.
func _field_rows() -> Array[String]:
	var rows: Array[String] = []
	for line: int in 8:
		rows.append("..oooo........oooo.." if line == 3 or line == 4 else ".".repeat(20))
	return rows


func _type(world: World, id: String) -> int:
	return world.type_ids.find(StringName(id))


## A harvester of `kind` (0 harvester, 1 renew_tanker) for `owner` at the milli point.
func _add(world: World, owner: int, kind: int, x: int, y: int) -> int:
	var id: int = world.add_unit(
		owner, _type(world, "renew_tanker" if kind == 1 else "harvester"), x, y
	)
	world.harvest_mode[world.index_of(id)] = World.HarvestMode.SEEK
	return id


func _kind_of_slot(world: World, id: int) -> int:
	return world.ore_kind[world.harvest_slot[world.index_of(id)]]


func _step(world: World, ticks: int) -> void:
	for _tick: int in ticks:
		Sim.step(world, [] as Array[Command])


func test_seek_takes_the_nearest_cell_of_the_harvesters_own_kind() -> void:
	var world: World = _world(_field_rows(), _cross_factions())
	assert_int(world.ore_mixed).is_equal(1)
	# Both stand at the FOSSIL field's edge: the tanker must go on to the other field.
	var fossil: int = _add(world, 1, FOSSIL, 6900, 3900)
	var lithium: int = _add(world, 2, LITHIUM, 6900, 3900)
	_step(world, world.harvest_retry_ticks + 1)
	assert_int(world.harvest_slot[world.index_of(fossil)]).is_greater_equal(0)
	assert_int(_kind_of_slot(world, fossil)).is_equal(FOSSIL)
	assert_int(_kind_of_slot(world, lithium)).is_equal(LITHIUM)


func test_without_the_kind_test_the_same_setup_would_pick_a_wrong_cell() -> void:
	# The pin that the setup above exercises the filter: the unfiltered nearest cell to (6900, 3900)
	# is on the FOSSIL field, the wrong one for the tanker.
	var world: World = _world(_field_rows(), _cross_factions())
	var any: int = Harvest._scan(world, 6900, 3900, -1, -1)
	assert_int(world.ore_kind[any]).is_equal(FOSSIL)
	var own: int = Harvest._scan(world, 6900, 3900, -1, -1, 1 - world.ore_kind[any])
	assert_int(own).is_not_equal(any)
	assert_int(world.ore_kind[own]).is_not_equal(world.ore_kind[any])


func test_a_rescan_skips_the_old_cell_and_stays_in_kind() -> void:
	var world: World = _world(_field_rows(), _cross_factions())
	var tanker: int = _add(world, 2, LITHIUM, 15500, 3500)
	_step(world, world.harvest_retry_ticks + 1)
	var first: int = world.harvest_slot[world.index_of(tanker)]
	world.ore_amount[first] = 0  # The cell ran dry: the loop replaces it.
	_step(world, 12)
	var second: int = world.harvest_slot[world.index_of(tanker)]
	assert_int(second).is_not_equal(first)
	assert_int(world.ore_kind[second]).is_equal(LITHIUM)


func test_the_auto_resume_takes_a_cell_of_the_kind() -> void:
	var world: World = _world(_field_rows(), _cross_factions())
	var fossil: int = _add(world, 1, FOSSIL, 9500, 3500)
	var row: int = world.index_of(fossil)
	world.harvest_mode[row] = World.HarvestMode.IDLE
	world.harvest_slot[row] = -1
	Harvest._resume(world, row)
	assert_int(world.harvest_mode[row]).is_equal(World.HarvestMode.SEEK)
	assert_int(world.ore_kind[world.harvest_slot[row]]).is_equal(FOSSIL)


func test_harvest_gives_each_harvester_a_cell_of_its_kind_with_one_scan_per_kind() -> void:
	var world: World = _world(_field_rows(), _cross_factions())
	var cells: int = world.ore_cell.size()
	# One command may name only the player's own units, so both kinds need one owner: a hand-set
	# row type stands in for a mixed group (a player with both harvesters).
	var a: int = _add(world, 1, FOSSIL, 1500, 1500)
	var b: int = _add(world, 1, FOSSIL, 1600, 1500)
	var c: int = _add(world, 1, LITHIUM, 1700, 1500)
	var before: int = world.stats[World.Stat.ORE_SCANNED]
	var command: Command = Command.harvest(1, PackedInt32Array([a, b, c]), 5500, 3500)
	assert_bool(Harvest.apply_harvest(world, command)).is_true()
	assert_int(world.stats[World.Stat.ORE_SCANNED] - before).is_equal(2 * cells)
	assert_int(_kind_of_slot(world, a)).is_equal(FOSSIL)
	assert_int(_kind_of_slot(world, b)).is_equal(FOSSIL)
	assert_int(_kind_of_slot(world, c)).is_equal(LITHIUM)
	assert_int(world.harvest_slot[world.index_of(a)]).is_equal(
		world.harvest_slot[world.index_of(b)]
	)


func test_harvest_drops_a_harvester_with_no_cell_of_its_kind_and_a_command_with_none() -> void:
	var world: World = _world(_field_rows(), _cross_factions())
	for index: int in world.ore_cell.size():  # Empty every LITHIUM cell.
		if world.ore_kind[index] == LITHIUM:
			world.ore_amount[index] = 0
	var fossil: int = _add(world, 1, FOSSIL, 1500, 1500)
	var lithium: int = _add(world, 1, LITHIUM, 1600, 1500)
	var both: Command = Command.harvest(1, PackedInt32Array([fossil, lithium]), 5500, 3500)
	assert_bool(Harvest.apply_harvest(world, both)).is_true()
	assert_int(world.harvest_slot[world.index_of(fossil)]).is_greater_equal(0)
	assert_int(world.harvest_slot[world.index_of(lithium)]).is_equal(-1)  # Untouched.
	var only: Command = Command.harvest(1, PackedInt32Array([lithium]), 5500, 3500)
	assert_bool(Harvest.apply_harvest(world, only)).is_false()


func test_a_mirror_match_ignores_the_kinds_and_scans_once() -> void:
	var world: World = _world(_field_rows(), _fossil_mirror())
	assert_int(world.ore_mixed).is_equal(0)
	var a: int = _add(world, 1, FOSSIL, 5900, 3900)
	var before: int = world.stats[World.Stat.ORE_SCANNED]
	var command: Command = Command.harvest(1, PackedInt32Array([a]), 5900, 3900)
	assert_bool(Harvest.apply_harvest(world, command)).is_true()
	assert_int(world.stats[World.Stat.ORE_SCANNED] - before).is_equal(world.ore_cell.size())
	# The nearest cell whatever its parity: (5, 3) and (6, 3) are 1 tile from the point's corner;
	# the scan with no filter and the HARVEST agree.
	assert_int(world.harvest_slot[world.index_of(a)]).is_equal(
		Harvest._scan(world, 5900, 3900, -1, world.harvest_pick_milli)
	)


func test_a_mirror_match_lets_a_lithium_harvester_take_any_cell() -> void:
	var world: World = _world(_field_rows(), _fossil_mirror())
	world.type_harvest_kind[_type(world, "harvester")] = LITHIUM  # Never matched: ignored.
	var tanker: int = _add(world, 1, FOSSIL, 5900, 3900)
	_step(world, world.harvest_retry_ticks + 1)
	assert_int(world.harvest_slot[world.index_of(tanker)]).is_greater_equal(0)


## A World with no scenario has no `ore_kind` and `ore_mixed` 0: no scan may read the kinds.
func test_a_hand_built_world_never_reads_ore_kind() -> void:
	var world: World = World.new()
	world.prepare()
	world.map_cols = 6
	world.map_rows = 4
	world.map_w = 6000
	world.map_h = 4000
	world.ore_cell = PackedInt32Array([8, 9, 10])
	world.ore_amount = PackedInt32Array([5, 5, 5])
	assert_int(world.ore_mixed).is_equal(0)
	assert_int(world.ore_kind.size()).is_equal(0)
	for kind: int in [-1, 0, 1]:
		assert_int(Harvest._scan(world, 2500, 1500, -1, -1, kind)).is_equal(0)
	world.type_harvest_kind = PackedInt32Array([1])
	world.type_index.append(0)
	assert_int(Harvest._kind_of(world, 0)).is_equal(-1)


## A World whose `ore_cell` is set with an empty `ore_kind` (a hand-built or older one) harvests
## normally: the kinds are never read while `ore_mixed` is 0.
func test_a_world_with_ore_cells_and_no_ore_kind_harvests_normally() -> void:
	var world: World = _world(_field_rows(), _fossil_mirror())
	world.ore_kind = PackedByteArray()
	assert_int(world.ore_mixed).is_equal(0)
	var tanker: int = _add(world, 1, FOSSIL, 3500, 2500)
	_step(world, world.harvest_retry_ticks + 40)
	var row: int = world.index_of(tanker)
	assert_int(world.harvest_slot[row]).is_greater_equal(0)
	assert_int(world.cargo[row]).is_greater(0)


## ADR 0061 section 5: the snapshot carries the effective cap (20 in both since P825's 100 %).
func test_the_snapshot_carries_the_effective_ore_cell_max() -> void:
	for case: Array in [[_cross_factions(), 1], [_fossil_mirror(), 0]]:
		var world: World = _world(_field_rows(), case[0])
		var snap: MatchSnapshot = MatchSnapshot.new()
		snap.capture(world, null)
		assert_int(snap.ore_cell_max).is_equal(20)
		assert_int(snap.ore_mixed).is_equal(case[1])


func _hash_after(factions: Array[FactionDef], ticks: int) -> int:
	var world: World = _world(_field_rows(), factions)
	_add(world, 1, FOSSIL, 3500, 3500)
	_add(world, 2, LITHIUM, 15500, 3500)
	_step(world, ticks)
	return world.state_hash()


func test_two_runs_give_the_same_hash() -> void:
	assert_int(_hash_after(_cross_factions(), 300)).is_equal(_hash_after(_cross_factions(), 300))


## A 16 x 16 map with the field of the seat at lines 9 and 10 and its half turn at lines 5 and 6.
func _swap_rows() -> Array[String]:
	var rows: Array[String] = []
	for line: int in 16:
		if line == 9 or line == 10:
			rows.append("...oooo.........")
		elif line == 5 or line == 6:
			rows.append(".........oooo...")
		else:
			rows.append(".".repeat(16))
	return rows


## Seat 1 plays `kind_one` with a refinery at (1, 12) and a harvester beside it; seat 2 plays the
## other kind at the half turn of both. Returns what each seat harvested over `ticks`.
func _seat_totals(first: String, second: String, ticks: int) -> Array[int]:
	var factions: Array[FactionDef] = [null, load(first) as FactionDef, load(second) as FactionDef]
	# The refineries are the scenario's spawns, so they are the anchors: (12, 1) is the half turn of
	# a 3 x 3 footprint at (1, 12).
	var anchors: Array = [
		["refinery" if first == FOSSIL_PATH else "renew_refinery", Vector2i(1, 12)],
		["refinery" if second == FOSSIL_PATH else "renew_refinery", Vector2i(12, 1)],
	]
	var world: World = _world(_swap_rows(), factions, anchors)
	_add(world, 1, 1 if first == RENEW_PATH else 0, 2500, 11500)
	_add(world, 2, 1 if second == RENEW_PATH else 0, 13500, 4500)
	_step(world, ticks)
	return [world.stat_harvested[1], world.stat_harvested[2]]


func test_a_seat_swap_gives_the_mirrored_totals() -> void:
	# 1200 ticks: at 900 a Brine Runner's unload lands one unit apart by seat even in a renew mirror
	# (`ore_mixed` 0, so not a kind effect); at 1200 both seats of every pairing are level.
	var plain: Array[int] = _seat_totals(FOSSIL_PATH, RENEW_PATH, 1200)
	var swapped: Array[int] = _seat_totals(RENEW_PATH, FOSSIL_PATH, 1200)
	assert_int(plain[0]).is_greater(0)  # The pin is real: both seats earn.
	assert_int(plain[1]).is_greater(0)
	assert_int(swapped[0]).is_equal(plain[1])
	assert_int(swapped[1]).is_equal(plain[0])
