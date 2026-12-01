extends GdUnitTestSuite
## P811 (ADR 0061 sections 1, 2 and 10): the harvest kind of a unit type and of every ore cell,
## derived at load with no behaviour. A cross match (two kinds among the listed factions'
## harvesters) gets the block chequer `(col / S + row / S) % 2` on the map's own grid (even FOSSIL,
## odd LITHIUM; `S` = the rule `ore_square_cells`, 2, integer division); a mirror match gives
## every cell the shared kind, and a scenario that lists no faction gives every cell FOSSIL, both
## with `ore_mixed` 0. The kinds are in no hash.

const RULES_PATH: String = "res://data/rules.tres"
const FOSSIL_PATH: String = "res://data/factions/fossil.tres"
const RENEW_PATH: String = "res://data/factions/renew.tres"
const MAP_DIR: String = "res://data/maps/"
const SCENARIO_DIR: String = "res://data/scenarios/"
## The maps a player sees, and the sorted sizes of their fields (8-connected ore cells): ADR 0061's
## table, measured on `main`. Every field has a side of 4, so the block chequer splits each exactly.
const FIELD_SIZES: Dictionary[String, Array] = {
	"kestrel_flats": [12, 12, 12, 12, 16, 16],
	"curlew_crags": [8, 8, 12, 12, 12, 12, 12, 12],
	"heron_fords": [12, 12, 12, 12, 16, 16],
	"tutorial_basics": [12, 12],
	"tutorial_drills": [12, 12],
}
const SKIRMISH_MAPS: Array[String] = ["kestrel_flats", "curlew_crags", "heron_fords"]
const SKIRMISH_SCENARIOS: Array[String] = [
	"skirmish_kestrel_flats",
	"skirmish_kestrel_flats_mirrored",
	"skirmish_curlew_crags",
	"skirmish_curlew_crags_mirrored",
	"skirmish_heron_fords",
	"skirmish_heron_fords_mirrored",
	"tutorial_basics",
]
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(-1, -1),
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(-1, 0),
	Vector2i(1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
	Vector2i(1, 1),
]


func _faction(path: String) -> FactionDef:
	return load(path) as FactionDef


## A scenario on `map_name` with `factions` listed by player (entry 0 unused) and no spawns.
func _scenario(map_name: String, factions: Array[FactionDef]) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = load("%s%s.tres" % [MAP_DIR, map_name]) as MapDef
	scenario.rules = load(RULES_PATH) as RulesDef
	scenario.player_count = 2
	scenario.factions = factions
	return scenario


func _cross(map_name: String) -> World:
	var factions: Array[FactionDef] = [null, _faction(FOSSIL_PATH), _faction(RENEW_PATH)]
	return World.from_scenario(_scenario(map_name, factions))


func _stock(world: World) -> Dictionary[int, int]:
	var kinds: Dictionary[int, int] = {}
	for kind: int in world.ore_kind:
		kinds[kind] = kinds.get(kind, 0) + 1
	return kinds


## The fields of a World as lists of `ore_cell` indexes: 8-connected components of the ore cells.
func _fields(world: World) -> Array[PackedInt32Array]:
	var index_of: Dictionary[int, int] = {}
	for index: int in world.ore_cell.size():
		index_of[world.ore_cell[index]] = index
	var seen: Dictionary[int, bool] = {}
	var fields: Array[PackedInt32Array] = []
	for first: int in world.ore_cell.size():
		if seen.has(first):
			continue
		var field: PackedInt32Array = PackedInt32Array()
		var open: Array[int] = [first]
		seen[first] = true
		while not open.is_empty():
			var index: int = open.pop_back()
			field.append(index)
			var cell: int = world.ore_cell[index]
			var col: int = cell % world.map_cols
			var row: int = cell / world.map_cols
			for step: Vector2i in NEIGHBOURS:
				var next: int = (row + step.y) * world.map_cols + col + step.x
				if index_of.has(next) and not seen.has(index_of[next]):
					seen[index_of[next]] = true
					open.append(index_of[next])
		fields.append(field)
	return fields


# --- Data ----------------------------------------------------------------------------------------


