extends GdUnitTestSuite
## P812 and P825 (ADR 0061 section 3, as amended 2026-12-01): the effective ore values at load. A
## mixed match (two harvest kinds) runs `ore_start`, `ore_cell_max` and the regrowth at
## `ore_mixed_percent`, 100 % since fields are whole: 20, 20 and +1, as a mirror or factionless
## match does. A side mines its own fields whole, so per seat the stock of its own fields equals
## what it could mine before from every field nearer it (N/2 cells of 40 then, N cells of 20 now).
## The percent stays the data lever. Fixed seed 42.

const RULES_PATH: String = "res://data/rules.tres"
const ARENA_RULES: Array[String] = [
	"res://data/rules.tres",
	"res://data/dev/arena/rules.tres",
	"res://data/dev/arena/arena_4b/rules.tres",
]
const TERRAIN_PATH: String = "res://data/terrain/standard.tres"
const FOSSIL_PATH: String = "res://data/factions/fossil.tres"
const RENEW_PATH: String = "res://data/factions/renew.tres"
## Two fields of four cells, one near each player's tank, eight empty tiles apart.
const ROWS: Array[String] = [
	"..............",
	"..............",
	"..............",
	".oo........oo.",
	".oo........oo.",
	"..............",
	"..............",
	"..............",
]


## A World on the two-field map with `factions` and one light tank per listed player, player 1's at
## the left field and player 2's at the right (the anchors). `percent` overrides the yield rule.
func _world(factions: Array[FactionDef], percent: int = -1) -> World:
	var map: MapDef = MapDef.new()
	map.rows = PackedStringArray(ROWS)
	map.terrain = load(TERRAIN_PATH) as TerrainSetDef
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = map
	scenario.player_count = 2
	var rules: RulesDef = load(RULES_PATH) as RulesDef
	if percent >= 0:
		rules = rules.duplicate() as RulesDef
		rules.ore_mixed_percent = percent
	scenario.rules = rules
	scenario.factions = factions
	for player: int in [1, 2]:
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = player
		spawn.unit = load("res://data/units/light_tank.tres") as UnitDef
		spawn.count = 1
		spawn.origin_tile = Vector2i(1 if player == 1 else 12, 1)
		scenario.spawns.append(spawn)
	return World.from_scenario(scenario, DetRandom.create(42, DetRandom.STREAM_SIM))


func _cross(percent: int = -1) -> World:
	var factions: Array[FactionDef] = [
		null, load(FOSSIL_PATH) as FactionDef, load(RENEW_PATH) as FactionDef
	]
	return _world(factions, percent)


func _mirror(path: String) -> World:
	return _world([null, load(path) as FactionDef, load(path) as FactionDef])


func test_the_rules_data_carries_the_yield_and_every_product_is_exact() -> void:
	for path: String in ARENA_RULES:
		var rules: RulesDef = load(path) as RulesDef
		assert_int(rules.ore_mixed_percent).override_failure_message(path).is_equal(100)
		assert_int(rules.ore_regrow_units).override_failure_message(path).is_equal(1)
		for value: int in [rules.ore_start, rules.ore_cell_max, rules.ore_regrow_units]:
			(
				assert_int(value * rules.ore_mixed_percent % 100)
				. override_failure_message(path)
				. is_equal(0)
			)


func test_a_mixed_match_loads_the_effective_20_20_and_1() -> void:
	var world: World = _cross()
	assert_int(world.ore_mixed).is_equal(1)
	assert_int(world.ore_start).is_equal(20)
	assert_int(world.ore_cell_max).is_equal(20)
	assert_int(world.ore_regrow_units).is_equal(1)
	assert_int(world.ore_mixed_percent).is_equal(100)
	for amount: int in world.ore_amount:
		assert_int(amount).is_equal(20)


func test_mirror_and_factionless_matches_keep_20_20_and_1() -> void:
	var worlds: Array[World] = [
		_mirror(FOSSIL_PATH), _mirror(RENEW_PATH), _world([] as Array[FactionDef])
	]
	for world: World in worlds:
		assert_int(world.ore_mixed).is_equal(0)
		assert_int(world.ore_start).is_equal(20)
		assert_int(world.ore_cell_max).is_equal(20)
		assert_int(world.ore_regrow_units).is_equal(1)
		for amount: int in world.ore_amount:
			assert_int(amount).is_equal(20)


