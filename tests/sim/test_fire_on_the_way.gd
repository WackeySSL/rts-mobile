extends GdUnitTestSuite
## Fire on the way (row 279, `Targeting.run`): a unit with an ATTACK order fires at the best enemy
## it can reach from where it is, under both implementations, while its gun is loaded again before
## the ordered target can be in range. The order goes on as if it did not: the same order, goal,
## navigation and steps, and the first shot at the ordered target on the same tick. Bombers (ammo)
## do not, and MOVE fires at nothing. The kernel against the twin:
## native/test_targeting_lockstep_way.gd. The worlds are open maps of the shipped types with the
## map revealed; the shooter is id 1 of player 1 at (6500, 10500), and its ordered target stands to
## the east.

const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const Rig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const UNIT_DIR: String = "res://data/units/"
const ROSTER: Array[String] = [
	"light_tank",
	"rifle_squad",
	"rocket_squad",
	"artillery",
	"fossil_bomber",
	"harvester",
	"power_plant",
	"defence_turret",
	"headquarters",
]
const TARGETING: int = SimProbe.Phase.TARGETING
const ATTACK: int = World.Order.ATTACK
const AT: Vector2i = Vector2i(6500, 10500)


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## The tank (range 4.5) is ordered at a plant 12 tiles off; a rifle squad stands 3 tiles beside it.
## It takes the squad on its scan turn, not before, and keeps its order, goal and navigation.
func test_a_unit_on_its_way_takes_what_it_can_reach_on_its_turn(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world("light_tank", impl)
	var plant: int = _building(world, "power_plant", 18, 10)
	var squad: int = _unit(world, "rifle_squad", AT + Vector2i(0, 3000))
	_order(world, plant)
	var turns: int = 0
	for _tick: int in world.retarget_period_ticks:
		var due: bool = Rig.is_due(world, 0)
		var before: Array[int] = _course(world)
		Rig.acquire(world)
		turns += int(due)
		assert_int(world.target[0]).is_equal(squad if turns > 0 else plant)
		assert_array(_course(world)).is_equal(before)
		world.tick += 1
	assert_int(turns).is_equal(1)


## With nothing in weapon range the locked target stays, an enemy between weapon range and acquire
## range included: the unit does not look further than it can shoot.
func test_with_nothing_in_weapon_range_the_target_is_the_ordered_one(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world("light_tank", impl)
	var plant: int = _building(world, "power_plant", 18, 10)
	_unit(world, "rifle_squad", AT + Vector2i(0, 5000))  # Range 4.5, acquire range 5.5.
	_order(world, plant)
	assert_int(Rig.target_of(world, 1)).is_equal(plant)


## Guns first (row 270), and a harmless building it fires at gives way to a gun, as for an idle one.
func test_a_gun_on_the_way_comes_before_a_nearer_building(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world("light_tank", impl)
	var goal: int = _building(world, "headquarters", 18, 9)
	var plant: int = _building(world, "power_plant", 6, 12)
	_order(world, goal)
	assert_int(Rig.target_of(world, 1)).is_equal(plant)
	var gun: int = _building(world, "defence_turret", 6, 6)
	assert_int(Rig.retarget(world, 1)).is_equal(gun)


## The ordered target is back on the tick the gun would no longer be loaded again in time for it,
## due or not: weapon range (4500) plus the drive of one reload (120 x 25). It holds in weapon range
## only.
func test_the_ordered_target_comes_back_one_reload_before_its_range(
	impl: int, _test_parameters := _both()
) -> void:
	for gap: int in [7501, 7500, 4501, 4500]:
		var world: World = _world("light_tank", impl)
		var goal: int = _unit(world, "harvester", AT + Vector2i(gap, 0))
		var squad: int = _unit(world, "rifle_squad", AT + Vector2i(0, 2000))
		_order(world, goal)
		world.target[0] = squad
		world.tick = Rig.due_tick_for(world, 1) + 1
		assert_bool(Rig.is_due(world, 0)).is_false()
		Rig.acquire(world)
		assert_int(world.target[0]).is_equal(squad if gap == 7501 else goal)
		assert_bool(world.nav_mode[0] == World.NavMode.HOLD).is_equal(gap == 4500)


## A shot on the way never makes the first one at the ordered target late: it falls on the same tick
## with somebody to fire at all the way as with nobody, for every kind of gun.
func test_the_first_shot_at_the_ordered_target_is_not_late(
	impl: int, _test_parameters := _both()
) -> void:
	for shooter: String in ["light_tank", "rocket_squad", "rifle_squad", "artillery"]:
		var first: Array[int] = []
		for passes: bool in [false, true]:
			var world: World = _world(shooter, impl)
			var plant: int = _building(world, "power_plant", 24, 10)
			for col: int in [6, 9, 12, 15, 18] if passes else []:
				# Artillery cannot hit what stands nearer than 3 tiles.
				_unit(world, "harvester", Vector2i(col * 1000, AT.y + 3600))
			_step(world, [Command.attack(1, PackedInt32Array([1]), plant)] as Array[Command])
			var others: int = 0
			var hit: int = 0
			for _tick: int in 320:
				_step(world, [] as Array[Command])
				if _shots(world) > 0 and world.target[0] == plant:
					hit = world.tick
					break
				others += _shots(world)
			first.append(hit)
			assert_bool(others > 0).override_failure_message(shooter).is_equal(passes)
		assert_int(first[0]).is_greater(0)
		assert_int(first[1]).override_failure_message(shooter).is_equal(first[0])


## A tank that fires on its way takes exactly the steps of one that has nobody to fire at, and it
## hurts the squad it passes; hold position does not change either.
func test_firing_on_the_way_costs_no_step(impl: int, _test_parameters := _both()) -> void:
	for stance: int in [0, 1]:
		var paths: Array[Array] = []
		var hurt: int = 0
		for passes: bool in [false, true]:
			var world: World = _world("light_tank", impl)
			world.stance[0] = stance
			var plant: int = _building(world, "power_plant", 20, 10)
			var squad: int = 0
			if passes:
				squad = _unit(world, "harvester", AT + Vector2i(3000, 3500))
			_step(world, [Command.attack(1, PackedInt32Array([1]), plant)] as Array[Command])
			var path: Array[Vector2i] = []
			for _tick: int in 60:
				_step(world, [] as Array[Command])
				path.append(Vector2i(world.pos_x[0], world.pos_y[0]))
				assert_array([world.order[0], world.order_target[0]]).is_equal([ATTACK, plant])
			paths.append(path)
			if passes:
				var row: int = world.index_of(squad)
				hurt = world.type_max_hp[world.type_index[row]] - world.hp[row]
		assert_array(paths[1]).is_equal(paths[0])
		assert_int(paths[0].back().x).is_greater(AT.x + 3000)
		assert_int(hurt).is_greater(0)


## A bomber keeps its bombs for the ordered target.
func test_a_bomber_keeps_the_plain_lock(impl: int, _test_parameters := _both()) -> void:
	var world: World = _world("fossil_bomber", impl)
	var plant: int = _building(world, "power_plant", 24, 10)
	_building(world, "power_plant", 6, 11)
	_unit(world, "light_tank", AT + Vector2i(0, 1000))
	_order(world, plant)
	assert_int(Rig.target_of(world, 1)).is_equal(plant)


## Artillery fires on its way too, not at what stands inside its minimum range (3000), and holds its
## fire from 13020 on (9000 plus 67 x 60).
func test_artillery_fires_on_its_way_beyond_its_minimum_range(
	impl: int, _test_parameters := _both()
) -> void:
	for gap: int in [13021, 13020]:
		var world: World = _world("artillery", impl)
		var goal: int = _unit(world, "harvester", AT + Vector2i(gap, 0))
		_unit(world, "light_tank", AT + Vector2i(0, 2900))
		_order(world, goal)
		assert_int(Rig.target_of(world, 1)).is_equal(goal)
		var tank: int = _unit(world, "light_tank", AT + Vector2i(0, 3100))
		assert_int(Rig.retarget(world, 1)).is_equal(tank if gap == 13021 else goal)


## MOVE is the retreat and fires at nothing; an order whose target is gone ends as before.
func test_a_move_fires_at_nothing_and_a_dead_target_ends_the_order(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world("light_tank", impl)
	var plant: int = _building(world, "power_plant", 18, 10)
	var squad: int = _unit(world, "rifle_squad", AT + Vector2i(0, 3000))
	_order(world, plant)
	assert_int(Rig.target_of(world, 1)).is_equal(squad)
	world.order[0] = World.Order.MOVE
	assert_int(Rig.retarget(world, 1)).is_equal(0)
	for stance: int in [0, 1]:
		_order(world, 99)  # No such unit.
		world.stance[0] = stance
		world.target[0] = squad
		world.tick = Rig.due_tick_for(world, 1) + 1
		Rig.acquire(world)
		var ends: int = World.Order.IDLE if stance == 1 else World.Order.ATTACK_MOVE
		assert_array([world.order[0], world.order_target[0], world.target[0]]).is_equal(
			[ends, 0, 0]
		)


## A new ATTACK while the row still holds the target of its last order: until its turn it keeps that
## one, which it could fire at before, and from its turn on it holds only what a scan allows (in
## weapon range and in sight). A MOVE after it clears the target in the same step, with no shot.
func test_a_new_order_leaves_no_forbidden_target_behind(
	impl: int, _test_parameters := _both()
) -> void:
	for case: String in ["in range", "out of range", "unseen"]:
		var world: World = _world("light_tank", impl)
		var plant: int = _building(world, "power_plant", 18, 10)
		var at: Vector2i = AT + Vector2i(0, 5300 if case == "out of range" else 3000)
		var old: int = _unit(world, "harvester", at)  # It never fires, so it only stands there.
		world.prepare()
		_step(world, [Command.attack(1, PackedInt32Array([1]), old)] as Array[Command])
		assert_int(world.target[0]).is_equal(old)
		while Rig.is_due(world, 0):
			_step(world, [] as Array[Command])
		if case == "unseen":
			world.fog.visible[world.cell_of(at.x, at.y)] = 0
		var turned: bool = false
		var shots: int = 0
		var order: Array[Command] = [Command.attack(1, PackedInt32Array([1]), plant)]
		for _tick: int in world.retarget_period_ticks + 1:
			turned = turned or Rig.is_due(world, 0)
			_step(world, order)
			order = [] as Array[Command]
			shots += _shots(world)
			assert_int(world.order_target[0]).is_equal(plant)
			if turned:
				assert_int(world.target[0]).override_failure_message(case).is_equal(
					old if case == "in range" else plant
				)
		assert_bool(turned).is_true()
		if case == "out of range":
			assert_int(shots).is_equal(0)
		world.cooldown[0] = 0
		var away: Command = Command.move(1, PackedInt32Array([1]), AT.x, AT.y - 4000)
		_step(world, [away] as Array[Command])
		assert_array([world.target[0], _shots(world)]).is_equal([0, 0])


## Nobody fires at what its player does not see, on the way too.
func test_an_unseen_enemy_on_the_way_is_left_alone(impl: int, _test_parameters := _both()) -> void:
	var world: World = _world("light_tank", impl)
	var plant: int = _building(world, "power_plant", 18, 10)
	_unit(world, "rifle_squad", AT + Vector2i(0, 3000))
	_order(world, plant)
	world.fog.visible[world.cell_of(AT.x, AT.y + 3000)] = 0
	assert_int(Rig.target_of(world, 1)).is_equal(plant)


## A grid with no cells (a hand-built World) finds nobody: the row falls back to the ordered target.
func test_a_grid_without_cells_gives_the_ordered_target_back(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world("light_tank", impl)
	var plant: int = _building(world, "power_plant", 18, 10)
	var squad: int = _unit(world, "rifle_squad", AT + Vector2i(0, 3000))
	_order(world, plant)
	assert_int(Rig.target_of(world, 1)).is_equal(squad)
	world.target_grid.cell_milli = 0
	world.target[0] = plant  # One it holds in reach it would keep without a scan.
	world.tick = Rig.due_tick_for(world, 1)
	Targeting.run(world)
	assert_int(world.target[0]).is_equal(plant)


## The order, the goal and the navigation of the shooter.
func _course(world: World) -> Array[int]:
	return [
		world.order[0],
		world.order_target[0],
		world.goal_x[0],
		world.goal_y[0],
		world.nav_mode[0],
		world.field[0],
	]


func _step(world: World, commands: Array[Command]) -> void:
	for command: Command in commands:
		command.tick = world.tick
	Sim.step(world, commands)


## The shots of the shooter in the last step.
func _shots(world: World) -> int:
	var found: int = 0
	for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
		found += int(world.events[at] == World.Event.SHOT and world.events[at + 1] == 1)
	return found


## Puts the shooter on an ATTACK at `id`, as the command leaves it.
func _order(world: World, id: int) -> void:
	world.prepare()
	world.order[0] = ATTACK
	world.order_target[0] = id
	world.goal_x[0] = AT.x + 9000
	world.goal_y[0] = AT.y
	world.nav_mode[0] = World.NavMode.DIRECT


func _world(shooter: String, impl: int) -> World:
	var world: World = Worlds.open(28, 24, ROSTER, UNIT_DIR)
	assert_array(SimImpls.attach(world, impl, TARGETING)).is_empty()
	world.add_unit(1, Worlds.type_of(world, shooter), AT.x, AT.y)
	return world


func _unit(world: World, id: String, at: Vector2i) -> int:
	return world.add_unit(2, Worlds.type_of(world, id), at.x, at.y)


func _building(world: World, id: String, col: int, line: int) -> int:
	return world.add_building(2, Worlds.type_of(world, id), col, line)
