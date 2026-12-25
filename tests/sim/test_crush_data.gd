extends GdUnitTestSuite
## Tread contact data (ADR 0070, row CRUSH3): who runs over whom in the shipped data, the grid that
## covers every contact, and the frozen arenas, where the rule stays off.

const UNITS_DIR: String = "res://data/units"
const ARENA_DIR: String = "res://data/dev/arena"
## The cell side of the separation grid (World.gd), the bound of the grid-cover inequality.
const CELL: int = 1000
const CRUSH_DAMAGE: Dictionary[String, int] = {
	"light_tank": 20,
	"heavy_tank": 20,
	"renew_scout": 20,
	"renew_tank": 20,
	"harvester": 10,
	"renew_tanker": 10,
}
## In alphabetical order.
const CRUSHABLE: Array[String] = [
	"fossil_patchers",
	"renew_menders",
	"renew_rifle",
	"renew_rocket",
	"rifle_squad",
	"rocket_squad",
]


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


## The crushers are the four tanks and, at half their value, the two harvesters; the victims are the
## six foot types; nothing else in `data/units/` names a crush field (plan section 5).
func test_the_shipped_crushers_and_victims_are_the_named_types() -> void:
	var damages: Dictionary[String, int] = {}
	var victims: Array[String] = []
	for def: UnitDef in _shipped_units():
		if def.crush_damage != 0:
			damages[String(def.type_id)] = def.crush_damage
			assert_int(def.move_class).is_equal(World.MoveClass.TRACKED)
			assert_bool(def.low_flying).is_false()
			assert_bool(def.crushable).is_false()
		if def.crushable:
			victims.append(String(def.type_id))
			assert_int(def.move_class).is_equal(World.MoveClass.FOOT)
			assert_int(def.armour).is_equal(World.Armour.INFANTRY)
	assert_dict(damages).is_equal(CRUSH_DAMAGE)
	victims.sort()
	assert_array(victims).is_equal(CRUSHABLE)


## Every foot type can be run over: a new one must be named here or left out on purpose.
func test_no_foot_type_is_forgotten() -> void:
	for def: UnitDef in _shipped_units():
		if def.move_class == World.MoveClass.FOOT and def.speed > 0:
			assert_bool(def.crushable).override_failure_message(String(def.type_id)).is_true()


## Every crusher's full step is a driving one.
func test_the_shipped_rules_let_every_crusher_crush_at_full_speed() -> void:
	var rules: RulesDef = _rules()
	assert_int(rules.crush_min_step_milli).is_equal(50)
	assert_int(rules.crush_scan).is_equal(16)
	for def: UnitDef in _shipped_units():
		if def.crush_damage > 0:
			assert_int(def.speed).is_greater(rules.crush_min_step_milli)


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
