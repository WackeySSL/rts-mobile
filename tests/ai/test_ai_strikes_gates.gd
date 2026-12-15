extends "res://tests/ai/support/strike_suite.gd"
## The gates `AiStrikes` keeps in front of its Deep Bore (P848b): a player the sim counts as out
## sends no SUPERWEAPON (the sim's `_playing` drops it), and a second think before the first shot
## has landed sends none (the view shows nothing of a shot until then). The suite's World: player
## 1's charged Deep Bore and the enemy cluster that makes a shot.

const BORE_POINT: Vector2i = Vector2i(31500, 31500)


func test_the_view_reads_the_sims_rule_of_who_plays() -> void:
	assert_bool(_view().playing).is_true()
	_world.defeated_tick[1] = KNOWN
	assert_bool(_view().playing).is_false()
	assert_bool(Sim.playing(_world, 1)).is_false()
	assert_bool(Sim.playing(_world, 2)).is_true()


## A player past the World's per-player table (a hand-built World, or an id one too high) is not
## playing, and the rule reads no entry it lacks.
func test_a_player_past_the_table_is_not_playing() -> void:
	var size: int = _world.defeated_tick.size()
	assert_bool(Sim.playing(_world, size)).is_false()
	assert_bool(Sim.playing(_world, size - 1)).is_true()
	var bare: World = World.new()
	assert_bool(Sim.playing(bare, 0)).is_false()


## In a match of 3 or more a defeated seat may keep its Deep Bore: it sends nothing, spends no
## budget, and the sim would have dropped the shot.
func test_a_defeated_player_fires_no_strike() -> void:
	_cluster()
	_fire(READY)
	_world.defeated_tick[1] = READY
	_fire(KNOWN)
	assert_array(_out).is_empty()
	assert_int(_striker.strikes).is_equal(0)
	assert_int(_memory.commands_left).is_equal(8)
	_world.defeated_tick[1] = 0  # The same think of a player still in fires.
	_fire(KNOWN)
	assert_array(_target()).is_equal([BORE_POINT.x, BORE_POINT.y])


func test_the_sim_drops_a_defeated_players_shot() -> void:
	_cluster()
	_fire(READY)
	_fire(KNOWN)
	var shots: Array[Command] = _shots()
	_world.defeated_tick[1] = READY
	AiRig.step(_world, _loop, shots)
	assert_int(_world.dropped_commands).is_equal(1)
	assert_int(_world.strike_tick[1]).is_equal(0)


func test_a_second_think_before_the_first_shot_lands_sends_none() -> void:
	# Nothing steps the World between the thinks: the first Command has not landed (the sim
	# applies it `lag_ticks` after the think), so `own_strike_tick` is still 0 in the view.
	_cluster()
	_fire(READY)
	_fire(KNOWN)
	var sent: int = _shots().size()
	var lag: int = _view().lag_ticks
	for tick: int in range(KNOWN + 1, KNOWN + lag + 1):
		_fire(tick)
		sent += _shots().size()
	assert_int(sent).is_equal(1)
	assert_int(_striker.strikes).is_equal(1)
	# Past the lag the view is the sim's again (here, unstepped: no rupture pending), so it fires.
	_fire(KNOWN + lag + 1)
	assert_int(_shots().size()).is_equal(1)
