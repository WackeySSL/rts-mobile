extends GdUnitTestSuite
## P812 (ADR 0061 section 3): the effective ore values at load. A mixed match (two harvest kinds)
## runs `ore_start`, `ore_cell_max` and the regrowth at `ore_mixed_percent` (200 %): 40, 40 and +2;
## a mirror or factionless match keeps the rules' 20, 20 and +1. Per field, a side's half gives what
## the whole field gave today. Fixed seed 42.

const RULES_PATH: String = "res://data/rules.tres"
const ARENA_RULES: Array[String] = [
	"res://data/rules.tres",
	"res://data/dev/arena/rules.tres",
	"res://data/dev/arena/arena_4b/rules.tres",
]
const TERRAIN_PATH: String = "res://data/terrain/standard.tres"
const FOSSIL_PATH: String = "res://data/factions/fossil.tres"
const RENEW_PATH: String = "res://data/factions/renew.tres"


func _world(factions: Array[FactionDef]) -> World:
	var map: MapDef = MapDef.new()
	var rows: Array[String] = []
	for line: int in 8:
		rows.append("....oooo...." if line == 3 or line == 4 else ".".repeat(12))
	map.rows = PackedStringArray(rows)
	map.terrain = load(TERRAIN_PATH) as TerrainSetDef
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = map
	scenario.player_count = 2
	scenario.rules = load(RULES_PATH) as RulesDef
	scenario.factions = factions
	return World.from_scenario(scenario, DetRandom.create(42, DetRandom.STREAM_SIM))


func _cross() -> World:
	return _world([null, load(FOSSIL_PATH) as FactionDef, load(RENEW_PATH) as FactionDef])


func _mirror(path: String) -> World:
	return _world([null, load(path) as FactionDef, load(path) as FactionDef])


func test_the_rules_data_carries_the_yield_and_every_product_is_exact() -> void:
	for path: String in ARENA_RULES:
		var rules: RulesDef = load(path) as RulesDef
		assert_int(rules.ore_mixed_percent).override_failure_message(path).is_equal(200)
		assert_int(rules.ore_regrow_units).override_failure_message(path).is_equal(1)
		for value: int in [rules.ore_start, rules.ore_cell_max, rules.ore_regrow_units]:
			(
				assert_int(value * rules.ore_mixed_percent % 100)
				. override_failure_message(path)
				. is_equal(0)
			)


func test_a_mixed_match_loads_the_effective_40_40_and_2() -> void:
	var world: World = _cross()
	assert_int(world.ore_mixed).is_equal(1)
	assert_int(world.ore_start).is_equal(40)
	assert_int(world.ore_cell_max).is_equal(40)
	assert_int(world.ore_regrow_units).is_equal(2)
	assert_int(world.ore_mixed_percent).is_equal(200)  # The rule itself stays as the data has it.
	for amount: int in world.ore_amount:
		assert_int(amount).is_equal(40)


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


## Per field of N cells a side may take N/2 cells of 40 units: the stock in credits equals today's
## N cells of 20, for each kind.
func test_a_sides_half_of_a_field_holds_todays_whole_field() -> void:
	var mixed: World = _cross()
	var today: World = _mirror(FOSSIL_PATH)
	var whole: int = 0
	for amount: int in today.ore_amount:
		whole += amount * today.credits_per_ore
	for kind: int in [World.HarvestKind.FOSSIL, World.HarvestKind.LITHIUM]:
		var own: int = 0
		for index: int in mixed.ore_cell.size():
			if mixed.ore_kind[index] == kind:
				own += mixed.ore_amount[index] * mixed.credits_per_ore
		assert_int(own).is_equal(whole)


func test_regrowth_is_plus_two_to_the_cap_in_a_mixed_match_and_plus_one_in_a_mirror() -> void:
	var mixed: World = _cross()
	var mirror: World = _mirror(FOSSIL_PATH)
	for world: World in [mixed, mirror]:
		world.ore_amount[0] = 10
		world.ore_amount[1] = world.ore_cell_max - 1
		world.ore_amount[2] = world.ore_cell_max
	Sim.step(mixed, [] as Array[Command])  # Tick 0 is a regrowth tick.
	Sim.step(mirror, [] as Array[Command])
	assert_array([mixed.ore_amount[0], mixed.ore_amount[1], mixed.ore_amount[2]]).is_equal(
		[12, 40, 40]
	)
	assert_array([mirror.ore_amount[0], mirror.ore_amount[1], mirror.ore_amount[2]]).is_equal(
		[11, 20, 20]
	)
	# Nothing grows between the periods; the next regrowth tick adds again.
	for _tick: int in mixed.ore_regrow_ticks - 1:
		Sim.step(mixed, [] as Array[Command])
	assert_int(mixed.ore_amount[0]).is_equal(12)
	Sim.step(mixed, [] as Array[Command])
	assert_int(mixed.ore_amount[0]).is_equal(14)


## The mirror's world is the world of today: the effective values are the rules' own, so the
## hashed rule ints of a mirror World are the file's.
func test_a_mirror_world_hashes_the_rules_own_values() -> void:
	var rules: RulesDef = load(RULES_PATH) as RulesDef
	var mirror: World = _mirror(FOSSIL_PATH)
	assert_int(mirror.ore_start).is_equal(rules.ore_start)
	assert_int(mirror.ore_cell_max).is_equal(rules.ore_cell_max)
	assert_int(mirror.ore_regrow_units).is_equal(rules.ore_regrow_units)
