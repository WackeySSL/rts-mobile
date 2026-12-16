extends GdUnitTestSuite
## The adaptive cap in a match (ADR 0069, plan row ADAPT3, test plan section 5): a Normal computer
## (player 2, Lumen Accord) adapts to player 1 on Kestrel Flats, against scripted players: a weak
## one (no controller: it keeps its start), a strong one (a Hard computer) and a turtle (no
## controller, armed buildings only). The driver hands the strength as in a Skirmish
## (`AiDriver.think_all`). Felt difficulty is Michael's AI-H1 playtest; these prove the mechanism.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")

const SEED: int = 3
const TICKS: int = 7500  # The Hard player fields its army from about tick 5000.

## What a run saw: the highest cap, the most army player 2 had, the gate breaches (an army QUEUE
## sent while the army and the queued value passed the cap) and its first wave's tick.
var _cap_max: int = 0
var _army_max: int = 0
var _breaches: int = 0
var _first_wave: int = -1


## Against the weak player the cap stays near the floor and the army under it; against the strong
## one the cap and the army grow. No army unit is ever queued past the cap.
func test_the_cap_follows_a_weak_and_a_strong_player() -> void:
	var weak: World = Smoke.world_of(SEED, Smoke.FLATS)
	_play(weak, [], _adapting("normal"), TICKS)
	var weak_cap: int = _cap_max
	var weak_army: int = _army_max
	assert_int(_breaches).is_equal(0)
	assert_int(weak_army).is_less_equal(weak_cap)
	var strong: World = Smoke.world_of(SEED, Smoke.FLATS)
	_play(strong, [Rig.opponent("fossil", "hard", 1, SEED)], _adapting("normal"), TICKS)
	assert_int(_breaches).is_equal(0)
	assert_int(_cap_max).is_greater(weak_cap)
	assert_int(_army_max).is_greater(weak_army)


## A turtle (armed buildings, no army) still meets a wave before the all-in: the floor and the
## buildings counted in keep the cap up, and the wave needs only 80 % of it.
func test_a_turtle_still_meets_a_wave_before_the_all_in() -> void:
	var world: World = Smoke.world_of(SEED, Smoke.FLATS)
	for at: Vector2i in _turrets(world):
		AiRig.give(world, 1, "defence_turret", at.x, at.y)
	var normal: AiDifficultyDef = Rig.level_of("normal")
	_play(world, [], _adapting("normal"), normal.all_in_tick - 1)
	assert_int(_breaches).is_equal(0)
	assert_int(_first_wave).is_greater_equal(normal.wave_first_tick)
	assert_int(_first_wave).is_less(normal.all_in_tick)


## Hard has the cap off: with the target set it plays exactly as with none (the same state hash).
func test_hard_with_a_target_plays_as_today() -> void:
	var hashes: Array[int] = []
	for target: int in [0, 1]:
		var world: World = Smoke.world_of(SEED, Smoke.FLATS)
		var hard: OpponentAi = Rig.opponent("renew", "hard", 2, SEED)
		hard.adapt_target = target
		_play(world, [], hard, 1500)
		hashes.append(world.state_hash())
	assert_int(hashes[1]).is_equal(hashes[0])


## Player 2 at `level` adapting to player 1.
func _adapting(level: String) -> OpponentAi:
	var ai: OpponentAi = Rig.opponent("renew", level, 2, SEED)
	ai.adapt_target = 1
	return ai


## `ticks` ticks of `others` and `adapting` thinking through the driver, as a Skirmish does, the
## sim stepping; fills the run's facts.
func _play(world: World, others: Array, adapting: OpponentAi, ticks: int) -> void:
	_cap_max = 0
	_army_max = 0
	_breaches = 0
	_first_wave = -1
	var controllers: Array[AiController] = []
	controllers.assign(others)
	controllers.append(adapting)
	var loop: MatchLoop = AiRig.loop_of(world, SEED)
	for _step: int in ticks:
		var sent: Array[Command] = []
		AiDriver.think_all(world, controllers, sent)
		_check(world, adapting, sent)
		loop.step(world, sent)
		_army_max = maxi(_army_max, SideStrength.of(world, 2).army_value)
		if _first_wave < 0 and adapting.waves > 0:
			_first_wave = world.tick


## One tick's facts: the cap, and a breach when an army QUEUE of player 2 left its army and queued
## value over the cap.
func _check(world: World, adapting: OpponentAi, sent: Array[Command]) -> void:
	var cap: int = adapting.production.adapt_cap
	_cap_max = maxi(_cap_max, cap)
	var view: PlayerView = PlayerView.of(world, 2)
	for command: Command in sent:
		if command.player_id != 2 or command.type != Command.Type.QUEUE:
			continue
		if DummyDefence.is_combat(view, command.payload[0]) and cap >= 0:
			_breaches += int(adapting.production._army_value > cap)


## Two turret sites beside player 1's Headquarters that Placement accepts.
func _turrets(world: World) -> Array[Vector2i]:
	var view: PlayerView = PlayerView.of(world, 1)
	var turret: int = AiRig.type_of(world, "defence_turret")
	var hq: Vector2i = Vector2i(-1, -1)
	for row: int in view.own_rows:
		if view.type_foot_w[view.row_type(row)] > 0:
			hq = view.row_pos(row) / PlayerView.MILLI_PER_TILE
			break
	var found: Array[Vector2i] = []
	for radius: int in range(3, 9):
		for dy: int in range(-radius, radius + 1):
			for dx: int in [-radius, radius]:
				var at: Vector2i = hq + Vector2i(dx, dy)
				if found.size() < 2 and view.placement(turret, at.x, at.y) == Placement.Reason.OK:
					found.append(at)
	return found
