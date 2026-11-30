extends GdUnitTestSuite
## The data rule of ADR 0060 section 2 (plan row P792): `rules.tres` holds `exit_wait_ticks` 4 and
## `exit_max_ticks` 30, no shipped building has a door depth yet (P796 turns them on), and no
## producer and unit pair needs more drive-out steps than `exit_max_ticks`: `ceil(depth / speed)`
## for every unit of the producer's tab and faction.

const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const WAIT: int = 4


## The data rule: no producer and unit pair may need more drive-out steps than `exit_max_ticks`.
func _deep_pairs(
	buildings: Array[BuildingDef], units: Array[UnitDef], max_ticks: int
) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	for building: BuildingDef in buildings:
		if building.door_depth_milli <= 0:
			continue
		for unit: UnitDef in units:
			if unit.speed <= 0 or unit is BuildingDef or unit.tab != building.produces:
				continue
			if unit.faction != &"" and building.faction != unit.faction:
				continue
			var steps: int = (building.door_depth_milli + unit.speed - 1) / unit.speed
			if steps > max_ticks:
				problems.append("%s / %s needs %d steps" % [building.type_id, unit.type_id, steps])
	return problems


func test_the_data_test_refuses_a_door_too_deep_for_a_unit() -> void:
	var yard: BuildingDef = BuildingDef.new()
	yard.type_id = &"yard"
	yard.produces = World.Tab.VEHICLES
	var slow: UnitDef = UnitDef.new()
	slow.type_id = &"slow"
	slow.speed = 73
	slow.tab = World.Tab.VEHICLES
	var buildings: Array[BuildingDef] = [yard]
	var units: Array[UnitDef] = [slow]
	yard.door_depth_milli = 2190  # 73 x 30: exactly the bound.
	assert_array(Array(_deep_pairs(buildings, units, 30))).is_empty()
	yard.door_depth_milli = 2191  # 31 steps.
	assert_array(Array(_deep_pairs(buildings, units, 30))).is_equal(["yard / slow needs 31 steps"])
	yard.door_depth_milli = 1140  # The Heavy Yard's: 16 steps for the slowest vehicle.
	assert_array(Array(_deep_pairs(buildings, units, 30))).is_empty()
	slow.tab = World.Tab.INFANTRY  # Another tab: no pair.
	yard.door_depth_milli = 99999
	assert_array(Array(_deep_pairs(buildings, units, 30))).is_empty()


func test_every_shipped_producer_and_unit_pair_fits_the_exit_bound() -> void:
	var buildings: Array[BuildingDef] = []
	var units: Array[UnitDef] = []
	for path: String in FileScan.list_files("res://data/units", ".tres"):
		var def: UnitDef = load(path) as UnitDef
		if def is BuildingDef:
			buildings.append(def as BuildingDef)
		else:
			units.append(def)
	var rules: RulesDef = load("res://data/rules.tres") as RulesDef
	assert_int(rules.exit_wait_ticks).is_equal(WAIT)
	assert_int(rules.exit_max_ticks).is_equal(30)
	assert_array(Array(_deep_pairs(buildings, units, rules.exit_max_ticks))).is_empty()
	for building: BuildingDef in buildings:
		assert_int(building.door_depth_milli).is_equal(0)  # P796 turns the depths on.
