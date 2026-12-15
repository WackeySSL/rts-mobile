extends "res://tests/ai/support/strike_suite.gd"
## The sweep branch of `AiStrikes` (plan row P848, ADR 0062 section 8): the computer fires the map
## sweep of its space centre when the sim would take it, never otherwise, and sends at most one
## SUPERWEAPON a think, the strike first. A hand-built fossil World: the suite's Deep Bore (no enemy
## in sight, so it has no shot) and a space centre of player 1 at tile (20, 2).

const SPACE: String = "fossil_space"
const SATELLITE: StringName = &"survey_eye"
const SPACE_AT: Vector2i = Vector2i(20, 2)
const SPARE_AT: Vector2i = Vector2i(20, 8)

var _space: int = 0


## The suite's World, but with the shipped fossil roster (the arena's has no satellite research).
func before_test() -> void:
	var built: ScenarioDef = FactionRig.scenario("fossil", "fossil")
	var listed: Array[FactionDef] = [null]
	for _at: int in 2:
		listed.append(load("res://data/factions/fossil.tres") as FactionDef)
	built.factions = listed
	_world = World.from_scenario(built)
	_loop = AiRig.loop_of(_world)
	_arm_strikes("normal", 1, _side(), MIN, TESTS, 1)
	_strike = _give_strike(_side() + "_strike", 12, 2)
	_space = _give_space(SPACE_AT)
	_research()


## Player 1's space centre with its top-left tile at `at`, charged from `READY`.
func _give_space(at: Vector2i) -> int:
	var id: int = AiRig.give(_world, 1, SPACE, at.x, at.y)
	_world.ready_tick[_row_in_world(id)] = READY
	return id


## Player 1 has researched the satellite.
func _research() -> void:
	var up: int = _world.upgrade_ids.find(SATELLITE)
	assert_int(up).is_greater_equal(0)
	_world.upgrades[1] |= 1 << up


func test_the_kind_is_the_sims() -> void:
	assert_int(AiStrikes.REVEAL).is_equal(Strike.Kind.REVEAL)
	assert_int(_view().type_strike_kind[_type(SPACE)]).is_equal(Strike.Kind.REVEAL)


func test_a_charged_unlocked_space_centre_fires_the_sweep_with_the_players_command() -> void:
	_fire(READY)
	var shots: Array[Command] = _shots()
	assert_int(shots.size()).is_equal(1)
	(
		assert_array(
			[
				shots[0].player_id,
				shots[0].target_id,
				shots[0].target_x,
				shots[0].target_y,
				shots[0].payload.size()
			]
		)
		. is_equal([1, _space, 0, 0, 0])
	)
	assert_int(_striker.sweeps).is_equal(1)
	assert_int(_striker.strikes).is_equal(0)
	assert_int(_memory.commands_left).is_equal(7)


func test_the_sim_takes_the_sweep() -> void:
	_fire(READY)
	AiRig.step(_world, _loop, _shots())
	assert_int(_world.dropped_commands).is_equal(0)
	assert_array([_world.reveal_site[1], _world.reveal[1]]).is_equal([_space, Reveal.State.ON])


func test_a_second_think_before_the_first_sweep_lands_sends_none() -> void:
	# Nothing steps the World between the thinks: the first Command has not landed (the sim
	# applies it `lag_ticks` after the think), and a sweep never resets `ready_tick`.
	_fire(READY)
	var sent: int = _shots().size()
	var lag: int = _view().lag_ticks
	for tick: int in range(READY + 1, READY + lag + 1):
		_fire(tick)
		sent += _shots().size()
	assert_int(sent).is_equal(1)
	assert_int(_striker.sweeps).is_equal(1)
	# Once the Command has landed, a sweep that ended may fire again (the World is not stepped here,
	# so the sweep stands as the sim would have left it: off).
	_fire(READY + lag + 1)
	assert_int(_shots().size()).is_equal(1)


## A seat out of a match of 3 or more may keep its space centre: it sends no sweep (P848b).
func test_a_defeated_player_fires_no_sweep() -> void:
	_world.defeated_tick[1] = READY
	_fire(READY)
	assert_array(_out).is_empty()
	assert_int(_striker.sweeps).is_equal(0)
	_world.defeated_tick[1] = 0
	_fire(READY)
	assert_int(_shots().size()).is_equal(1)


func test_it_does_not_fire_before_the_building_is_complete() -> void:
	_world.build_left[_row_in_world(_space)] = 10
	_fire(READY)
	assert_array(_out).is_empty()
	_world.build_left[_row_in_world(_space)] = 0
	_fire(READY)
	assert_int(_shots().size()).is_equal(1)


func test_it_does_not_fire_before_the_satellite_is_researched() -> void:
	_world.upgrades[1] = 0
	_fire(READY)
	assert_array(_out).is_empty()
	_research()
	_fire(READY)
	assert_int(_shots().size()).is_equal(1)


