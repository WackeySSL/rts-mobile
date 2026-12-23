extends GdUnitTestSuite
## Guns before other buildings (row 270, `Targeting.run`): a unit with no direct order shoots at a
## building that can shoot at it before one that cannot, at the same damage percent and in the same
## reach as ever, under both implementations. Units against buildings are decided as before; a held
## harmless building gives way to such a gun alone, a held gun to nothing in reach; an ATTACK order
## keeps its target. The kernel against the twin: native/test_targeting_lockstep_guns.gd.
## The worlds are open maps of the shipped types with the map revealed; the shooter is id 1 of
## player 1 at the middle of tile (10, 10), and every building is player 2's.

const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const Rig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const UNIT_DIR: String = "res://data/units/"
const ROSTER: Array[String] = [
	"light_tank",
	"rifle_squad",
	"heavy_tank",
	"fossil_drone",
	"power_plant",
	"vehicle_factory",
	"defence_turret",
	"fossil_aa",
]
const TARGETING: int = SimProbe.Phase.TARGETING
const IDLE: int = World.Order.IDLE
const ATTACK_MOVE: int = World.Order.ATTACK_MOVE
const AT: int = 10500
const TICKS_CAP: int = 900


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


func test_a_gun_is_taken_before_a_nearer_harmless_building(
	impl: int, _test_parameters := _both()
) -> void:
	# The plant's middle is 2.1 tiles off, the turret's 4 tiles: both in the cannon's 4.5.
	for order: int in [IDLE, ATTACK_MOVE]:
		var world: World = _world("light_tank", order, impl)
		_building(world, "power_plant", 12, 10)
		var turret: int = _building(world, "defence_turret", 10, 14)
		assert_int(Rig.target_of(world, 1)).is_equal(turret)
	# Two guns: the nearer one, wherever it stands in the rows.
	for lines: Array in [[14, 7], [7, 14]]:
		var world: World = _world("light_tank", IDLE, impl)
		_building(world, "power_plant", 12, 10)
		var guns: Array[int] = []
		for line: int in lines:
			guns.append(_building(world, "defence_turret", 10, line))
		assert_int(Rig.target_of(world, 1)).is_equal(guns[lines.find(7)])
	# Two guns at the same distance: the lower id, in whichever cell of the grid it stands.
	for lines: Array in [[14, 6], [6, 14]]:
		var world: World = _world("light_tank", IDLE, impl)
		_building(world, "power_plant", 12, 10)
		var first: int = _building(world, "defence_turret", 10, lines[0])
		_building(world, "defence_turret", 10, lines[1])
		assert_int(Rig.target_of(world, 1)).is_equal(first)


## The turret 5 tiles off: past the cannon's range (4.5), inside the acquire range (5.5). No unit
## chases a building, so it is taken only on the way to a goal within weapon range of it; a unit
## that drives elsewhere stays on the plant it can hit.
func test_a_gun_out_of_weapon_range_counts_only_on_the_way_to_it(
	impl: int, _test_parameters := _both()
) -> void:
	# Order, stance (1 holds position: weapon range only), goal line, whether the gun is taken.
	for case: Array in [
		[IDLE, 0, AT, false],
		[ATTACK_MOVE, 0, 13500, true],
		[ATTACK_MOVE, 0, 11000, true],  # Exactly the weapon range from the turret's middle.
		[ATTACK_MOVE, 0, 10999, false],
		[ATTACK_MOVE, 0, 2500, false],
		[ATTACK_MOVE, 1, 13500, false],
	]:
		var world: World = _world("light_tank", case[0], impl)
		world.stance[0] = case[1]
		world.goal_y[0] = case[2]
		var plant: int = _building(world, "power_plant", 12, 10)
		var turret: int = _building(world, "defence_turret", 10, 15)
		var want: int = turret if case[3] else plant
		assert_int(Rig.target_of(world, 1)).override_failure_message(str(case)).is_equal(want)
		world.target[0] = plant  # The same from the building it holds.
		assert_int(Rig.retarget(world, 1)).override_failure_message(str(case)).is_equal(want)
	var far: World = _world("light_tank", ATTACK_MOVE, impl)
	far.goal_y[0] = 16500
	var near: int = _building(far, "power_plant", 12, 10)
	_building(far, "defence_turret", 10, 16)  # 6 tiles: past the acquire range.
	assert_int(Rig.target_of(far, 1)).is_equal(near)


