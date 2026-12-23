extends "res://tests/ai/support/air_suite.gd"
## The adaptive cap (ADR 0069, accepted; plan row ADAPT3): `AiAdapt` turns the strength of the
## player it adapts to into a cap on the own army and a lower launch value for a wave, production
## queues no army unit past the cap, and a wave launches at the lower of its strength and the cap's
## share. Hard, a level with the cap off and a seat with no target are as before.


## The cap is the peak of the window (army plus half the armed buildings at Normal) times 60 %,
## never under the floor; the wave needs 80 % of it (so it is under the cap, which the army can
## reach). A drop shows only once the peak has left the window.
func test_the_cap_follows_the_windows_peak_with_a_floor() -> void:
	var level: AiDifficultyDef = Rig.level_of("normal")
	(
		assert_array(
			[
				level.adapt_army_percent,
				level.adapt_defence_percent,
				level.adapt_floor,
				level.adapt_window_ticks,
				level.adapt_wave_percent,
			]
		)
		. is_equal([60, 50, 2000, 900, 80])
	)  # Row 242 (N2): 105 % and 3000 before.
	var adapt: AiAdapt = AiAdapt.create(level, 5)
	adapt.update(_strength(10000, 2000, 100))
	assert_int(adapt.cap).is_equal(6600)  # (10000 + 2000 * 50 %) * 60 %
	assert_int(adapt.wave_value).is_equal(5280)  # 80 % of the cap
	adapt.update(_strength(0, 0, 500))
	assert_int(adapt.cap).is_equal(6600)  # The peak of tick 100 is still in the window.
	adapt.update(_strength(0, 0, 1000))
	assert_int(adapt.cap).is_equal(6600)  # Exactly 900 ticks back: still in.
	adapt.update(_strength(0, 0, 1001))
	assert_int(adapt.cap).is_equal(2000)  # Out of the window: the floor.
	assert_int(adapt.wave_value).is_equal(1600)  # 80 % of the floored cap: reachable under it.
	var easy: AiAdapt = AiAdapt.create(Rig.level_of("easy"), 5)
	easy.update(_strength(10000, 6000, 10))
	assert_int(easy.cap).is_equal(2500)  # Row 276: 25 % of the army (row 268), no building counts.


## No cap: Hard (all 0), a level with `adapt_army_percent` 0, and a seat with no strength handed.
func test_hard_a_level_at_zero_and_no_target_have_no_cap() -> void:
	var hard: AiAdapt = AiAdapt.create(Rig.level_of("hard"), 5)
	hard.update(_strength(10000, 0, 10))
	assert_array([hard.cap, hard.wave_value]).is_equal([-1, -1])
	var normal: AiAdapt = AiAdapt.create(Rig.level_of("normal"), 5)
	normal.update(null)
	assert_array([normal.cap, normal.wave_value]).is_equal([-1, -1])
	var level: AiDifficultyDef = Rig.level_of("normal").duplicate() as AiDifficultyDef
	level.adapt_wave_percent = 0
	var no_wave: AiAdapt = AiAdapt.create(level, 5)
	no_wave.update(_strength(10000, 0, 10))
	assert_int(no_wave.wave_value).is_equal(-1)
	assert_int(no_wave.cap).is_equal(6000)


## The counter share is the adaptive one only while the cap is above its floor (row 278): with no
## human to adapt to, and against a weak one, Normal keeps its 30 %. Easy and Hard have none.
func test_the_counter_share_rises_only_above_the_floor() -> void:
	var shares: Array[int] = []
	for level: String in ["easy", "normal", "hard"]:
		var made: AiProduction = AiProduction.create(Rig.def_of("fossil"), Rig.level_of(level), 1)
		for cap: int in [-1, 2000, 2001]:
			made.adapt_cap = cap
			shares.append(made.counter_share())
	assert_array(shares).is_equal([0, 0, 0, 30, 30, 60, 60, 60, 60])


