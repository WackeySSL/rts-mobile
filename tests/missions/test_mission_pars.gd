extends GdUnitTestSuite
## The par times of the shipped missions (plan row P719, ADR 0056 sections 13 and 19): the third
## star is a win within `par_ticks`. Set from the Mission bots report's longest bot win plus half,
## rounded up to the whole minute. Every shipped mission has one, in whole minutes; it never lies
## past the mission's own TIME_LIMIT (a star no win could miss is no star), and a SURVIVE mission's
## par is at least its survive time, or the third star (and "Full Marks") could never be earned.

const MINUTE: int = 60 * Sim.TICK_RATE


func test_every_shipped_mission_has_a_par_in_whole_minutes() -> void:
	var missions: Array[MissionDef] = _missions()
	assert_int(missions.size()).is_equal(12)
	for mission: MissionDef in missions:
		var label: String = String(mission.id)
		assert_int(mission.par_ticks).override_failure_message(label).is_greater(0)
		assert_int(mission.par_ticks % MINUTE).override_failure_message(label).is_equal(0)


func test_a_par_fits_the_missions_own_clock() -> void:
	for mission: MissionDef in _missions():
		var label: String = String(mission.id)
		var rules: MissionRulesDef = (load(mission.scenario_path) as ScenarioDef).mission
		for objective: MissionObjectiveDef in rules.objectives:
			if objective.kind == MissionObjectiveDef.Kind.TIME_LIMIT:
				(
					assert_int(mission.par_ticks)
					. override_failure_message(label + ": par past its time limit")
					. is_less(objective.ticks)
				)
			if objective.kind == MissionObjectiveDef.Kind.SURVIVE:
				(
					assert_int(mission.par_ticks)
					. override_failure_message(label + ": par before its survive time")
					. is_greater_equal(objective.ticks)
				)


func _missions() -> Array[MissionDef]:
	var found: Array[MissionDef] = []
	var catalog: MissionCatalog = load("res://data/missions/catalog.tres") as MissionCatalog
	for chapter: MissionChapterDef in catalog.chapters:
		found.append_array(chapter.missions)
	return found
