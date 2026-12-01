extends GdUnitTestSuite
## A CLAIMED member counts alive only while its re-inserted row lives (plan row P724b, ADR 0056
## section 8). 16 x 16 open grass: player 1 with a barracks (id 1) and rifles 2 and 3; player 2
## with a barracks (id 4) and a light tank (id 5); a neutral harvester (id 6) in the neutral group
## `rig` at tile (8, 8), claimed by rifle 2 on the first check. Objectives: a long SURVIVE, the
## CLAIM, a BONUS KEEP_GROUP on `rig` and a BONUS REACH_AREA of `rig` into `garage` (tiles 12..13 x
## 2..3); a GROUP_LOST trigger on `rig` sets flag 1. Ids are never reused within a match (World), so
## a removed row's id maps to no row and a claimed member cannot count by a stale id.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const HARVESTER: String = "res://data/units/harvester.tres"
const RIG_ID: int = 6
const CLAIM: int = 1
const KEEP: int = 2
const REACH: int = 3


func _scenario() -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(16, 16)
	scenario.rules = load(Rig.RULES) as RulesDef
	scenario.player_count = 2
	scenario.spawns = [
		Rig.spawn(1, Rig.BARRACKS, 1, Vector2i(1, 12), &""),
		Rig.spawn(1, Rig.RIFLE, 2, Vector2i(2, 5), &""),
		Rig.spawn(2, Rig.BARRACKS, 1, Vector2i(12, 12), &""),
		Rig.spawn(2, Rig.TANK, 1, Vector2i(14, 8), &""),
		Rig.spawn(0, HARVESTER, 1, Vector2i(8, 8), &"rig"),
	]
	var mission: MissionRulesDef = MissionRulesDef.new()
	mission.check_period_ticks = 3
	mission.areas = [Rig.area(&"garage", Vector2i(12, 2), Vector2i(2, 2))]
	mission.groups = [Rig.group(&"rig", 0, 0)]
	var survive: MissionObjectiveDef = Rig.objective(&"last", MissionObjectiveDef.Kind.SURVIVE)
	survive.ticks = 9999
	var take: MissionObjectiveDef = Rig.objective(&"take", MissionObjectiveDef.Kind.CLAIM)
	take.group = &"rig"
	take.reach = 1500
	take.ticks = 3
	take.count = 1
	var keep: MissionObjectiveDef = Rig.objective(&"keep", MissionObjectiveDef.Kind.KEEP_GROUP)
	keep.role = MissionObjectiveDef.Role.BONUS
	keep.group = &"rig"
	keep.count = 1
	var drive: MissionObjectiveDef = Rig.objective(&"drive", MissionObjectiveDef.Kind.REACH_AREA)
	drive.role = MissionObjectiveDef.Role.BONUS
	drive.group = &"rig"
	drive.area = &"garage"
	drive.count = 1
	mission.objectives = [survive, take, keep, drive]
	var lost: MissionTriggerDef = MissionTriggerDef.new()
	lost.id = &"lost"
	lost.condition = MissionTriggerDef.Condition.GROUP_LOST
	lost.group = &"rig"
	var flag: MissionActionDef = MissionActionDef.new()
	flag.kind = MissionActionDef.Kind.SET_FLAG
	flag.index = 1
	flag.value = 1
	lost.actions = [flag]
	mission.triggers = [lost]
	scenario.mission = mission
	return scenario


## The world stepped once: the rig is claimed by player 1 and back as its row.
func _claimed() -> World:
	var scenario: ScenarioDef = _scenario()
	assert_array(MissionRules.problems(scenario)).is_empty()
	var world: World = World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))
	_place(world, 2, Vector2i(9500, 8500))
	_place(world, 3, Vector2i(1500, 1500))
	_place(world, 5, Vector2i(14500, 14500))
	Sim.step(world, [])
	assert_int(world.owner[world.index_of(RIG_ID)]).is_equal(1)
	assert_int(world.mission_member_state[0]).is_equal(MissionGroupDef.MemberState.CLAIMED)
	return world


func _place(world: World, id: int, at: Vector2i) -> void:
	var row: int = world.index_of(id)
	world.pos_x[row] = at.x
	world.pos_y[row] = at.y


## A claimed member is alive while its row lives; it counts for REACH_AREA by group in the area.
func test_a_claimed_member_counts_by_its_row() -> void:
	var world: World = _claimed()
	assert_int(Mission.alive_members(world, 0, -1)).is_equal(1)
	assert_int(Mission.alive_members(world, 0, 0)).is_equal(0)
	_place(world, RIG_ID, Vector2i(12500, 2500))
	assert_int(Mission.alive_members(world, 0, 0)).is_equal(1)
	Mission.check(world)
	assert_int(world.mission_obj_state[REACH]).is_equal(MissionObjectiveDef.State.DONE)
	assert_int(world.mission_obj_state[KEEP]).is_equal(MissionObjectiveDef.State.ACTIVE)


## The claimed rig dies: it no longer counts (hp 0, and after its row is removed its id maps to no
## row), KEEP_GROUP fails, GROUP_LOST fires; CLAIM still counts the claim.
func test_a_claimed_member_that_dies_is_lost() -> void:
	var world: World = _claimed()
	world.hp[world.index_of(RIG_ID)] = 0
	assert_int(Mission.alive_members(world, 0, -1)).is_equal(0)
	world.remove_dead()
	assert_int(world.index_of(RIG_ID)).is_less(0)
	assert_int(Mission.alive_members(world, 0, -1)).is_equal(0)
	Mission.check(world)
	assert_int(world.mission_obj_state[KEEP]).is_equal(MissionObjectiveDef.State.FAILED)
	assert_int(world.mission_flags[1]).is_equal(1)
	assert_int(world.mission_obj_state[CLAIM]).is_equal(MissionObjectiveDef.State.DONE)
	assert_int(world.mission_obj_progress[CLAIM]).is_equal(1)


## A later row never takes the dead rig's id: ids only grow, so a stale id never maps to a new row.
func test_a_later_row_never_takes_a_claimed_members_id() -> void:
	var world: World = _claimed()
	world.hp[world.index_of(RIG_ID)] = 0
	world.remove_dead()
	var made: int = world.add_unit(1, world.type_index[world.index_of(2)], 8500, 8500)
	assert_int(made).is_greater(RIG_ID)
	assert_int(Mission.alive_members(world, 0, -1)).is_equal(0)


## UNSEEN's and GROUP_SEEN's `seen` reads a claimed member's row: the watcher's fog over it.
func test_a_claimed_member_is_seen_by_its_row() -> void:
	var world: World = _claimed()
	var fog: FogGrid = world.fog
	fog.visible.fill(0)
	assert_bool(Mission.seen(world, 0, 2)).is_false()
	fog.visible[fog.cells + 8 * fog.cols + 8] = 1  # Player 2's block, the rig's cell.
	assert_bool(Mission.seen(world, 0, 2)).is_true()
	world.hp[world.index_of(RIG_ID)] = 0
	assert_bool(Mission.seen(world, 0, 2)).is_false()
