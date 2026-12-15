extends GdUnitTestSuite
## The HQ vehicles' data (plan row P859, ADR 0063 section 1, Michael's answers 1, 2 B and 7): the
## Spudder and the Hubcar carry the table's starting values, end their faction's roster, deploy to
## their faction's Headquarters, need their faction's radar and may be owned one at a time. Values
## for the balance run live only in the two files; this pins that the files hold the ADR's table.

const UNITS: String = "res://data/units/%s.tres"
const FACTIONS: String = "res://data/factions/%s.tres"
## id -> [display name, faction, hp, armour, move class, speed, radius, selection radius,
## formation spacing, sight, cost, build ticks, requires, deploys to, deploy ticks, owned max].
const TABLE: Dictionary[String, Array] = {
	"fossil_hq_vehicle":
	[
		"Spudder",
		"fossil",
		1500,
		2,
		2,
		47,
		500,
		750,
		1600,
		6000,
		2500,
		600,
		"fossil_radar",
		"headquarters",
		45,
		1
	],
	"renew_hq_vehicle":
	[
		"Hubcar",
		"renew",
		1100,
		2,
		1,
		67,
		450,
		700,
		1500,
		7000,
		2500,
		600,
		"renew_radar",
		"renew_hq",
		36,
		1
	],
}


func test_each_file_holds_the_adr_table() -> void:
	for id: String in TABLE:
		var unit: UnitDef = load(UNITS % id) as UnitDef
		assert_object(unit).override_failure_message(id).is_not_null()
		var row: Array = TABLE[id]
		assert_str(String(unit.type_id)).is_equal(id)
		assert_str(unit.display_name).override_failure_message(id).is_equal(row[0])
		assert_str(String(unit.faction)).is_equal(row[1])
		var got: Array = [
			unit.max_hp,
			unit.armour,
			unit.move_class,
			unit.speed,
			unit.radius,
			unit.selection_radius,
			unit.formation_spacing,
			unit.sight_range,
			unit.cost,
			unit.build_ticks,
		]
		assert_array(got).override_failure_message(id).is_equal(row.slice(2, 12))
		assert_str(String(unit.requires.type_id)).is_equal(row[12])
		assert_object(unit.deploys_to).override_failure_message(id).is_not_null()
		assert_str(String(unit.deploys_to.type_id)).is_equal(row[13])
		assert_int(unit.deploy_ticks).is_equal(row[14])
		assert_int(unit.owned_max).is_equal(row[15])
		assert_int(unit.tab).is_equal(World.Tab.VEHICLES)
		assert_object(unit.weapon).override_failure_message(id).is_null()  # Unarmed.


## The HQ vehicle was the roster's last entry (P859); P266 appended the transport and the drone
## squad after it (so a cross match keeps the second faction's types in their order), so it is the
## third from last.
func test_each_is_the_third_from_last_of_its_factions_roster() -> void:
	for id: String in TABLE:
		var faction: FactionDef = load(FACTIONS % TABLE[id][1]) as FactionDef
		assert_str(String(faction.roster[faction.roster.size() - 3].type_id)).is_equal(id)


func test_no_other_roster_type_deploys_or_has_an_owned_max() -> void:
	for faction_id: String in ["fossil", "renew"]:
		var faction: FactionDef = load(FACTIONS % faction_id) as FactionDef
		for unit: UnitDef in faction.roster:
			var hq: bool = TABLE.has(String(unit.type_id))
			assert_bool(unit.deploys_to != null).override_failure_message(unit.type_id).is_equal(hq)
			assert_bool(unit.owned_max > 0).override_failure_message(unit.type_id).is_equal(hq)


func test_a_world_of_both_rosters_loads_the_type_tables() -> void:
	var scenario: ScenarioDef = load("res://data/scenarios/skirmish_kestrel_flats.tres")
	var world: World = World.from_scenario(scenario)
	for id: String in TABLE:
		var type: int = world.type_ids.find(StringName(id))
		assert_int(type).override_failure_message(id).is_greater_equal(0)
		var hq: int = world.type_deploys_to[type]
		assert_str(String(world.type_ids[hq])).is_equal(TABLE[id][13])
		assert_int(world.type_deploy_ticks[type]).is_equal(TABLE[id][14])
		assert_int(world.type_owned_max[type]).is_equal(1)
