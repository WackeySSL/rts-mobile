extends GdUnitTestSuite
## Tread contact (ADR 0070, row CRUSH1): `Crush.run` in FIRE. Hand-built Worlds on an open 30x12
## map. The tests that drive units through `Sim.step` run under both SimImpls (SEPARATION and
## INTEGRATE feed the positions); the rule tests call `Crush.run` on a hand-set state.

const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const HarvestWorlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")
const COLS: int = 30
const TANK: int = 0
const SQUAD: int = 1
const PLAIN: int = 2
const JET: int = 3
const PLANE: int = 4
const SHED: int = 5
const DAMAGE: int = 20
const SQUAD_HP: int = 100
const STEP: int = 50


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


func _unit(id: String, move_class: int, radius: int, hp: int) -> UnitDef:
	var def: UnitDef = UnitDef.new()
	def.type_id = StringName(id)
	def.speed = 73
	def.radius = radius
	def.max_hp = hp
	def.sight_range = 6000
	def.acquire_range = 5000
	def.move_class = move_class
	return def


func _world(damage: int = DAMAGE, scan: int = 16, step: int = STEP) -> World:
	var tank: UnitDef = _unit("tank", World.MoveClass.TRACKED, 450, 300)
	tank.crush_damage = damage
	var squad: UnitDef = _unit("squad", World.MoveClass.FOOT, 300, SQUAD_HP)
	squad.crushable = true
	var jet: UnitDef = _unit("jet", World.MoveClass.AIR, 300, SQUAD_HP)
	jet.low_flying = true
	jet.crushable = true
	var plane: UnitDef = _unit("plane", World.MoveClass.AIR, 300, SQUAD_HP)
	plane.crushable = true
	var shed: BuildingDef = BuildingDef.new()
	shed.type_id = &"shed"
	shed.max_hp = 500
	shed.armour = World.Armour.BUILDING
	shed.footprint = Vector2i(2, 2)
	shed.sight_range = 4000
	var units: Array[UnitDef] = [
		tank, squad, _unit("plain", World.MoveClass.FOOT, 300, SQUAD_HP), jet, plane, shed
	]
	var rules: RulesDef = (load("res://data/dev/arena/rules.tres") as RulesDef).duplicate()
	rules.crush_scan = scan
	rules.crush_min_step_milli = step
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(COLS, 12)
	scenario.player_count = 2
	scenario.rules = rules
	scenario.roster.assign(units)
	var world: World = World.from_scenario(scenario)
	world.prepare()
	world.fog.visible.fill(1)
	return world


func _add(world: World, player: int, type: int, x: int, y: int) -> int:
	var id: int = world.add_unit(player, type, x, y)
	assert_int(id).is_greater(0)
	return world.index_of(id)


func _step(world: World, commands: Array[Command] = []) -> void:
	for command: Command in commands:
		command.tick = world.tick
	Sim.step(world, commands)


## Runs `Crush.run` on the hand-set state: the grid as GRIDS builds it, the rows' intent as given.
func _crush(world: World, drivers: Array = [], step_x: int = 73) -> void:
	world.events.clear()
	world.stats.fill(0)
	world.sep_grid.rebuild(world.pos_x, world.pos_y, world.unit_count())
	world.intent_x.fill(0)
	world.intent_y.fill(0)
	for row: int in drivers:
		world.intent_x[row] = step_x
	Crush.run(world)


func _records(world: World, kind: int) -> Array[PackedInt32Array]:
	var found: Array[PackedInt32Array] = []
	for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
		if world.events[at] == kind:
			found.append(world.events.slice(at, at + World.EVENT_STRIDE))
	return found


## A tank of player 1 that drives east along line 5 from x = 3500 through whatever stands there.
func _drive(world: World, tank_row: int) -> Array[Command]:
	var ids: PackedInt32Array = PackedInt32Array([world.unit_id[tank_row]])
	var orders: Array[Command] = [Command.move(1, ids, 25500, 5500)]
	return orders


