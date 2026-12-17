extends GdUnitTestSuite
## Tread contact data (ADR 0070, row CRUSH1): the rule is dormant in the shipped data, and the grid
## still covers every contact once the data turns it on (CRUSH3).

const UNITS_DIR: String = "res://data/units"
const ARENA_DIR: String = "res://data/dev/arena"
## The cell side of the separation grid (World.gd), the bound of the grid-cover inequality.
const CELL: int = 1000


func _rules() -> RulesDef:
	return load("res://data/rules.tres") as RulesDef


func _shipped_units() -> Array[UnitDef]:
	var found: Array[UnitDef] = []
	for file: String in DirAccess.get_files_at(UNITS_DIR):
		if file.ends_with(".tres"):
			var def: UnitDef = load("%s/%s" % [UNITS_DIR, file]) as UnitDef
			if def != null:
				found.append(def)
	return found


func test_every_shipped_unit_is_dormant() -> void:
	var units: Array[UnitDef] = _shipped_units()
	assert_int(units.size()).is_greater(10)
	for def: UnitDef in units:
		assert_int(def.crush_damage).override_failure_message(str(def.type_id)).is_equal(0)
		assert_bool(def.crushable).override_failure_message(str(def.type_id)).is_false()


func test_the_shipped_rules_are_dormant() -> void:
	var rules: RulesDef = _rules()
	assert_int(rules.crush_min_step_milli).is_equal(0)
	assert_int(rules.crush_scan).is_equal(0)


func test_the_grid_cover_holds_for_the_shipped_radii_speeds_and_rules() -> void:
	var rules: RulesDef = _rules()
	var crusher_radius: int = 0
	var victim_radius: int = 0
	var victim_speed: int = 0
	for def: UnitDef in _shipped_units():
		if def.move_class == World.MoveClass.TRACKED and not def.low_flying:
			crusher_radius = maxi(crusher_radius, def.radius)
		if def.move_class == World.MoveClass.FOOT:
			victim_radius = maxi(victim_radius, def.radius)
			victim_speed = maxi(victim_speed, def.speed)
	assert_int(crusher_radius).is_greater(0)
	assert_int(victim_radius).is_greater(0)
	var total: int = crusher_radius + victim_radius + victim_speed + rules.separation_push_max
	assert_int(total).is_less_equal(CELL)


func test_no_crush_key_is_named_in_the_frozen_arena_data() -> void:
	var seen: int = 0
	var pending: Array[String] = [ARENA_DIR]
	while not pending.is_empty():
		var dir: String = pending.pop_back()
		for sub: String in DirAccess.get_directories_at(dir):
			pending.append("%s/%s" % [dir, sub])
		for file: String in DirAccess.get_files_at(dir):
			if not file.ends_with(".tres"):
				continue
			seen += 1
			var text: String = FileAccess.get_file_as_string("%s/%s" % [dir, file])
			assert_bool(text.contains("crush_")).override_failure_message(file).is_false()
			assert_bool(text.contains("crushable")).override_failure_message(file).is_false()
	assert_int(seen).is_greater(5)
