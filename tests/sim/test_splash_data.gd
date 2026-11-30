extends GdUnitTestSuite
## The data rules of the artillery splash (ECO1s2, ADR 0064 sections 2, 3 and 12): `splash_percent`
## is a rule int in 0..100 that ships at 0, and a weapon with a `blast_milli` above 0 is a mine
## weapon or a gun that fires shells (`projectile_speed` above 0), is at most `BLAST_MAX` and is the
## gun of exactly one unit type. The checks are `splash_problems`, run on crafted defs (both sides
## of each boundary) and on every shipped file. No shipped gun has a blast yet (ECO1s3 sets them).

const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const UNITS_DIR: String = "res://data/units"
## The smaller shipped rupture radius (`data/units/fossil_strike.tres`).
const BLAST_MAX: int = 3000


func test_splash_percent_is_a_rule_int_in_0_to_100_and_ships_at_zero() -> void:
	assert_int(RulesDef.new().splash_percent).is_equal(0)
	var rules: RulesDef = load("res://data/rules.tres")
	assert_int(rules.splash_percent).is_equal(0)
	assert_bool(rules.splash_percent >= 0 and rules.splash_percent <= 100).is_true()
	assert_bool(World.RULE_SCALARS.has(&"splash_percent")).is_true()
	assert_bool(World.UNHASHED_SCALARS.has(&"splash_percent")).is_true()


func test_splash_percent_moves_the_defs_hash() -> void:
	var first: World = _world(0)
	var second: World = _world(50)
	assert_int(second.splash_percent).is_equal(50)
	assert_bool(first.defs_hash() == second.defs_hash()).is_false()


func test_a_blast_on_a_hitscan_gun_is_refused() -> void:
	var gun: UnitDef = _gun(1000, 0)
	assert_array(splash_problems([gun])).is_equal(["gun: a blast on a hitscan weapon"])
	gun.weapon.projectile_speed = 300
	assert_array(splash_problems([gun])).is_empty()


func test_the_blast_is_at_most_3000() -> void:
	assert_array(splash_problems([_gun(BLAST_MAX, 300)])).is_empty()
	assert_array(splash_problems([_gun(BLAST_MAX + 1, 300)])).is_equal(["gun: a blast above 3000"])


func test_a_splash_gun_is_the_weapon_of_exactly_one_unit_type() -> void:
	var first: UnitDef = _gun(1000, 300)
	var second: UnitDef = _gun(1000, 300)
	second.type_id = &"other"
	second.weapon = first.weapon
	assert_array(splash_problems([first, second])).is_equal(["lob: the weapon of 2 unit types"])
	second.weapon = _gun(0, 300).weapon
	assert_array(splash_problems([first, second])).is_empty()


func test_a_mine_weapon_may_have_a_blast_with_no_speed() -> void:
	var layer: UnitDef = _gun(0, 0)
	layer.weapon = null
	layer.mine_weapon = _gun(1000, 0).weapon
	assert_array(splash_problems([layer])).is_empty()


func test_every_shipped_weapon_with_a_blast_keeps_the_splash_rules() -> void:
	var units: Array[UnitDef] = []
	for path: String in FileScan.list_files(UNITS_DIR, ".tres"):
		units.append(load(path))
	assert_int(units.size()).is_greater(10)
	assert_array(splash_problems(units)).is_empty()
	# ECO1s2 ships the rule dormant: no shipped gun has a blast.
	for unit: UnitDef in units:
		if unit.weapon != null:
			assert_int(unit.weapon.blast_milli).override_failure_message(unit.type_id).is_equal(0)


## The problems of the blasts in `units`, as strings: a gun (not a mine weapon) with a blast needs
## a projectile speed, stays within BLAST_MAX and belongs to one unit type only.
func splash_problems(units: Array[UnitDef]) -> Array[String]:
	var problems: Array[String] = []
	var mines: Array[WeaponDef] = []
	var users: Dictionary[WeaponDef, int] = {}
	for unit: UnitDef in units:
		if unit.mine_weapon != null:
			mines.append(unit.mine_weapon)
		if unit.weapon != null:
			users[unit.weapon] = users.get(unit.weapon, 0) + 1
	for unit: UnitDef in units:
		var weapon: WeaponDef = unit.weapon
		if weapon == null or weapon.blast_milli <= 0 or mines.has(weapon):
			continue
		if weapon.projectile_speed <= 0:
			problems.append("%s: a blast on a hitscan weapon" % unit.type_id)
		if weapon.blast_milli > BLAST_MAX:
			problems.append("%s: a blast above %d" % [unit.type_id, BLAST_MAX])
		var shared: String = "%s: the weapon of %d unit types" % [weapon.id, users[weapon]]
		if users[weapon] != 1 and not problems.has(shared):
			problems.append(shared)
	return problems


func _gun(blast: int, speed: int) -> UnitDef:
	var weapon: WeaponDef = WeaponDef.new()
	weapon.id = &"lob"
	weapon.blast_milli = blast
	weapon.projectile_speed = speed
	var unit: UnitDef = UnitDef.new()
	unit.type_id = &"gun"
	unit.weapon = weapon
	return unit


func _world(share: int) -> World:
	var rules: RulesDef = RulesDef.new()
	rules.splash_percent = share
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(8, 8)
	scenario.rules = rules
	return World.from_scenario(scenario)