func test_a_driving_tank_hurts_an_idle_enemy_squad_then_one_crushed_then_died(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world()
	assert_array(SimImpls.use(world, impl)).is_empty()
	var tank: int = _add(world, 1, TANK, 3500, 5500)
	var squad: int = _add(world, 2, SQUAD, 6500, 5500)
	var tank_id: int = world.unit_id[tank]
	var squad_id: int = world.unit_id[squad]
	var orders: Array[Command] = _drive(world, tank)
	var hits: int = 0
	var crushed: Array[PackedInt32Array] = []
	var died_tick: int = -1
	var crushed_tick: int = -1
	var last_hp: int = SQUAD_HP
	for tick: int in 60:
		_step(world, orders)
		orders = []
		var row: int = world.index_of(squad_id)
		var now: int = world.hp[row] if row >= 0 else 0
		if row >= 0:
			assert_int(last_hp - now).is_between(0, DAMAGE)
			assert_int((last_hp - now) % DAMAGE).is_equal(0)
			if now < last_hp:
				hits += 1
				last_hp = now
		for record: PackedInt32Array in _records(world, World.Event.CRUSHED):
			crushed.append(record)
			crushed_tick = tick
		for record: PackedInt32Array in _records(world, World.Event.DIED):
			if record[1] == squad_id:
				died_tick = tick
		if row < 0:
			break
	assert_int(hits).is_equal(4)  # Four hits to 20 hp; the fifth crosses 0 and the row leaves.
	assert_int(crushed.size()).is_equal(1)
	assert_int(died_tick).is_equal(crushed_tick)
	assert_int(world.index_of(squad_id)).is_equal(-1)
	var record: PackedInt32Array = crushed[0]
	assert_int(record.size()).is_equal(World.EVENT_STRIDE)
	assert_int(record[0]).is_equal(World.Event.CRUSHED)
	assert_int(record[1]).is_equal(squad_id)
	assert_int(record[2]).is_between(5000, 12000)
	assert_int(record[3]).is_between(4500, 6500)
	assert_int(record[4]).is_equal(SQUAD)
	assert_int(record[5]).is_equal(2)
	assert_int(record[6]).is_equal(tank_id)
	assert_int(record[7]).is_equal(1)


func test_crushed_comes_before_the_died_of_the_same_victim_in_one_tick(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world()
	assert_array(SimImpls.use(world, impl)).is_empty()
	var tank: int = _add(world, 1, TANK, 3500, 5500)
	var squad: int = _add(world, 2, SQUAD, 6500, 5500)
	var squad_id: int = world.unit_id[squad]
	var orders: Array[Command] = _drive(world, tank)
	for tick: int in 60:
		_step(world, orders)
		orders = []
		if not _records(world, World.Event.CRUSHED).is_empty():
			break
	var kinds: Array[int] = []
	for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
		if world.events[at + 1] == squad_id:
			kinds.append(world.events[at])
	assert_array(kinds).is_equal([World.Event.CRUSHED, World.Event.DIED])


func test_own_and_neutral_rows_are_not_crushed(impl: int, _test_parameters := _both()) -> void:
	var world: World = _world()
	assert_array(SimImpls.use(world, impl)).is_empty()
	var tank: int = _add(world, 1, TANK, 3500, 5500)
	var own: int = _add(world, 1, SQUAD, 6500, 5500)
	var neutral: int = _add(world, 0, SQUAD, 6600, 5600)
	var orders: Array[Command] = _drive(world, tank)
	for tick: int in 50:
		_step(world, orders)
		orders = []
		assert_int(world.hp[own]).is_equal(SQUAD_HP)
		assert_int(world.hp[neutral]).is_equal(SQUAD_HP)
	assert_int(world.pos_x[tank]).is_greater(6500)  # It drove past them.
	assert_array(_records(world, World.Event.CRUSHED)).is_empty()


func test_an_idle_tank_that_is_only_pushed_crushes_nothing(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world()
	assert_array(SimImpls.use(world, impl)).is_empty()
	var tank: int = _add(world, 1, TANK, 6000, 5500)
	var squad: int = _add(world, 2, SQUAD, 6200, 5500)
	var tank_id: int = world.unit_id[tank]
	var squad_id: int = world.unit_id[squad]
	# The squad walks through the idle tank: they overlap and push each other, the tank stands.
	var orders: Array[Command] = [Command.move(2, PackedInt32Array([squad_id]), 12500, 5500)]
	var start_x: int = world.pos_x[tank]
	var pushed: bool = false
	for tick: int in 30:
		_step(world, orders)
		orders = []
		pushed = pushed or world.pos_x[world.index_of(tank_id)] != start_x
		assert_int(world.hp[world.index_of(squad_id)]).is_equal(SQUAD_HP)
	assert_bool(pushed).is_true()
	assert_int(world.stats[World.Stat.CRUSH_CHECKS]).is_equal(0)


func test_dormant_defaults_leave_the_state_hashes_of_a_run_unchanged(
	impl: int, _test_parameters := _both()
) -> void:
	var runs: Array[PackedInt64Array] = []
	# Dormant by no crusher type, and dormant by a scan of 0 with a crusher type.
	for setup: Array in [[0, 16], [DAMAGE, 0]]:
		var world: World = _world(setup[0], setup[1])
		assert_array(SimImpls.use(world, impl)).is_empty()
		var tank: int = _add(world, 1, TANK, 3500, 5500)
		_add(world, 2, SQUAD, 6500, 5500)
		var orders: Array[Command] = _drive(world, tank)
		var hashes: PackedInt64Array = PackedInt64Array()
		for tick: int in 45:
			_step(world, orders)
			orders = []
			hashes.append(world.state_hash())
			assert_int(world.stats[World.Stat.CRUSH_CHECKS]).is_equal(0)
			assert_array(_records(world, World.Event.CRUSHED)).is_empty()
		runs.append(hashes)
		assert_int(world.hp[world.index_of(2)]).is_equal(SQUAD_HP)
	assert_array(Array(runs[0])).is_equal(Array(runs[1]))


func test_only_enemy_ground_crushable_rows_in_contact_are_hit() -> void:
	var world: World = _world()
	var tank: int = _add(world, 1, TANK, 5500, 5500)
	var squad: int = _add(world, 2, SQUAD, 5900, 5500)
	var far: int = _add(world, 2, SQUAD, 7500, 5500)  # In the next cell, out of touch.
	var plain: int = _add(world, 2, PLAIN, 5500, 5900)
	var jet: int = _add(world, 2, JET, 5600, 5500)
	var plane: int = _add(world, 2, PLANE, 5400, 5500)
	var shed: int = _add(world, 2, SHED, 5500, 5300)
	var hq_hp: int = world.hp[shed]
	_crush(world, [tank])
	assert_int(world.hp[squad]).is_equal(SQUAD_HP - DAMAGE)
	assert_int(world.hp[far]).is_equal(SQUAD_HP)
	assert_int(world.hp[plain]).is_equal(SQUAD_HP)
	assert_int(world.hp[jet]).is_equal(SQUAD_HP)
	assert_int(world.hp[plane]).is_equal(SQUAD_HP)
	assert_int(world.hp[shed]).is_equal(hq_hp)
	assert_int(world.hp[tank]).is_equal(300)
	assert_array(_records(world, World.Event.CRUSHED)).is_empty()


func test_contact_is_strictly_inside_the_radii_sum() -> void:
	var world: World = _world()
	var tank: int = _add(world, 1, TANK, 5500, 5500)
	var edge: int = _add(world, 2, SQUAD, 6250, 5500)  # d = 750 = 450 + 300: not touching.
	_crush(world, [tank])
	assert_int(world.hp[edge]).is_equal(SQUAD_HP)
	world.pos_x[edge] = 6249
	_crush(world, [tank])
	assert_int(world.hp[edge]).is_equal(SQUAD_HP - DAMAGE)


func test_a_step_below_the_minimum_or_no_step_crushes_nothing() -> void:
	var world: World = _world()
	var tank: int = _add(world, 1, TANK, 5500, 5500)
	var squad: int = _add(world, 2, SQUAD, 5900, 5500)
	_crush(world)  # Idle: intent 0.
	assert_int(world.hp[squad]).is_equal(SQUAD_HP)
	assert_int(world.stats[World.Stat.CRUSH_CHECKS]).is_equal(0)
	_crush(world, [tank], STEP - 1)
	assert_int(world.hp[squad]).is_equal(SQUAD_HP)
	_crush(world, [tank], STEP)
	assert_int(world.hp[squad]).is_equal(SQUAD_HP - DAMAGE)
	# The step is a vector: 30 and 40 make 50.
	world.hp[squad] = SQUAD_HP
	_crush(world)
	world.intent_x[tank] = 30
	world.intent_y[tank] = 40
	Crush.run(world)
	assert_int(world.hp[squad]).is_equal(SQUAD_HP - DAMAGE)


func test_an_unfinished_or_dead_crusher_does_not_crush() -> void:
	var world: World = _world()
	var tank: int = _add(world, 1, TANK, 5500, 5500)
	var squad: int = _add(world, 2, SQUAD, 5900, 5500)
	world.build_left[tank] = 5
	_crush(world, [tank])
	assert_int(world.hp[squad]).is_equal(SQUAD_HP)
	world.build_left[tank] = 0
	world.hp[tank] = 0
	_crush(world, [tank])
	assert_int(world.hp[squad]).is_equal(SQUAD_HP)


func test_two_crushers_add_up_and_the_one_whose_hit_crosses_zero_is_named() -> void:
	var world: World = _world()
	var first: int = _add(world, 1, TANK, 5500, 5500)
	var second: int = _add(world, 1, TANK, 5500, 5700)
	var squad: int = _add(world, 2, SQUAD, 5800, 5600)
	_crush(world, [first, second])
	assert_int(world.hp[squad]).is_equal(SQUAD_HP - 2 * DAMAGE)
	assert_array(_records(world, World.Event.CRUSHED)).is_empty()
	world.hp[squad] = DAMAGE + DAMAGE / 2  # The first hit leaves 10, the second crosses 0.
	_crush(world, [first, second])
	assert_int(world.hp[squad]).is_equal(-DAMAGE / 2)
	var records: Array[PackedInt32Array] = _records(world, World.Event.CRUSHED)
	assert_int(records.size()).is_equal(1)
	assert_int(records[0][6]).is_equal(world.unit_id[second])
	assert_int(records[0][1]).is_equal(world.unit_id[squad])
	# One more pass: the victim is at hp <= 0, so it takes no hit and gives no record.
	_crush(world, [first, second])
	assert_int(world.hp[squad]).is_equal(-DAMAGE / 2)
	assert_array(_records(world, World.Event.CRUSHED)).is_empty()


func test_a_victim_already_at_zero_hp_gives_no_record() -> void:
	var world: World = _world()
	var tank: int = _add(world, 1, TANK, 5500, 5500)
	var squad: int = _add(world, 2, SQUAD, 5900, 5500)
	world.hp[squad] = 0  # Shot dead this tick by Combat.fire.
	_crush(world, [tank])
	assert_int(world.hp[squad]).is_equal(0)
	assert_array(_records(world, World.Event.CRUSHED)).is_empty()


func test_the_record_carries_the_victims_state_and_the_crushers_ids() -> void:
	var world: World = _world()
	var tank: int = _add(world, 1, TANK, 5500, 5500)
	var squad: int = _add(world, 2, SQUAD, 5900, 5500)
	world.hp[squad] = DAMAGE
	_crush(world, [tank])
	var records: Array[PackedInt32Array] = _records(world, World.Event.CRUSHED)
	assert_int(records.size()).is_equal(1)
	assert_array(Array(records[0])).is_equal(
		[World.Event.CRUSHED, world.unit_id[squad], 5900, 5500, SQUAD, 2, world.unit_id[tank], 1]
	)


func test_crush_scan_caps_the_looks() -> void:
	var world: World = _world(DAMAGE, 1)
	var tank: int = _add(world, 1, TANK, 5500, 5500)
	var one: int = _add(world, 2, SQUAD, 5900, 5500)
	var two: int = _add(world, 2, SQUAD, 5100, 5500)
	_crush(world, [tank])
	assert_int(world.stats[World.Stat.CRUSH_CHECKS]).is_equal(1)
	var hurt: int = int(world.hp[one] < SQUAD_HP) + int(world.hp[two] < SQUAD_HP)
	assert_int(hurt).is_less_equal(1)
	var wide: World = _world(DAMAGE, 16)
	var wide_tank: int = _add(wide, 1, TANK, 5500, 5500)
	_add(wide, 2, SQUAD, 5900, 5500)
	_add(wide, 2, SQUAD, 5100, 5500)
	_crush(wide, [wide_tank])
	assert_int(wide.stats[World.Stat.CRUSH_CHECKS]).is_equal(2)


func test_crush_checks_count_looks_but_not_rows_of_other_layers() -> void:
	var world: World = _world()
	var tank: int = _add(world, 1, TANK, 5500, 5500)
	_add(world, 2, SQUAD, 5900, 5500)  # A look and a hit.
	_add(world, 2, SQUAD, 6900, 5500)  # A look, out of touch.
	_add(world, 1, SQUAD, 5300, 5500)  # A look at an own row.
	_add(world, 2, JET, 5500, 5600)  # Another layer: not looked at.
	_add(world, 2, PLANE, 5500, 5400)  # Another layer: not looked at.
	_crush(world, [tank])
	assert_int(world.stats[World.Stat.CRUSH_CHECKS]).is_equal(3)


func test_a_crusher_on_the_map_edge_and_an_empty_world_do_not_fail() -> void:
	var world: World = _world()
	var tank: int = _add(world, 1, TANK, 100, 100)
	var squad: int = _add(world, 2, SQUAD, 300, 100)
	_crush(world, [tank])
	assert_int(world.hp[squad]).is_equal(SQUAD_HP - DAMAGE)
	var empty: World = _world()
	_crush(empty)
	assert_int(empty.stats[World.Stat.CRUSH_CHECKS]).is_equal(0)


## A harvester crushes on its owner's MOVE only (row 255). Its own trips have order MOVE too, so the
## harvest mode decides: every order and mode by hand, with a full step on a touched squad. The
## drive-out of a new harvester is order IDLE in SEEK. A type that does not harvest is not asked.
func test_a_harvester_crushes_only_on_its_owners_move_order() -> void:
	for harvests: bool in [true, false]:
		var world: World = _world()
		world.type_harvest[TANK] = 500 if harvests else 0
		var driver: int = _add(world, 1, TANK, 5500, 5500)
		var squad: int = _add(world, 2, SQUAD, 6000, 5500)
		var crushed: Array[Vector2i] = []
		for order: int in World.Order.values():
			for mode: int in World.HarvestMode.values():
				world.order[driver] = order
				world.harvest_mode[driver] = mode
				world.hp[squad] = SQUAD_HP
				_crush(world, [driver])
				if world.hp[squad] < SQUAD_HP:
					crushed.append(Vector2i(order, mode))
		if harvests:
			assert_array(crushed).is_equal(
				[Vector2i(World.Order.MOVE, World.HarvestMode.IDLE)] as Array[Vector2i]
			)
		else:
			assert_int(crushed.size()).is_equal(World.Order.size() * World.HarvestMode.size())


## The shipped harvester through an enemy squad that stands on its way from (3500, 7500) to the
## east: at work (its own SEEK to the ore cell), sent to that cell by its owner ("harvest here") and
## home again with a load, it touches the squad and hurts nobody; on a MOVE it runs it over, with
## one CRUSHED naming it.
func test_a_harvester_at_work_hurts_nobody_and_one_sent_past_a_squad_runs_it_over(
	impl: int, _test_parameters := _both()
) -> void:
	for case: String in ["work", "harvest", "home", "move"]:
		var world: World = HarvestWorlds.world(HarvestWorlds.grass(18, 12, [Vector2i(15, 7)]))
		assert_array(SimImpls.use(world, impl)).is_empty()
		HarvestWorlds.add_refinery(world, 1, 2, 2)
		world.ore_amount[0] = 20
		var harvester: int = HarvestWorlds.type_of(world, "harvester")
		var rifle: int = HarvestWorlds.type_of(world, "rifle_squad")
		world.type_crush_damage[harvester] = world.type_max_hp[rifle]
		world.type_crushable[rifle] = 1
		world.crush_scan = 16
		world.crush_min_step_milli = STEP
		var driver: int = HarvestWorlds.add_harvester(
			world, 1, 14500 if case == "home" else 3500, 7500
		)
		if case == "home":
			world.cargo[world.index_of(driver)] = world.type_harvest[harvester]
		var victim: int = world.unit_id[_add(world, 2, rifle, 9500, 7500)]
		if case == "home":  # Halfway on the straight line to the dock, once the harvester has its goal.
			while world.harvest_mode[world.index_of(driver)] != World.HarvestMode.RETURN:
				_step(world)
			var home: int = world.index_of(driver)
			var stands: int = world.index_of(victim)
			world.pos_x[stands] = (world.pos_x[home] + world.goal_x[home]) / 2
			world.pos_y[stands] = (world.pos_y[home] + world.goal_y[home]) / 2
		var ids: PackedInt32Array = PackedInt32Array([driver])
		var orders: Array[Command] = []
		if case == "harvest":
			orders.append(Command.harvest(1, ids, 15500, 7500))
		elif case == "move":
			orders.append(Command.move(1, ids, 15500, 7500))
		var named: Array[int] = []
		var touched: int = 0
		for _tick: int in 200:
			_step(world, orders)
			orders = []
			for record: PackedInt32Array in _records(world, World.Event.CRUSHED):
				named.append(record[6])
			var at: int = world.index_of(victim)
			if at < 0:
				break
			assert_int(world.hp[at]).override_failure_message(case).is_equal(
				world.type_max_hp[rifle]
			)
			var row: int = world.index_of(driver)
			var gap: Vector2i = Vector2i(
				world.pos_x[at] - world.pos_x[row], world.pos_y[at] - world.pos_y[row]
			)
			var reach: int = world.type_radius[rifle] + world.type_radius[harvester]
			touched += int(gap.length_squared() < reach * reach)
		if case == "move":
			assert_array(named).is_equal([driver])
		else:
			assert_array(named).override_failure_message(case).is_empty()
			assert_int(touched).override_failure_message(case).is_greater(0)
