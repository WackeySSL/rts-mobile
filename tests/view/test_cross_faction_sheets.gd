extends GdUnitTestSuite
## A mission's neutral vehicle of the other faction (B35): `IsoAtlas` bakes a player's own faction
## and the neutral sheets, and a neutral owner draws with player 1's art (`WorldSort.slot_of`), so
## an Ironward-art vehicle that stands neutral in a Facet mission (or that the seat CLAIMs) had no
## frames and was not drawn. `WorldSort.cross_players` names, per art id a mission's neutral spawn
## wears, its faction's grey art (B36; player 0 without the sheets) and the seat, and the bake
## takes that sheet for them too. A skirmish has no
## mission, so it bakes as before (its page pins are `test_page_classes.gd`'s).

const SKIRMISH: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const FACET: String = "res://data/factions/renew.tres"
const IRONWARD: String = "res://data/factions/fossil.tres"
const NEUTRAL_RIG: String = "res://data/units/light_tank.tres"  ## Ironward art (fossil).
const FACET_HQ: String = "res://data/units/renew_hq.tres"


func after_test() -> void:
	WorldSort.bake_through = Callable()


func test_a_facet_missions_neutral_ironward_vehicle_bakes_for_its_grey_art_and_the_seat() -> void:
	for seat: int in [1, 2]:
		var scenario: ScenarioDef = _facet_mission(seat)
		var cross: Dictionary[StringName, PackedInt32Array] = WorldSort.cross_players(
			scenario, 2, IsoAtlas.load_sheets()
		)
		# Ironward's grey art after the two owners (B36), and the seat, who claims it.
		var want: PackedInt32Array = PackedInt32Array([2, seat - 1])
		assert_dict(cross).is_equal({&"light_tank": want})
		var atlas: IsoAtlas = _sort().bake(scenario)
		var sheet: IsoSheetDef = _sheet(&"light_tank")
		assert_str(String(sheet.faction)).is_equal("fossil")
		for player: int in want:
			for dir: int in sheet.directions(&"hull"):
				(
					assert_int(atlas.base(&"light_tank", &"hull", dir, player))
					. override_failure_message("seat %d, player %d, d%02d" % [seat, player, dir])
					. is_not_equal(-1)
				)


func test_a_trigger_spawn_is_neutral_by_its_groups_owner_as_the_sim_reads_it() -> void:
	var scenario: ScenarioDef = _facet_mission(1)
	var spawned: SpawnDef = scenario.spawns.pop_back()  # The rig, now spawned by a trigger.
	spawned.owner = 2  # Not read for a trigger's spawn (`MissionActions._spawn`): the group's is.
	var group: MissionGroupDef = MissionGroupDef.new()
	group.id = &"rigs"
	group.owner = 0
	scenario.mission.groups.assign([group])
	var action: MissionActionDef = MissionActionDef.new()
	action.group = &"rigs"
	action.spawns.assign([spawned])
	var trigger: MissionTriggerDef = MissionTriggerDef.new()
	trigger.actions.assign([action])
	scenario.mission.triggers.assign([trigger])
	assert_dict(WorldSort.cross_players(scenario, 2)).contains_keys([&"light_tank"])
	spawned.owner = 0
	group.owner = 2  # The enemy's group: its faction's sheets cover it, no grey art.
	assert_dict(WorldSort.cross_players(scenario, 2)).is_empty()
	assert_array(WorldSort.neutral_factions(scenario, IsoAtlas.load_sheets())).is_empty()


func test_a_skirmish_has_no_cross_bake_and_its_key_says_so() -> void:
	var scenario: ScenarioDef = load(SKIRMISH) as ScenarioDef
	assert_dict(WorldSort.cross_players(scenario, 2)).is_empty()
	var sort: WorldSort = _sort()
	sort.bake(scenario)
	var none: Dictionary[StringName, PackedInt32Array] = {}
	assert_str(sort._cache_key()).contains("|cross %s|" % [none])
	var mission: WorldSort = _sort()
	var facet: ScenarioDef = _facet_mission(1)
	mission.bake(facet)
	var cross: Dictionary[StringName, PackedInt32Array] = WorldSort.cross_players(
		facet, 2, IsoAtlas.load_sheets()
	)
	assert_str(mission._cache_key()).contains("|cross %s|" % [cross])
	assert_str(mission._cache_key()).is_not_equal(sort._cache_key())


# --- Helpers ---


## A Facet mission (Facet player 1, Ironward player 2) whose seat is `seat`, with a neutral
## Ironward-art light tank, last in its spawns.
func _facet_mission(seat: int) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(16, 16)
	scenario.local_player = seat
	scenario.factions.assign([null, load(FACET) as FactionDef, load(IRONWARD) as FactionDef])
	scenario.mission = MissionRulesDef.new()
	scenario.spawns.assign(
		[_spawn(1, FACET_HQ, Vector2i(3, 3)), _spawn(0, NEUTRAL_RIG, Vector2i(8, 8))]
	)
	return scenario


func _spawn(owner: int, path: String, tile: Vector2i) -> SpawnDef:
	var spawn: SpawnDef = SpawnDef.new()
	spawn.owner = owner
	spawn.unit = load(path) as UnitDef
	spawn.count = 1
	spawn.origin_tile = tile
	return spawn


func _sort() -> WorldSort:
	var sort: WorldSort = auto_free(WorldSort.new())
	add_child(sort)
	return sort


func _sheet(id: StringName) -> IsoSheetDef:
	for sheet: IsoSheetDef in IsoAtlas.load_sheets():
		if sheet.art_id == id:
			return sheet
	return null
