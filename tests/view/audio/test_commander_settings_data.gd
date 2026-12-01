extends GdUnitTestSuite
## `data/audio_commander_settings.tres` (ADR 0057 Amendment 1, plan 2026-11-30-commander-voice
## section 2): one def per event id with its numbers in range and the plan's table, the mix numbers,
## and a line set per faction (empty until rows CV8a and CV8b) whose lists name real events.

const PATH: String = "res://data/audio_commander_settings.tres"
const E: GDScript = preload("res://game/view/audio/CommanderEventDef.gd")
## The plan's table: id -> [priority, cooldown, merge, stale, cuts_in].
const PLAN: Dictionary = {
	&"queued_structure": [1, 2500, 0, 800, false],
	&"queued_unit": [1, 2500, 0, 800, false],
	&"queued_research": [1, 2500, 0, 800, false],
	&"structure_ready": [3, 4000, 0, 6000, false],
	&"structure_placed": [1, 3000, 1000, 1500, false],
	&"unit_ready": [2, 4000, 1500, 5000, false],
	&"cant_afford": [2, 3000, 0, 800, false],
	&"low_power": [4, 30000, 0, 5000, false],
	&"base_attacked": [5, 20000, 0, 3000, true],
	&"units_attacked": [4, 30000, 0, 3000, false],
	&"building_lost": [5, 8000, 2000, 4000, true],
	&"research_done": [3, 3000, 1000, 8000, false],
	&"strike_ready": [4, 10000, 0, 10000, false],
}


func _settings() -> CommanderVoiceSettings:
	return load(PATH) as CommanderVoiceSettings


func test_every_event_id_has_one_def_with_the_plans_numbers() -> void:
	var settings: CommanderVoiceSettings = _settings()
	assert_object(settings).is_not_null()
	assert_int(settings.events.size()).is_equal(E.IDS.size())
	assert_array(PLAN.keys()).contains_exactly_in_any_order(E.IDS)
	for id: StringName in E.IDS:
		var def: CommanderEventDef = settings.event_of(id)
		assert_object(def).override_failure_message(String(id)).is_not_null()
		var row: Array = PLAN[id]
		(
			assert_array([def.priority, def.cooldown_ms, def.merge_ms, def.stale_ms, def.cuts_in])
			. override_failure_message(String(id))
			. is_equal(row)
		)
		assert_int(def.priority).is_between(1, 5)
		assert_int(def.cooldown_ms).is_between(0, 120000)
		assert_int(def.merge_ms).is_between(0, def.stale_ms)
		assert_int(def.stale_ms).is_between(1, 20000)
		for other: StringName in def.suppresses:
			assert_array(E.IDS).contains([other])
		assert_int(def.suppress_ms).is_between(0, 10000)


func test_a_loss_suppresses_the_base_attack_line_for_two_seconds() -> void:
	var lost: CommanderEventDef = _settings().event_of(E.BUILDING_LOST)
	assert_array(lost.suppresses).is_equal([E.BASE_ATTACKED])
	assert_int(lost.suppress_ms).is_equal(2000)
	for id: StringName in E.IDS:
		if id != E.BUILDING_LOST:
			assert_array(_settings().event_of(id).suppresses).is_empty()


func test_the_mix_numbers_are_the_plans() -> void:
	var settings: CommanderVoiceSettings = _settings()
	(
		assert_array(
			[
				settings.gap_ms,
				settings.start_quiet_ms,
				settings.music_duck_db,
				settings.sfx_duck_db,
				settings.duck_release_ms,
				settings.cut_over_max
			]
		)
		. is_equal([300, 2000, 8.0, 6.0, 250, 3])
	)


func test_each_faction_has_a_line_set_whose_lists_name_real_events() -> void:
	var settings: CommanderVoiceSettings = _settings()
	assert_array(settings.sets.keys()).contains_exactly_in_any_order([&"fossil", &"renew"])
	for faction: StringName in settings.sets:
		var lines: CommanderLineSet = settings.set_of(faction)
		assert_object(lines).override_failure_message(String(faction)).is_not_null()
		for list: CommanderLineList in lines.lists:
			assert_array(E.IDS).contains([list.event])
			assert_int(list.count_min).is_between(1, 4)
	assert_object(settings.set_of(&"no_such_side")).is_null()


func test_the_queue_builds_from_the_shipped_settings() -> void:
	var queue: CommanderQueue = CommanderQueue.make(_settings())
	for id: StringName in E.IDS:
		assert_int(queue.priority_of(queue.index_of(id))).is_equal(PLAN[id][0])
