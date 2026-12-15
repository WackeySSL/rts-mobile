extends "res://tests/ai/support/air_suite.gd"
## Drone squads in the waves (row 218 PR 1, docs/plans/2026-12-16-ai-p266-craft.md): `AiProduction`
## keeps up to the level's `drones_max` of the def's `drone_type` alive or queued, queued like the
## medic, once the airfield is owned and above the research floor, and none once the enemy units
## seen that hit the air reach `aa_max`; a drone is a squad unit (`AiIntel` leaves out only the
## aircraft), so it joins the waves with no army code. The air suite's shipped fossil base (the
## frozen arena has no craft).

const DRONE: String = "fossil_drone"


## The air base (plants, refinery, barracks, factory, radar and a finished airfield), `credits`.
func _airfield_world(credits: int = RICH) -> World:
	var world: World = _air_base()
	world.credits[1] = credits
	return world


## The suite's level with the shipped drone cap back (the production suite turns it off).
func _level(level: String) -> AiDifficultyDef:
	var made: AiDifficultyDef = super(level)
	made.drones_max = Rig.level_of(level).drones_max
	return made


func _drones(sent: Array[Command], world: World) -> int:
	return _ids(sent, world).count(DRONE)


func test_the_levels_and_the_defs_carry_the_drones() -> void:
	assert_int(Rig.level_of("easy").drones_max).is_equal(0)
	assert_int(Rig.level_of("normal").drones_max).is_equal(2)
	assert_int(Rig.level_of("hard").drones_max).is_equal(4)
	assert_str(String(Rig.def_of("fossil").drone_type)).is_equal("fossil_drone")
	assert_str(String(Rig.def_of("renew").drone_type)).is_equal("renew_drone")
	for level: String in ["easy", "normal", "hard"]:
		var path: String = "res://data/dev/arena/ai_4b/difficulty/%s.tres" % level
		assert_int((load(path) as AiDifficultyDef).drones_max).is_equal(0)
	for faction: String in ["fossil", "renew"]:
		var path: String = "res://data/dev/arena/ai_4b/opponent_%s.tres" % faction
		assert_str(String((load(path) as OpponentDef).drone_type)).is_empty()
	assert_int(AiDifficultyDef.new().drones_max).is_equal(0)


func test_no_drone_without_the_airfield() -> void:
	var world: World = _base()
	var production: AiProduction = _production("fossil", "normal")
	assert_int(_drones(_run(production, _memory("fossil"), world), world)).is_equal(0)
	assert_int(production.drones_queued).is_equal(0)


## At most one a think, up to `drones_max` alive or queued: Normal keeps 2, Hard 4, Easy none.
func test_one_a_think_up_to_the_level_cap_alive_or_queued() -> void:
	for level: String in ["normal", "hard"]:
		var cap: int = Rig.level_of(level).drones_max
		for alive: int in range(0, cap + 1):
			var world: World = _airfield_world()
			for at: int in alive:
				AiRig.add_unit_of(world, 1, DRONE, 6500 + at * 1000, 8500)
			var production: AiProduction = _production("fossil", level)
			var sent: int = _drones(_run(production, _memory("fossil"), world), world)
			assert_int(sent).override_failure_message("%s with %d alive" % [level, alive]).is_equal(
				1 if alive < cap else 0
			)
	var easy_world: World = _airfield_world()
	var easy: AiProduction = _production("fossil", "easy")
	assert_int(_drones(_run(easy, _memory("fossil"), easy_world), easy_world)).is_equal(0)


## A drone waiting in the infantry queue counts toward the cap like one alive.
func test_a_queued_drone_counts_toward_the_cap() -> void:
	var world: World = _airfield_world()
	AiRig.add_unit_of(world, 1, DRONE, 6500, 8500)
	var production: AiProduction = _production("fossil", "normal")
	var memory: AiMemory = _memory("fossil")
	var first: Array[Command] = _run(production, memory, world)
	assert_int(_drones(first, world)).is_equal(1)
	AiRig.step(world, AiRig.loop_of(world), first)
	world.credits[1] = RICH
	assert_int(_drones(_run(production, memory, world), world)).is_equal(0)


## The enemy's seen anti-air (the most at once) reaching `aa_max` (Normal 3) stops the queue.
func test_seen_anti_air_at_the_level_cap_stops_the_drones() -> void:
	var world: World = _airfield_world()
	var memory: AiMemory = _memory("fossil")
	memory.seen_aa = 3
	var production: AiProduction = _production("fossil", "normal")
	assert_int(_drones(_run(production, memory, world), world)).is_equal(0)
	memory.seen_aa = 2
	assert_int(_drones(_run(production, memory, world), world)).is_equal(1)


## The credits left after the drone must stay above the research floor (Normal 400).
func test_the_research_floor_holds_the_drone() -> void:
	var cost: int = _cost(_airfield_world(), DRONE)
	var poor: World = _airfield_world(cost + 400)
	var production: AiProduction = _production("fossil", "normal")
	assert_int(_drones(_run(production, _memory("fossil"), poor), poor)).is_equal(0)
	var enough: World = _airfield_world(cost + 401)
	var other: AiProduction = _production("fossil", "normal")
	assert_int(_drones(_run(other, _memory("fossil"), enough), enough)).is_equal(1)


## A drone squad is one of the squad units the army uses; an aircraft is not.
func test_a_drone_is_a_squad_unit_and_a_fighter_is_not() -> void:
	var world: World = _airfield_world()
	var drone: int = AiRig.add_unit_of(world, 1, DRONE, 6500, 6500)
	var fighter: int = AiRig.add_unit_of(world, 1, "fossil_fighter", 7500, 6500)
	var memory: AiMemory = _memory("fossil")
	var intel: AiIntel = AiIntel.create(Rig.def_of("fossil"), Rig.level_of("normal"), 1)
	intel.refresh(PlayerView.of(world, 1), memory)
	assert_bool(memory.unit_id.has(drone)).is_true()
	assert_bool(memory.unit_id.has(fighter)).is_false()