func test_only_facets_tanker_takes_lithium_and_every_kind_is_in_range() -> void:
	var lithium: Array[String] = []
	var dir: DirAccess = DirAccess.open("res://data/units")
	for file: String in dir.get_files():
		if file.ends_with(".tres"):
			var unit: UnitDef = load("res://data/units/%s" % file) as UnitDef
			assert_int(unit.harvest_kind).override_failure_message(file).is_between(0, 1)
			if unit.harvest_kind == World.HarvestKind.LITHIUM:
				lithium.append(String(unit.type_id))
	assert_array(lithium).is_equal(["renew_tanker"])
	assert_int((load("res://data/units/harvester.tres") as UnitDef).harvest_kind).is_equal(0)
	for path: String in ["harvester", "renew_tanker"]:
		var arena: UnitDef = load("res://data/dev/arena/units/%s.tres" % path) as UnitDef
		var shipped: UnitDef = load("res://data/units/%s.tres" % path) as UnitDef
		assert_int(arena.harvest_kind).override_failure_message(path).is_equal(shipped.harvest_kind)


func test_type_harvest_kind_follows_the_unit_data_and_pads_to_zero() -> void:
	var world: World = _cross("kestrel_flats")
	assert_int(world.type_harvest_kind.size()).is_equal(world.type_ids.size())
	for type: int in world.type_ids.size():
		var expected: int = 1 if world.type_ids[type] == &"renew_tanker" else 0
		(
			assert_int(world.type_harvest_kind[type])
			. override_failure_message(String(world.type_ids[type]))
			. is_equal(expected)
		)
	var plain: World = World.new()
	plain.type_ids.append(&"lone")
	plain.prepare()
	assert_array(plain.type_harvest_kind).is_equal([0])


# --- The block chequer ---------------------------------------------------------------------------


## The kind grid of the `w` x `h` box whose top-left cell is `origin`, rows joined by "/": "O" for
## FOSSIL (oil), "L" for LITHIUM (salt brine), "." for a cell that is not ore.
func _grid(world: World, origin: Vector2i, w: int, h: int) -> String:
	var kind_at: Dictionary[int, int] = {}
	for index: int in world.ore_cell.size():
		kind_at[world.ore_cell[index]] = world.ore_kind[index]
	var rows: PackedStringArray = PackedStringArray()
	for row: int in range(origin.y, origin.y + h):
		var line: String = ""
		for col: int in range(origin.x, origin.x + w):
			var cell: int = row * world.map_cols + col
			if not kind_at.has(cell):
				line += "."
			else:
				line += "O" if kind_at[cell] == World.HarvestKind.FOSSIL else "L"
		rows.append(line)
	return "/".join(rows)


func _with_squares(map_name: String, square: int) -> World:
	var rules: RulesDef = (load(RULES_PATH) as RulesDef).duplicate() as RulesDef
	rules.ore_square_cells = square
	var factions: Array[FactionDef] = [null, _faction(FOSSIL_PATH), _faction(RENEW_PATH)]
	var scenario: ScenarioDef = _scenario(map_name, factions)
	scenario.rules = rules
	return World.from_scenario(scenario)


@warning_ignore("integer_division")
func test_a_cross_match_gives_every_cell_the_parity_of_its_square() -> void:
	var world: World = _cross("kestrel_flats")
	assert_int(world.ore_square_cells).is_equal(2)
	assert_int(world.ore_mixed).is_equal(1)
	assert_int(world.ore_kind.size()).is_equal(world.ore_cell.size())
	for index: int in world.ore_cell.size():
		var cell: int = world.ore_cell[index]
		var parity: int = (cell % world.map_cols / 2 + cell / world.map_cols / 2) % 2
		assert_int(world.ore_kind[index]).override_failure_message(str(cell)).is_equal(parity)


## Literal pins (ADR 0061 section 2), read off the real map data, not recomputed. The squares are
## anchored to the map's corner, not to the field: a field at an even start column holds two whole
## squares and two half squares, and one at an odd column the mirror image.
func test_the_literal_grids_of_two_known_fields_match_the_adr() -> void:
	var kestrel: World = _cross("kestrel_flats")
	assert_str(_grid(kestrel, Vector2i(16, 4), 4, 3)).is_equal("OOLL/OOLL/LLOO")
	var curlew: World = _cross("curlew_crags")
	assert_str(_grid(curlew, Vector2i(11, 2), 4, 3)).is_equal("OLLO/OLLO/LOOL")


