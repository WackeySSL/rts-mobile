extends "res://tests/ai/support/air_suite.gd"
## The air army's size (row 218a option 1, Michael 2026-12-16): `AiProduction` keeps at most the
## level's `air_max` fighters and bombers alive or queued (Normal 2, Hard 3), and with
## `fighters_after_air_seen` draws no fighter until an enemy aircraft has been seen; drone squads
## fly low and do not count as seen aircraft. The air suite's shipped fossil base.


## The suite's level with the shipped air cap and fighter wait back (the production suite turns
## them off).
func _level(level: String) -> AiDifficultyDef:
	var made: AiDifficultyDef = super(level)
	made.air_max = Rig.level_of(level).air_max
	made.fighters_after_air_seen = Rig.level_of(level).fighters_after_air_seen
	return made


func _airfield_world() -> World:
	var world: World = _air_base()
	world.credits[1] = RICH
	return world


func test_the_levels_carry_the_air_cap_and_the_fighter_wait() -> void:
	var want: Dictionary[String, Array] = {"easy": [0, 0], "normal": [2, 1], "hard": [3, 1]}
	for level: String in want:
		var made: AiDifficultyDef = Rig.level_of(level)
		assert_array([made.air_max, made.fighters_after_air_seen]).is_equal(want[level])
		var path: String = "res://data/dev/arena/ai_4b/difficulty/%s.tres" % level
		var frozen: AiDifficultyDef = load(path) as AiDifficultyDef
		assert_array([frozen.air_max, frozen.fighters_after_air_seen]).is_equal([0, 0])
	var fresh: AiDifficultyDef = AiDifficultyDef.new()
	assert_array([fresh.air_max, fresh.fighters_after_air_seen]).is_equal([0, 0])


## One a think while under the cap (the four pads are not the limit): Normal stops at 2 bombers
## alive, Hard at 3.
func test_the_level_caps_the_aircraft_alive_below_the_pads() -> void:
	for level: String in ["normal", "hard"]:
		var cap: int = Rig.level_of(level).air_max
		for alive: int in range(0, cap + 1):
			var world: World = _airfield_world()
			for at: int in alive:
				AiRig.add_unit_of(world, 1, BOMBER, 30500 + at * 1000, 12500)
			var sent: Array[Command] = _run(_production("fossil", level), _memory("fossil"), world)
			(
				assert_int(_in_flight(sent, world).size())
				. override_failure_message("%s with %d alive" % [level, alive])
				. is_equal(1 if alive < cap else 0)
			)


## A craft waiting in the FLIGHT queue counts toward the cap like one alive.
func test_a_queued_aircraft_counts_toward_the_cap() -> void:
	var world: World = _airfield_world()
	AiRig.add_unit_of(world, 1, BOMBER, 30500, 12500)
	var production: AiProduction = _production("fossil", "normal")
	var memory: AiMemory = _memory("fossil")
	var first: Array[Command] = _run(production, memory, world)
	assert_int(_in_flight(first, world).size()).is_equal(1)
	AiRig.step(world, AiRig.loop_of(world), first)
	world.credits[1] = RICH
	assert_int(_in_flight(_run(production, memory, world), world).size()).is_equal(0)


## Until an enemy aircraft is seen every pick is a bomber; once one is, fighters join the draw.
func test_no_fighter_before_an_enemy_aircraft_is_seen_then_fighters_join() -> void:
	var unseen: Dictionary[String, int] = _air_draws(0)
	assert_int(unseen[FIGHTER]).is_equal(0)
	assert_int(unseen[BOMBER]).is_equal(200)
	var seen: Dictionary[String, int] = _air_draws(1)
	assert_int(seen[FIGHTER]).is_greater(0)
	assert_int(seen[BOMBER]).is_greater(0)


## An enemy drone squad in sight is no aircraft seen (low air: no fighter gun hits it); an enemy
## fighter in sight is.
func test_a_seen_drone_does_not_release_the_fighters_and_a_seen_fighter_does() -> void:
	var world: World = _airfield_world()
	AiRig.add_unit_of(world, 2, "fossil_drone", 20500, 30500)
	world.fog.visible.fill(1)  # In sight: the rig steps no FOG.
	var memory: AiMemory = _memory("fossil")
	var intel: AiIntel = AiIntel.create(Rig.def_of("fossil"), Rig.level_of("normal"), 1)
	_sight(intel, memory, world)
	assert_int(memory.seen_low_air).is_greater_equal(1)
	assert_int(memory.seen_air_peak).is_equal(0)
	AiRig.add_unit_of(world, 2, FIGHTER, 22500, 30500)
	world.fog.visible.fill(1)
	_sight(intel, memory, world)
	assert_int(memory.seen_air_peak).is_equal(1)


func _sight(intel: AiIntel, memory: AiMemory, world: World) -> void:
	memory.commands_left = 99
	var out: Array[Command] = []
	intel.run(PlayerView.of(world, 1), memory, _stream(), out)