func test_it_does_not_fire_while_the_space_centre_charges() -> void:
	_world.ready_tick[_row_in_world(_space)] = READY + 100
	_fire(READY)
	assert_array(_out).is_empty()
	# The stamp of the think is `tick + 1`: charged from READY + 100.
	_fire(READY + 99)
	assert_int(_shots().size()).is_equal(1)


func test_it_does_not_fire_while_the_space_centre_is_switched_off() -> void:
	_world.offline_until[_row_in_world(_space)] = READY + 100
	_fire(READY)
	assert_array(_out).is_empty()
	_fire(READY + 99)
	assert_int(_shots().size()).is_equal(1)


func test_it_does_not_fire_while_its_own_sweep_stands() -> void:
	for state: int in [Reveal.State.ON, Reveal.State.PAUSED]:
		_world.reveal_site[1] = _space
		_world.reveal[1] = state
		_fire(READY)
		assert_array(_out).override_failure_message("state %d" % state).is_empty()
	_world.reveal_site[1] = 0
	_world.reveal[1] = Reveal.State.OFF
	_fire(READY)
	assert_int(_shots().size()).is_equal(1)


func test_an_enemy_sweep_does_not_hold_it_back() -> void:
	_world.reveal_site[2] = AiRig.give(_world, 2, SPACE, 28, 28)
	_world.reveal[2] = Reveal.State.ON
	_fire(READY)
	assert_int(_shots().size()).is_equal(1)


func test_it_does_not_fire_on_low_power() -> void:
	_world.power_used[1] = _world.power_made[1] + 1
	_fire(READY)
	assert_array(_out).is_empty()
	_world.power_used[1] = _world.power_made[1]
	_fire(READY)
	assert_int(_shots().size()).is_equal(1)


func test_a_level_that_uses_no_sweep_never_fires_it() -> void:
	_arm_strikes("easy", 0, _side(), MIN, TESTS, 0)
	_fire(READY)
	assert_array(_out).is_empty()
	assert_int(_striker.sweeps).is_equal(0)
	assert_int(_memory.commands_left).is_equal(8)
	_arm_strikes("normal", 1, _side(), MIN, TESTS, 0)
	_fire(READY)
	assert_array(_out).is_empty()


func test_the_levels_files_say_who_sweeps() -> void:
	var found: Array[int] = []
	for level: String in ["easy", "normal", "hard"]:
		found.append(Rig.level_of(level).uses_sweep)
	assert_array(found).is_equal([0, 1, 1])
	assert_int(AiDifficultyDef.new().uses_sweep).is_equal(0)


func test_it_needs_a_command_in_the_budget() -> void:
	_fire(READY, 0)
	assert_array(_out).is_empty()


func test_a_pending_own_rupture_does_not_hold_the_sweep_back() -> void:
	_world.strike_tick[1] = READY + 200
	_fire(READY)
	assert_int(_shots().size()).is_equal(1)


func test_the_lowest_space_centre_is_chosen_of_two() -> void:
	var spare: int = _give_space(SPARE_AT)
	assert_bool(spare > _space).is_true()
	_fire(READY)
	var shots: Array[Command] = _shots()
	assert_int(shots.size()).is_equal(1)
	assert_int(shots[0].target_id).is_equal(_space)
	# The lowest one still charging: the spare, which is ready, fires.
	# (A think later, the first Command having landed: the guard of a sweep in flight is past.)
	_world.ready_tick[_row_in_world(_space)] = READY + 500
	_fire(READY + _view().lag_ticks + 1)
	assert_int(_shots().size()).is_equal(1)
	assert_int(_shots()[0].target_id).is_equal(spare)


func test_one_superweapon_a_think_the_strike_first_and_the_sweep_at_the_next() -> void:
	_cluster()
	_world.ready_tick[_row_in_world(_space)] = KNOWN  # The sighting at READY is too young to fire.
	_fire(READY)
	assert_array(_out).is_empty()
	_fire(KNOWN)
	var shots: Array[Command] = _shots()
	assert_int(shots.size()).is_equal(1)
	assert_int(shots[0].target_id).is_equal(_strike)
	assert_array([_striker.strikes, _striker.sweeps]).is_equal([1, 0])
	assert_int(_memory.commands_left).is_equal(7)
	# The Deep Bore is spent (charging again): the sweep goes at the next think.
	_world.ready_tick[_row_in_world(_strike)] = KNOWN + 5000
	_fire(KNOWN + 15)
	shots = _shots()
	assert_int(shots.size()).is_equal(1)
	assert_int(shots[0].target_id).is_equal(_space)
	assert_array([_striker.strikes, _striker.sweeps]).is_equal([1, 1])


func test_the_sweep_draws_no_random_number() -> void:
	var twin: DetRandom = DetRandom.create(1, DetRandom.STREAM_AI_BASE + 1)
	_fire(READY)
	assert_array(_rng.state()).is_equal(twin.state())
