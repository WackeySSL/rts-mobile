extends GdUnitTestSuite
## `UnitDef.art_type_id` (plan row P714): a type may wear another type's approved art. Night Crew's
## holding building (`mission_facet_post`) wears the Facet Crew Hall (`renew_barracks`): the atlas
## bakes the Crew Hall's sheet for it and `WorldSort.sheet` hands that sheet out for the post. A
## type without the field wears its own. The field is view only: no World array and no change to
## `defs_hash`.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const SCENARIO: String = "res://data/scenarios/mission_c1m2.tres"
const POST: String = "res://data/missions/units/mission_facet_post.tres"


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()


func test_the_post_wears_the_crew_hall_and_other_types_their_own() -> void:
	var scenario: ScenarioDef = load(SCENARIO) as ScenarioDef
	var ids: Dictionary[StringName, bool] = WorldSort.art_ids(scenario)
	assert_bool(ids.has(&"renew_barracks")).is_true()
	assert_bool(ids.has(&"mission_facet_post")).is_false()
	assert_dict(WorldSort.art_aliases(scenario)).is_equal(
		{&"mission_facet_post": &"renew_barracks"}
	)
	(
		assert_str(
			String(WorldSort.art_id_of(load("res://data/units/rifle_squad.tres") as UnitDef))
		)
		. is_equal("rifle_squad")
	)
	var sort: WorldSort = auto_free(WorldSort.new())
	add_child(sort)
	sort.bake(scenario)
	var hall: IsoSheetDef = sort.sheet(&"renew_barracks")
	assert_object(hall).is_not_null()
	assert_object(sort.sheet(&"mission_facet_post")).is_same(hall)
	assert_object(sort.sheet(&"rifle_squad")).is_not_null()
	assert_str(String(sort.sheet(&"rifle_squad").art_id)).is_equal("rifle_squad")


func test_the_field_is_view_only() -> void:
	for table: StringName in World.TYPE_ARRAYS:
		assert_bool(String(table).contains("art")).override_failure_message(table).is_false()
	var scenario: ScenarioDef = load(SCENARIO) as ScenarioDef
	var plain: ScenarioDef = scenario.duplicate(true) as ScenarioDef
	for spawn: SpawnDef in plain.spawns:
		if spawn.unit.type_id == &"mission_facet_post":
			spawn.unit = spawn.unit.duplicate() as UnitDef
			spawn.unit.art_type_id = &""
	var first: World = World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
	var second: World = World.from_scenario(plain, DetRandom.create(1, DetRandom.STREAM_SIM))
	assert_int(WorldHash.defs_hash(second)).is_equal(WorldHash.defs_hash(first))
	assert_str(String((load(POST) as UnitDef).art_type_id)).is_equal("renew_barracks")