## A drone squad flies over buildings, so it chases one: an anti-air building in its acquire range
## counts wherever its order leads, and it goes for it.
func test_an_aircraft_takes_a_gun_in_its_whole_reach(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world("fossil_drone", ATTACK_MOVE, impl)
	world.goal_y[0] = 2500
	_building(world, "power_plant", 12, 10)
	var flak: int = _building(world, "fossil_aa", 10, 14)
	world.pos_y[0] = 10000  # 4.5 tiles from the flak: past its range of 4, inside its reach of 5.
	assert_int(Rig.target_of(world, 1)).is_equal(flak)
	world.prepare()
	world.tick = Rig.due_tick_for(world, 1)
	Rig.acquire(world)
	assert_int(world.nav_mode[0]).is_equal(World.NavMode.CHASE)


## A tank on its way to the turret is ordered elsewhere: it lets go of the turret it cannot hit and
## fires at the plant beside it; one that has the turret in weapon range keeps it.
func test_a_redirected_unit_lets_go_of_a_gun_it_cannot_hit(
	impl: int, _test_parameters := _both()
) -> void:
	for line: int in [15, 14]:
		var world: World = _world("light_tank", ATTACK_MOVE, impl)
		world.goal_y[0] = 13500
		var plant: int = _building(world, "power_plant", 12, 10)
		var turret: int = _building(world, "defence_turret", 10, line)
		assert_int(Rig.target_of(world, 1)).is_equal(turret)
		world.goal_y[0] = 2500
		var want: int = plant if line == 15 else turret
		for _turn: int in 3:
			assert_int(Rig.retarget(world, 1)).override_failure_message(str(line)).is_equal(want)


func test_a_gun_is_one_whose_weapon_hits_the_choosers_layer(
	impl: int, _test_parameters := _both()
) -> void:
	# The anti-air building shoots aircraft only: no gun to a tank, one to a drone squad.
	for shooter: String in ["light_tank", "fossil_drone"]:
		var world: World = _world(shooter, IDLE, impl)
		var plant: int = _building(world, "power_plant", 11, 10)
		var flak: int = _building(world, "fossil_aa", 10, 13)
		assert_int(Rig.target_of(world, 1)).override_failure_message(shooter).is_equal(
			plant if shooter == "light_tank" else flak
		)


func test_units_and_buildings_are_ranked_as_before(impl: int, _test_parameters := _both()) -> void:
	# A rifle does the same percent to a heavy tank and to a building, so the nearer one wins: a
	# gun behind the nearest tank does not pass it.
	var rifles: World = _world("rifle_squad", IDLE, impl)
	var heavy: int = rifles.add_unit(2, Worlds.type_of(rifles, "heavy_tank"), AT + 2000, AT)
	_building(rifles, "defence_turret", 10, 13)
	assert_int(Rig.target_of(rifles, 1)).is_equal(heavy)
	# A cannon does more to a tank than to a building: the tank, further off than the gun.
	var tanks: World = _world("light_tank", IDLE, impl)
	_building(tanks, "defence_turret", 10, 12)
	var enemy: int = tanks.add_unit(2, Worlds.type_of(tanks, "light_tank"), AT + 4000, AT)
	assert_int(Rig.target_of(tanks, 1)).is_equal(enemy)


func test_a_held_harmless_building_gives_way_to_a_gun_and_to_nothing_else(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world("light_tank", IDLE, impl)
	var plant: int = _building(world, "power_plant", 13, 10)
	assert_int(Rig.target_of(world, 1)).is_equal(plant)
	_building(world, "power_plant", 8, 10)  # A nearer building.
	var enemy: int = world.add_unit(2, Worlds.type_of(world, "light_tank"), AT, AT + 2000)
	assert_int(Rig.retarget(world, 1)).is_equal(plant)  # Kept, as ever, a unit beside it too.
	var turret: int = _building(world, "defence_turret", 10, 14)
	world.target[0] = plant
	assert_int(Rig.retarget(world, 1)).is_equal(turret)
	# The gun is kept: from a nearer gun, a nearer building and a unit.
	_building(world, "defence_turret", 10, 8)
	for _turn: int in 5:
		assert_int(Rig.retarget(world, 1)).is_equal(turret)
	assert_int(world.index_of(enemy)).is_greater(-1)


func test_an_attack_order_on_a_harmless_building_is_kept(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world("light_tank", IDLE, impl)
	var plant: int = _building(world, "power_plant", 13, 10)
	_building(world, "defence_turret", 10, 13)
	var order: Command = Command.attack(1, PackedInt32Array([1]), plant)
	order.tick = world.tick
	Sim.step(world, [order] as Array[Command])
	for _tick: int in 60:
		Sim.step(world, [] as Array[Command])
		assert_int(world.target[0]).is_equal(plant)


## Five tanks beside a 3x3 factory with the gun on its far side in range, idle; and five that
## attack-move from the south at a gun beside a 2x2 plant: they kill it about as fast as with an
## ATTACK order on it, and none turns from it while it stands.
func test_tanks_kill_the_gun_as_fast_as_with_an_order_and_never_turn_from_it(
	impl: int, _test_parameters := _both()
) -> void:
	for idle: bool in [true, false]:
		var ticks: Array[int] = []
		for ordered: bool in [false, true]:
			var world: World = _in(Worlds.open(28, 28, ROSTER, UNIT_DIR), impl)
			var tank: int = Worlds.type_of(world, "light_tank")
			for unit: int in 5:
				world.add_unit(1, tank, 10500 + unit * 700, 8500 if idle else 23500)
				world.hp[unit] = 1000000  # The fight is about the targets, not who lives.
			_building(world, "vehicle_factory" if idle else "power_plant", 11, 10 if idle else 11)
			var turret: int = _building(world, "defence_turret", 10, 11)
			ticks.append(_kill_time(world, turret, ordered, idle))
		assert_int(ticks[0]).override_failure_message("idle %s: %s" % [idle, ticks]).is_less_equal(
			ticks[1] * 5 / 4
		)


## The cost of the rule: a unit that holds a harmless building scans once in a period, on its own
## turn, so ten units spread as two a tick and never ten at once.
func test_units_on_a_harmless_building_scan_once_a_period_and_spread(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _in(Worlds.open(24, 24, ROSTER, UNIT_DIR), impl)
	for unit: int in 10:
		world.add_unit(1, Worlds.type_of(world, "light_tank"), 9300 + unit * 200, AT)
	var plant: int = _building(world, "power_plant", 10, 12)
	world.target.fill(plant)
	world.target[10] = 0  # The plant's own row.
	assert_int(world.retarget_period_ticks).is_equal(5)
	for _tick: int in 10:
		world.stats[World.Stat.TARGET_CANDIDATES] = 0
		Rig.acquire(world)
		# Every row is in every window: a scan looks at the ten other rows.
		assert_int(world.stats[World.Stat.TARGET_CANDIDATES]).is_equal(2 * 10)
		world.tick += 1
	for unit: int in 10:
		assert_int(world.target[unit]).is_equal(plant)


## The tick building `turret` is gone: the five tanks idle, sent there or on an ATTACK at it.
func _kill_time(world: World, turret: int, ordered: bool, idle: bool) -> int:
	var ids: PackedInt32Array = PackedInt32Array([1, 2, 3, 4, 5])
	var orders: Array[Command] = []
	if ordered:
		orders.append(Command.attack(1, ids, turret))
	elif not idle:
		orders.append(Command.attack_move(1, ids, 10500, 11500))
	for order: Command in orders:
		order.tick = world.tick
	Sim.step(world, orders)
	var on_gun: Dictionary[int, bool] = {}
	while world.tick < TICKS_CAP:
		Sim.step(world, [] as Array[Command])
		if world.index_of(turret) < 0:
			break
		for row: int in 5:
			if world.target[row] == turret:
				on_gun[row] = true
			elif not ordered:  # On an ATTACK it may fire at the plant on its way (row 279).
				assert_bool(on_gun.has(row)).is_false()  # It had the gun and turned away.
	assert_int(world.tick).is_less(TICKS_CAP)
	assert_int(on_gun.size()).is_equal(5)
	return world.tick


## A world with one `shooter` of player 1, id 1, on `order`.
func _world(shooter: String, order: int, impl: int) -> World:
	var world: World = _in(Worlds.open(24, 24, ROSTER, UNIT_DIR), impl)
	world.add_unit(1, Worlds.type_of(world, shooter), AT, AT)
	world.order[0] = order
	world.goal_x[0] = AT
	world.goal_y[0] = AT
	return world


func _building(world: World, id: String, col: int, line: int) -> int:
	return world.add_building(2, Worlds.type_of(world, id), col, line)


func _in(world: World, impl: int) -> World:
	assert_array(SimImpls.attach(world, impl, TARGETING)).is_empty()
	return world