func test_every_field_of_every_shipped_map_splits_in_exact_halves() -> void:
	for map_name: String in FIELD_SIZES:
		var world: World = _cross(map_name)
		var sizes: Array[int] = []
		for field: PackedInt32Array in _fields(world):
			var fossil: int = 0
			for index: int in field:
				fossil += 1 if world.ore_kind[index] == World.HarvestKind.FOSSIL else 0
			sizes.append(field.size())
			assert_int(fossil * 2).override_failure_message(map_name).is_equal(field.size())
		sizes.sort()
		assert_array(sizes).override_failure_message(map_name).is_equal(FIELD_SIZES[map_name])
		var kinds: Dictionary[int, int] = _stock(world)
		assert_int(kinds[0]).override_failure_message(map_name).is_equal(kinds[1])


func test_the_real_scenarios_derive_the_same_halves() -> void:
	for name: String in SKIRMISH_SCENARIOS:
		var world: World = World.from_scenario(load("%s%s.tres" % [SCENARIO_DIR, name]))
		assert_int(world.ore_mixed).override_failure_message(name).is_equal(1)
		var kinds: Dictionary[int, int] = _stock(world)
		assert_int(kinds[0]).override_failure_message(name).is_greater(0)
		assert_int(kinds[0]).override_failure_message(name).is_equal(kinds[1])


## S = 1 is the old single-cell chequer `(col + row) % 2`.
func test_one_cell_squares_give_the_single_cell_chequer() -> void:
	var world: World = _with_squares("kestrel_flats", 1)
	assert_int(world.ore_square_cells).is_equal(1)
	for index: int in world.ore_cell.size():
		var cell: int = world.ore_cell[index]
		var parity: int = (cell % world.map_cols + cell / world.map_cols) % 2
		assert_int(world.ore_kind[index]).override_failure_message(str(cell)).is_equal(parity)


## The square size comes from the rules data: another value gives another pattern, and the value is
## in `defs_hash`. The shipped and both dev-arena rules files say 2.
func test_the_square_size_is_read_from_the_rules_data() -> void:
	var base: World = _cross("kestrel_flats")
	for square: int in [1, 3, 4]:
		var world: World = _with_squares("kestrel_flats", square)
		assert_int(world.ore_square_cells).is_equal(square)
		assert_array(world.ore_kind).override_failure_message(str(square)).is_not_equal(
			base.ore_kind
		)
		assert_int(world.defs_hash()).override_failure_message(str(square)).is_not_equal(
			base.defs_hash()
		)
	assert_bool(World.RULE_SCALARS.has(&"ore_square_cells")).is_true()
	for path: String in [RULES_PATH, "res://data/dev/arena/rules.tres"]:
		assert_int((load(path) as RulesDef).ore_square_cells).is_equal(2)
	var arena_4b: RulesDef = load("res://data/dev/arena/arena_4b/rules.tres") as RulesDef
	assert_int(arena_4b.ore_square_cells).is_equal(2)


## A half turn maps (c, r) to (W-1-c, H-1-r) and a transpose to (r, c). A map whose sides are
## multiples of S with W/S + H/S even keeps each cell's kind under the half turn; the expression is
## symmetric in col and row, so the transpose keeps it on any size. 0 flips on every fixed map.
@warning_ignore("integer_division")
func test_the_chequer_is_invariant_under_both_symmetries_of_every_map() -> void:
	for map_name: String in FIELD_SIZES:
		var world: World = _cross(map_name)
		var square: int = world.ore_square_cells
		assert_int(world.map_cols % square).is_equal(0)
		assert_int(world.map_rows % square).is_equal(0)
		assert_int((world.map_cols / square + world.map_rows / square) % 2).is_equal(0)
		var kind_at: Dictionary[int, int] = {}
		for index: int in world.ore_cell.size():
			kind_at[world.ore_cell[index]] = world.ore_kind[index]
		var pairs: int = 0
		var flips: int = 0
		for cell: int in kind_at:
			var col: int = cell % world.map_cols
			var row: int = cell / world.map_cols
			var half_turn: int = (
				(world.map_rows - 1 - row) * world.map_cols + world.map_cols - 1 - col
			)
			if kind_at.has(half_turn):
				pairs += 1
				flips += 1 if kind_at[half_turn] != kind_at[cell] else 0
			if world.map_cols == world.map_rows:
				var flipped: int = col * world.map_cols + row
				if kind_at.has(flipped):
					pairs += 1
					flips += 1 if kind_at[flipped] != kind_at[cell] else 0
		assert_int(flips).override_failure_message(map_name).is_equal(0)
		# The skirmish maps are mirrored for two seats, so the pairs exist; a tutorial map is not.
		if SKIRMISH_MAPS.has(map_name):
			assert_int(pairs).override_failure_message(map_name).is_greater(0)