## The percent is still the lever: a mixed match scales by it, a mirror does not.
func test_the_percent_still_scales_a_mixed_match() -> void:
	var world: World = _cross(200)
	assert_array([world.ore_start, world.ore_cell_max, world.ore_regrow_units]).is_equal(
		[40, 40, 2]
	)
	var mirror: World = _world(
		[null, load(FOSSIL_PATH), load(FOSSIL_PATH)] as Array[FactionDef], 200
	)
	assert_array([mirror.ore_start, mirror.ore_cell_max, mirror.ore_regrow_units]).is_equal(
		[20, 20, 1]
	)


## Each side owns the field nearer it, whole: its stock is the field's N cells of 20, which is what
## its half (N/2 cells of 40) of every field nearer it held before (ADR 0061 section 3).
func test_each_side_owns_the_field_nearer_it_whole() -> void:
	var world: World = _cross()
	var own: Dictionary[int, int] = {}
	for index: int in world.ore_cell.size():
		var kind: int = world.ore_kind[index]
		var left: bool = world.ore_cell[index] % world.map_cols < 7
		assert_int(kind).is_equal(World.HarvestKind.FOSSIL if left else World.HarvestKind.LITHIUM)
		own[kind] = own.get(kind, 0) + world.ore_amount[index] * world.credits_per_ore
	var before: int = 4 / 2 * 40 * world.credits_per_ore
	assert_dict(own).is_equal({World.HarvestKind.FOSSIL: before, World.HarvestKind.LITHIUM: before})


## Kestrel Flats with both seats: each kind's stock is 40 cells of 20 units, 20 000 credits, what a
## seat could mine before from the fields nearer it (20 cells' worth of 40 in each).
func test_kestrel_flats_gives_each_seat_twenty_thousand_credits() -> void:
	var world: World = World.from_scenario(
		load("res://data/scenarios/skirmish_kestrel_flats.tres") as ScenarioDef
	)
	var own: Dictionary[int, int] = {}
	for index: int in world.ore_cell.size():
		var kind: int = world.ore_kind[index]
		own[kind] = own.get(kind, 0) + world.ore_amount[index] * world.credits_per_ore
	assert_dict(own).is_equal({0: 20000, 1: 20000})


func test_regrowth_is_plus_one_to_the_cap_in_both() -> void:
	var mixed: World = _cross()
	var mirror: World = _mirror(FOSSIL_PATH)
	for world: World in [mixed, mirror]:
		world.ore_amount[0] = 10
		world.ore_amount[1] = world.ore_cell_max - 1
		world.ore_amount[2] = world.ore_cell_max
	Sim.step(mixed, [] as Array[Command])  # Tick 0 is a regrowth tick.
	Sim.step(mirror, [] as Array[Command])
	for world: World in [mixed, mirror]:
		assert_array([world.ore_amount[0], world.ore_amount[1], world.ore_amount[2]]).is_equal(
			[11, 20, 20]
		)
	# Nothing grows between the periods; the next regrowth tick adds again.
	for _tick: int in mixed.ore_regrow_ticks - 1:
		Sim.step(mixed, [] as Array[Command])
	assert_int(mixed.ore_amount[0]).is_equal(11)
	Sim.step(mixed, [] as Array[Command])
	assert_int(mixed.ore_amount[0]).is_equal(12)


## The mirror's world is the world of today: the effective values are the rules' own, so the
## hashed rule ints of a mirror World are the file's.
func test_a_mirror_world_hashes_the_rules_own_values() -> void:
	var rules: RulesDef = load(RULES_PATH) as RulesDef
	var mirror: World = _mirror(FOSSIL_PATH)
	assert_int(mirror.ore_start).is_equal(rules.ore_start)
	assert_int(mirror.ore_cell_max).is_equal(rules.ore_cell_max)
	assert_int(mirror.ore_regrow_units).is_equal(rules.ore_regrow_units)
