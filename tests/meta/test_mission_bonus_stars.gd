extends GdUnitTestSuite
## A won mission with a KEEP_GROUP or UNSEEN bonus held to the end earns the bonus star (plan row
## P892, ADR 0056 section 13): the sim's win closes the bonus DONE, so the end snapshot, the
## summary's `bonus_done` and `MissionDef.stars_for` agree. The world is the P701 rig (rifles 2 and
## 3 in `force`) with a SURVIVE 3 primary, won on tick 3's check; a lost rifle misses the star.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const Fixture: GDScript = preload("res://tests/meta/support/mission_fixture.gd")
const KIND: Dictionary = MissionObjectiveDef.Kind


func test_a_held_keep_group_bonus_gives_the_bonus_star() -> void:
	var summary: MatchSummary = _summary(_bonus(KIND.KEEP_GROUP), false)
	assert_str(summary.outcome).is_equal(MatchSummary.OUTCOME_WIN)
	assert_bool(summary.bonus_done).is_true()
	assert_int(Fixture.mission(2, 1, &"renew", 0).stars_for(summary)).is_equal(2)
	assert_int(Fixture.mission(2, 1, &"renew", 9000).stars_for(summary)).is_equal(3)


func test_a_held_unseen_bonus_gives_the_bonus_star() -> void:
	var summary: MatchSummary = _summary(_bonus(KIND.UNSEEN), false)
	assert_bool(summary.bonus_done).is_true()
	assert_int(Fixture.mission(2, 5, &"renew", 0).stars_for(summary)).is_equal(2)
	assert_int(Fixture.mission(2, 5, &"renew", 9000).stars_for(summary)).is_equal(3)


func test_a_lost_member_misses_the_bonus_star() -> void:
	var summary: MatchSummary = _summary(_bonus(KIND.KEEP_GROUP), true)
	assert_str(summary.outcome).is_equal(MatchSummary.OUTCOME_WIN)
	assert_bool(summary.bonus_done).is_false()
	assert_int(Fixture.mission(2, 1, &"renew", 9000).stars_for(summary)).is_equal(2)


func _bonus(kind: int) -> MissionObjectiveDef:
	var def: MissionObjectiveDef = Rig.objective(&"bonus", kind)
	def.role = MissionObjectiveDef.Role.BONUS
	def.group = &"force"
	def.count = 2
	def.watcher = 2
	return def


## The rig won on tick 3's check (rifle 3 killed first when `lose_one`), captured and summarised.
func _summary(bonus: MissionObjectiveDef, lose_one: bool) -> MatchSummary:
	var survive: MissionObjectiveDef = Rig.objective(&"survive", KIND.SURVIVE)
	survive.ticks = 3
	var scenario: ScenarioDef = Rig.scenario()
	scenario.mission.objectives = [bonus, survive]
	scenario.mission.triggers = []
	assert_array(MissionRules.problems(scenario)).is_empty()
	var world: World = World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))
	world.fog.visible.fill(0)  # Nobody sees the force: UNSEEN holds.
	if lose_one:
		world.hp[world.index_of(3)] = 0
	world.tick = 3
	Mission.check(world)
	assert_int(world.winner).is_equal(1)
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.capture(world, null)
	return MatchSummary.from_snapshot(
		snapshot, &"normal", &"mission_c2m1", 1, false, &"", &"renew", &"c2m1"
	)