## The seats are not read: swapping the listed factions (the `*_mirrored` scenarios) leaves every
## cell's kind as it was.
func test_a_seat_swap_leaves_every_cell_kind_unchanged() -> void:
	for map_name: String in ["kestrel_flats", "curlew_crags", "heron_fords"]:
		var factions: Array[FactionDef] = [null, _faction(RENEW_PATH), _faction(FOSSIL_PATH)]
		var swapped: World = World.from_scenario(_scenario(map_name, factions))
		var straight: World = _cross(map_name)
		assert_array(swapped.ore_kind).override_failure_message(map_name).is_equal(
			straight.ore_kind
		)
		assert_int(swapped.ore_mixed).is_equal(1)


# --- Mirror and factionless ----------------------------------------------------------------------


func test_a_fossil_mirror_gives_every_cell_fossil_and_ore_mixed_zero() -> void:
	var factions: Array[FactionDef] = [null, _faction(FOSSIL_PATH), _faction(FOSSIL_PATH)]
	var world: World = World.from_scenario(_scenario("kestrel_flats", factions))
	assert_int(world.ore_mixed).is_equal(0)
	assert_int(world.ore_kind.size()).is_equal(world.ore_cell.size())
	assert_int(world.ore_cell.size()).is_greater(0)
	assert_dict(_stock(world)).is_equal({World.HarvestKind.FOSSIL: world.ore_cell.size()})


func test_a_renew_mirror_gives_every_cell_lithium_and_ore_mixed_zero() -> void:
	var factions: Array[FactionDef] = [null, _faction(RENEW_PATH), _faction(RENEW_PATH)]
	var world: World = World.from_scenario(_scenario("curlew_crags", factions))
	assert_int(world.ore_mixed).is_equal(0)
	assert_dict(_stock(world)).is_equal({World.HarvestKind.LITHIUM: world.ore_cell.size()})


func test_the_shipped_mirror_scenarios_are_not_mixed() -> void:
	for name: String in ["skirmish_heron_fords_fossil_mirror", "skirmish_heron_fords_renew_mirror"]:
		var world: World = World.from_scenario(load("%s%s.tres" % [SCENARIO_DIR, name]))
		var kind: int = World.HarvestKind.LITHIUM if name.contains("renew") else 0
		assert_int(world.ore_mixed).override_failure_message(name).is_equal(0)
		assert_dict(_stock(world)).override_failure_message(name).is_equal(
			{kind: world.ore_cell.size()}
		)


## No faction listed (most unit-test Worlds): every cell FOSSIL and ore_mixed 0, whatever harvester
## a spawn brings, so the sim behaves exactly as before.
func test_a_scenario_with_no_faction_is_fossil_and_unmixed_whatever_it_spawns() -> void:
	var scenario: ScenarioDef = _scenario("kestrel_flats", [] as Array[FactionDef])
	var spawn: SpawnDef = SpawnDef.new()
	spawn.owner = 1
	spawn.unit = load("res://data/units/renew_tanker.tres") as UnitDef
	spawn.count = 1
	spawn.origin_tile = Vector2i(10, 10)
	scenario.spawns.append(spawn)
	var world: World = World.from_scenario(scenario)
	assert_int(world.ore_mixed).is_equal(0)
	assert_dict(_stock(world)).is_equal({World.HarvestKind.FOSSIL: world.ore_cell.size()})
	assert_array(world.type_harvest_kind).is_equal([1])


func test_listed_factions_without_a_harvester_or_with_a_null_entry_stay_fossil() -> void:
	var bare: FactionDef = FactionDef.new()
	bare.id = &"bare"
	bare.roster = [load("res://data/units/light_tank.tres") as UnitDef]
	var lists: Array[Array] = [
		[null, bare, bare], [null, null, null], [null, null, _faction(FOSSIL_PATH)]
	]
	for list: Array in lists:
		var factions: Array[FactionDef] = []
		factions.assign(list)
		var world: World = World.from_scenario(_scenario("kestrel_flats", factions))
		assert_int(world.ore_mixed).is_equal(0)
		assert_dict(_stock(world)).is_equal({0: world.ore_cell.size()})
	# One side with a Facet harvester beside a side without any harvester is one kind, not two.
	var one: Array[FactionDef] = [null, bare, _faction(RENEW_PATH)]
	var world: World = World.from_scenario(_scenario("kestrel_flats", one))
	assert_int(world.ore_mixed).is_equal(0)
	assert_dict(_stock(world)).is_equal({1: world.ore_cell.size()})


