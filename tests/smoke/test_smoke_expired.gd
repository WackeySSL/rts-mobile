extends GdUnitTestSuite
## Smoke.expired_in and the expired count of Smoke.run (ADR 0038 section 6, the lead's note of
## 2026-11-14): a Command is expired when its units are all gone (or not the player's) or its ATTACK
## target is gone, and the smoke excuses only the ones that went in the lag tick, never one that was
## already invalid at its view tick.

const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const GhostAi: GDScript = preload("res://tests/smoke/support/ghost_ai.gd")
const TargetProbe: GDScript = preload("res://tests/smoke/support/target_probe.gd")
const KillCount: GDScript = preload("res://tests/smoke/support/kill_count.gd")
## The slot of the two-seat cases: player 1 thinks on tick 5 and player 2 on tick 6, both on the
## view of tick 5, and the slot lands on tick 7 (ADR 0065).
const SLOT_VIEW: int = 5
const NORMAL: Array[String] = ["normal", "normal"]
const GONE: int = 888888


## A World with its units, and the id of one unit of player 1 and one of player 2.
func _world() -> Dictionary:
	var world: World = Smoke.start(1, "derrick", NORMAL)["world"]
	var mine: int = -1
	var theirs: int = -1
	for row: int in world.unit_count():
		if world.owner[row] == 1 and mine < 0:
			mine = world.unit_id[row]
		if world.owner[row] == 2 and theirs < 0:
			theirs = world.unit_id[row]
	return {"world": world, "mine": mine, "theirs": theirs}


func _commands(mine: int, theirs: int) -> Dictionary:
	return {
		"alive": Command.move(1, PackedInt32Array([mine]), 10500, 4500),
		"unit_gone": Command.move(1, PackedInt32Array([GONE]), 10500, 4500),
		"not_mine": Command.stop(1, PackedInt32Array([theirs])),
		"mixed": Command.move(1, PackedInt32Array([GONE, mine]), 10500, 4500),
		"target_ok": Command.attack(1, PackedInt32Array([mine]), theirs),
		"target_gone": Command.attack(1, PackedInt32Array([mine]), GONE),
		"both_gone": Command.attack(1, PackedInt32Array([GONE]), GONE),
		"place": Command.new(),
	}


func test_expired_is_a_unit_order_with_no_unit_left_or_an_attack_on_a_gone_target() -> void:
	var setup: Dictionary = _world()
	var world: World = setup["world"]
	var named: Dictionary = _commands(setup["mine"], setup["theirs"])
	named["place"].type = Command.Type.PLACE
	var expected: Dictionary[String, bool] = {
		"alive": false,
		"unit_gone": true,
		"not_mine": true,
		"mixed": false,
		"target_ok": false,
		"target_gone": true,
		"both_gone": true,
		"place": false,
	}
	for key: String in expected:
		var one: Array[Command] = [named[key]]
		assert_int(Smoke.expired_in(world, one)).override_failure_message(key).is_equal(
			1 if expected[key] else 0
		)
	var all: Array[Command] = []
	for key: String in expected:
		all.append(named[key])
	assert_int(Smoke.expired_in(world, all)).is_equal(4)


## The expired count of a run excuses a death in the lag tick and nothing else: a controller that
## orders a unit that never existed has every Command dropped and none expired, so the whole count
## is stale.
func test_a_command_already_gone_at_its_view_tick_is_stale_not_expired() -> void:
	var setup: Dictionary = Smoke.start(1, "derrick", NORMAL)
	var world: World = setup["world"]
	var ghost: AiController = GhostAi.new()
	ghost.player_id = 1
	ghost.think_period = 5
	ghost.think_offset = 0
	var controllers: Array[AiController] = [ghost]
	var expired: int = Smoke.run(world, setup["loop"], controllers, 40)
	assert_int(expired).is_equal(0)
	assert_int(ghost.get(&"sent")).is_equal(8)
	# The thinks of ticks 0 to 35 are applied; the one of tick 35 lands at 36, inside the 40.
	assert_int(world.dropped_commands).is_equal(8)


## A waiting seat's Command whose target was alive at its view and died in the step after it (the
## slot's first step) is expired, not stale: the count reads the World of the view, not of the
## think (SEAT2-4, ADR 0065 section 12).
func test_a_waiting_seat_target_that_dies_after_its_view_is_expired() -> void:
	var found: Array[int] = _two_seats(SLOT_VIEW + 1)
	assert_array(found).is_equal([1, 1])  # [dropped, expired]: excused.


## The same Command when its target was already gone at the view tick is stale.
func test_a_waiting_seat_target_gone_before_its_view_is_stale() -> void:
	var found: Array[int] = _two_seats(SLOT_VIEW)
	assert_array(found).is_equal([1, 0])  # [dropped, expired]: counted.


## A lone seat's Command (its slot opens and lands a tick apart) keeps today's count: a target that
## dies in the lag tick is expired.
func test_a_lone_seat_target_that_dies_in_the_lag_tick_is_expired() -> void:
	var found: Array[int] = _seats(SLOT_VIEW + 1, false)
	assert_array(found).is_equal([1, 1])


func _two_seats(kill_at: int) -> Array[int]:
	return _seats(kill_at, true)


## Plays 12 ticks with player 2's probe (residue 1, `think_offset` 4) sending one ATTACK from the
## view of SLOT_VIEW on a player-1 unit that is removed after the step that leaves the World at
## `kill_at`; with `two`, a player-1 probe on residue 0 shares the slot. Returns [the World's
## dropped Commands, the run's expired count].
func _seats(kill_at: int, two: bool) -> Array[int]:
	var setup: Dictionary = Smoke.start(1, "derrick", NORMAL)
	var world: World = setup["world"]
	var ids: Dictionary = _world_ids(world)
	var probe: AiController = TargetProbe.new()
	probe.player_id = 2
	probe.think_period = 5
	probe.think_offset = 4
	probe.set(&"view_tick", SLOT_VIEW if two else SLOT_VIEW + 1)
	probe.set(&"unit_id", ids["theirs"])
	probe.set(&"target_id", ids["mine"])
	var controllers: Array[AiController] = [probe]
	if two:
		var first: AiController = TargetProbe.new()  # Sends nothing: view_tick stays -1.
		first.player_id = 1
		first.think_period = 5
		first.think_offset = 0
		controllers = [first, probe]
	var counter: RefCounted = KillCount.new()
	counter.set(&"kill_at", kill_at + (0 if two else 1))
	counter.set(&"victim", ids["mine"])
	counter.start(world)
	var dropped_before: int = world.dropped_commands
	var expired: int = Smoke.run(world, setup["loop"], controllers, 12, counter)
	assert_int(probe.get(&"sent")).is_equal(1)
	return [world.dropped_commands - dropped_before, expired]


## The last row of each player: a squad of the scenario's start, not its Headquarters, whose loss
## would end the match.
func _world_ids(world: World) -> Dictionary:
	var mine: int = -1
	var theirs: int = -1
	for row: int in world.unit_count():
		if world.owner[row] == 1:
			mine = world.unit_id[row]
		if world.owner[row] == 2:
			theirs = world.unit_id[row]
	return {"mine": mine, "theirs": theirs}
