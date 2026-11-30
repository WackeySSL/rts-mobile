extends GdUnitTestSuite
## Combat of a unit that is leaving its producer's door (plan row P794, ADR 0060 section 5): a row
## with `exit_left` above 0 is no shooter (no target, no ATTACK lock, no HOLD or CHASE writes, no
## shot) and stays a target (an enemy acquires it, and its hp drops). Its order, `order_target`,
## goal and navigation columns are left alone, so an order given during the drive runs at release.
## Both implementations (`_both()`); the lockstep is
## tests/sim/native/test_exit_targeting_lockstep.gd.

const Layers: GDScript = preload("res://tests/sim/support/layer_worlds.gd")
const Rig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const TARGETING: int = SimProbe.Phase.TARGETING
const ATTACK: int = World.Order.ATTACK
const ATTACK_MOVE: int = World.Order.ATTACK_MOVE
const IDLE: int = World.Order.IDLE
const HOLD: int = World.NavMode.HOLD
const CHASE: int = World.NavMode.CHASE
const DIRECT: int = World.NavMode.DIRECT
const NONE: int = World.NavMode.NONE


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## A duel of two guns 2000 apart (ids 1 and 2, owners 1 and 2); row 0 (id 1) is leaving.
func _duel(impl: int, leaving: int = 3) -> World:
	var world: World = Layers.duel(Layers.GUN, Layers.GUN)
	world.retarget_period_ticks = 1
	assert_array(SimImpls.attach(world, impl, TARGETING)).is_empty()
	world.exit_left[0] = leaving
	return world


func test_a_leaving_unit_acquires_nothing_and_an_enemy_acquires_it(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _duel(impl)
	world.order[0] = ATTACK_MOVE
	world.retarget_period_ticks = 1  # Every row is due on every tick.
	Rig.acquire(world)
	assert_int(world.target[0]).is_equal(0)
	assert_int(world.target[1]).is_equal(1)
	# Released: it acquires as any row.
	world.exit_left[0] = 0
	Rig.acquire(world)
	assert_int(world.target[0]).is_equal(2)


func test_a_leaving_unit_writes_no_hold_or_chase_and_keeps_its_nav(
	impl: int, _test_parameters := _both()
) -> void:
	for mode: int in [NONE, DIRECT, HOLD, CHASE]:
		var world: World = _duel(impl)
		world.order[0] = ATTACK_MOVE
		world.nav_mode[0] = mode
		world.nav_cell[0] = 7
		world.nav_next[0] = 5
		world.stall[0] = 2
		for _tick: int in 12:
			world.tick += 1
			Rig.acquire(world)
		var label: String = "mode %d" % mode
		assert_int(world.nav_mode[0]).override_failure_message(label).is_equal(mode)
		assert_int(world.nav_cell[0]).override_failure_message(label).is_equal(7)
		assert_int(world.nav_next[0]).override_failure_message(label).is_equal(5)
		assert_int(world.stall[0]).override_failure_message(label).is_equal(2)
		assert_int(world.target[0]).override_failure_message(label).is_equal(0)
		# The enemy (row 1) is not leaving and holds against it.
		assert_int(world.nav_mode[1]).override_failure_message(label).is_equal(HOLD)


func test_an_attack_order_does_not_lock_while_leaving_and_locks_at_release(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _duel(impl)
	world.order[0] = ATTACK
	world.order_target[0] = 2
	world.goal_x[0] = 1234
	world.goal_y[0] = 5678
	for _tick: int in 6:
		world.tick += 1
		Rig.acquire(world)
	assert_int(world.target[0]).is_equal(0)
	assert_int(world.order[0]).is_equal(ATTACK)
	assert_int(world.order_target[0]).is_equal(2)
	assert_int(world.goal_x[0]).is_equal(1234)
	assert_int(world.goal_y[0]).is_equal(5678)
	world.exit_left[0] = 0
	world.tick += 1
	Rig.acquire(world)
	assert_int(world.target[0]).is_equal(2)
	assert_int(world.goal_x[0]).is_equal(world.pos_x[1])


func test_a_leaving_unit_fires_nothing_and_takes_hits(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _duel(impl, 1000)
	var hp_leaver: int = world.hp[0]
	var hp_enemy: int = world.hp[1]
	# Stop at the first hit, before the leaver dies and its row leaves.
	for _tick: int in 30:
		Sim.step(world, [])
		if world.hp[0] < hp_leaver:
			break
	assert_int(world.unit_count()).is_equal(2)
	assert_int(world.hp[1]).is_equal(hp_enemy)
	assert_int(world.hp[0]).is_less(hp_leaver)


func test_two_runs_give_the_same_hash(impl: int, _test_parameters := _both()) -> void:
	var hashes: Array[String] = []
	for _run: int in 2:
		var world: World = _duel(impl, 1000)
		for _tick: int in 30:
			Sim.step(world, [])
			world.exit_left[0] = 1000
		hashes.append(world.hash_hex(world.state_hash()))
	assert_str(hashes[0]).is_equal(hashes[1])