func test_a_world_with_no_map_has_no_ore_kinds() -> void:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.factions = [null, _faction(FOSSIL_PATH), _faction(RENEW_PATH)] as Array[FactionDef]
	var world: World = World.from_scenario(scenario)
	assert_int(world.ore_cell.size()).is_equal(0)
	assert_int(world.ore_kind.size()).is_equal(0)
	assert_int(world.ore_mixed).is_equal(1)


# --- Not in the hash -----------------------------------------------------------------------------


func _run(scenario_path: String, ticks: int) -> World:
	var world: World = World.from_scenario(load(scenario_path))
	var none: Array[Command] = []
	for _tick: int in ticks:
		Sim.step(world, none)
	return world


func test_two_runs_give_the_same_hash_and_the_same_kinds() -> void:
	var path: String = "%sskirmish_kestrel_flats.tres" % SCENARIO_DIR
	var first: World = _run(path, 150)
	var second: World = _run(path, 150)
	assert_int(first.state_hash()).is_equal(second.state_hash())
	assert_int(first.defs_hash()).is_equal(second.defs_hash())
	assert_array(first.ore_kind).is_equal(second.ore_kind)
	assert_int(first.ore_mixed).is_equal(second.ore_mixed)


func test_scrambling_the_kinds_leaves_both_hashes_equal() -> void:
	var world: World = _run("%sskirmish_kestrel_flats.tres" % SCENARIO_DIR, 20)
	var state: int = world.state_hash()
	var defs: int = world.defs_hash()
	var parts: PackedInt64Array = world.hash_parts()
	for index: int in world.ore_kind.size():
		world.ore_kind[index] = 1 - world.ore_kind[index]
	world.ore_mixed = 1 - world.ore_mixed
	assert_int(world.state_hash()).is_equal(state)
	assert_int(world.defs_hash()).is_equal(defs)
	assert_array(world.hash_parts()).is_equal(parts)
	assert_bool(World.DERIVED_ARRAYS.has(&"ore_kind")).is_true()
	assert_bool(World.UNHASHED_SCALARS.has(&"ore_mixed")).is_true()
	for list: Array in [World.HASHED_SCALARS, World.ROW_ARRAYS, World.MAP_ARRAYS, World.ORE_ARRAYS]:
		assert_bool(list.has(&"ore_kind") or list.has(&"ore_mixed")).is_false()


## The type tables are in `defs_hash`, so a changed `harvest_kind` is the one thing that moves it;
## the state hash does not read the table.
func test_defs_hash_moves_through_the_type_kind_alone() -> void:
	var world: World = _cross("kestrel_flats")
	var state: int = world.state_hash()
	var defs: int = world.defs_hash()
	assert_bool(World.TYPE_ARRAYS.has(&"type_harvest_kind")).is_true()
	var tanker: int = world.type_ids.find(&"renew_tanker")
	world.type_harvest_kind[tanker] = World.HarvestKind.FOSSIL
	assert_int(world.defs_hash()).is_not_equal(defs)
	assert_int(world.state_hash()).is_equal(state)


# --- The copies ----------------------------------------------------------------------------------


func test_the_snapshot_and_the_player_view_carry_the_kinds() -> void:
	var world: World = _cross("kestrel_flats")
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.capture(world, null)
	assert_array(snapshot.ore_kind).is_equal(world.ore_kind)
	assert_int(snapshot.ore_mixed).is_equal(1)
	assert_int(snapshot.ore_cell_max).is_equal(world.ore_cell_max)
	# The effective cap of a mixed match (P812, ADR 0061 section 5): the rule's 20 at 200 percent.
	assert_int(snapshot.ore_cell_max).is_equal(40)
	assert_array(snapshot.type_harvest_kind).is_equal(world.type_harvest_kind)
	var view: PlayerView = PlayerView.of(world, 1)
	assert_array(view.ore_kind).is_equal(world.ore_kind)
	assert_int(view.ore_mixed).is_equal(1)
	assert_array(view.type_harvest_kind).is_equal(world.type_harvest_kind)
	# Copies: a later change of the World does not reach either.
	world.ore_kind[0] = 1 - world.ore_kind[0]
	assert_int(snapshot.ore_kind[0]).is_not_equal(world.ore_kind[0])
	assert_int(view.ore_kind[0]).is_not_equal(world.ore_kind[0])