## A wave launches at the lower of its strength and the cap's share; the all-in is as before.
func test_a_wave_needs_the_lower_of_its_strength_and_the_caps_share() -> void:
	var world: World = _world(RICH, false)
	var view: PlayerView = PlayerView.of(world, 1)
	var size: AiWaveSize = AiWaveSize.create(Rig.level_of("normal"))
	var ids: PackedInt32Array = PackedInt32Array([1])
	assert_int(size.strength(0)).is_equal(4000)
	assert_int(size.launch_value(view, ids, 3500, 0, false)).is_equal(-1)
	size.adapt_value = 3000
	assert_int(size.launch_value(view, ids, 3500, 0, false)).is_equal(3500)
	assert_int(size.launch_value(view, ids, 2500, 0, false)).is_equal(-1)
	size.adapt_value = 9000
	assert_int(size.launch_value(view, ids, 3500, 0, false)).is_equal(-1)
	assert_int(size.launch_value(view, ids, 100, 0, true)).is_equal(100)
	# Lens 1 of ADAPT3: units the wave does not take (aircraft, the scout, guards) count in the cap,
	# so a full capped army launches what is home, though the home squad is under the need.
	size.adapt_value = 2400
	size.adapt_total = 2000
	assert_int(size.launch_value(view, ids, 1500, 0, false)).is_equal(-1)
	size.adapt_total = 2400
	assert_int(size.launch_value(view, ids, 1500, 0, false)).is_equal(1500)
	size.adapt_value = -1  # No cap: the total is not read.
	assert_int(size.launch_value(view, ids, 1500, 0, false)).is_equal(-1)


## Production queues no army unit past the cap: at a cap of the army it owns, none; with room for
## one rifle squad, at most that; with no cap, as before (more than one).
func test_production_queues_no_army_past_the_cap() -> void:
	var world: World = _world(RICH, false)
	var army: int = SideStrength.of(world, 1).army_value
	var rifle: int = _cost(world, "rifle_squad")
	var free: AiProduction = _production("fossil", "normal")
	var free_sent: Array[Command] = _run(free, _memory("fossil"), world)
	assert_int(_army_cost(world, free_sent)).is_greater(rifle)
	assert_int(free.army_built).is_equal(0)  # No cap: not counted.
	var held: AiProduction = _production("fossil", "normal")
	held.adapt_cap = army
	assert_int(_army_cost(world, _run(held, _memory("fossil"), world))).is_equal(0)
	assert_int(held.army_built).is_equal(army)  # The built army, for the wave's full rule.
	var room: AiProduction = _production("fossil", "normal")
	room.adapt_cap = army + rifle
	var sent: Array[Command] = _run(room, _memory("fossil"), world)
	assert_int(_army_cost(world, sent)).is_less_equal(rifle)


## The adaptive cap holds aircraft too (ADR 0069, ADAPT3): at a cap of the army it owns, none.
func test_no_aircraft_past_the_adaptive_cap() -> void:
	var world: World = _air_base()
	var production: AiProduction = _production("fossil", "normal")
	production.adapt_cap = SideStrength.of(world, 1).army_value
	assert_array(_in_flight(_run(production, _memory("fossil"), world), world)).is_empty()
	assert_int(production.air_queued).is_equal(0)


## The controller hands production's built army to the wave each think, with the cap's values.
func test_the_controller_hands_the_built_army_to_the_wave() -> void:
	var world: World = _world(RICH, false)
	var ai: OpponentAi = Rig.opponent("fossil", "normal", 1)
	for _think: int in 2:
		ai.strength = _strength(1000, 0, world.tick)
		ai.think(PlayerView.of(world, 1), [] as Array[Command])
	assert_int(ai.production.army_built).is_greater(0)
	assert_int(ai.army.wave_size.adapt_total).is_equal(ai.production.army_built)
	assert_int(ai.army.wave_size.adapt_value).is_equal(ai.adapt.wave_value)
	assert_int(ai.production.adapt_cap).is_equal(2000)  # Normal's floor (row 242, N2).


func _strength(army: int, defence: int, tick: int) -> SideStrength:
	var strength: SideStrength = SideStrength.new()
	strength.army_value = army
	strength.defence_value = defence
	strength.tick = tick
	return strength


## The cost of the combat units queued in `sent`.
func _army_cost(world: World, sent: Array[Command]) -> int:
	var view: PlayerView = PlayerView.of(world, 1)
	var cost: int = 0
	for command: Command in sent:
		if command.type == Command.Type.QUEUE:
			var type: int = command.payload[0]
			cost += world.type_cost[type] if DummyDefence.is_combat(view, type) else 0
	return cost
