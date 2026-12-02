extends RefCounted
## The clear and loss harness of the missions (plan row P713, ADR 0056 section 16): plays a mission
## headless to its end or a tick cap, with its bot on the local player's seat (any `AiDef`; a
## `TutorialScriptDef` is the usual one) and the `MissionDef`'s opponents on the other seats, as
## the phone would seat them. The loop is the smoke run's (`SmokeRun.run`: `AiDriver.lagged_tick`
## then `MatchLoop.step`), so a harness run, the smoke run and a match cannot drift. P718's Actions
## job reuses it on every mission. Not a test suite.
##
## A record (what `play` returns): `end` ("win", "loss" or "stall": no end before the cap),
## `ticks` (ticks played), `winner` and `seed`. `play_logged` (P717's proof suite) adds the final
## `state_hash` and the match's `replay`, and plays either implementation.

const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")
const Impls: GDScript = preload("res://tests/sim/support/sim_impls.gd")


## Plays `scenario` (the mission's own, or a test's) with `bot` (null: the player gives no order)
## on `match_seed` for at most `ticks` ticks, under `impl` (`SimImpls.Impl`: 0 GDSCRIPT, the
## suites' default; P718's job also plays 1, NATIVE).
static func play(
	mission: MissionDef,
	scenario: ScenarioDef,
	bot: AiDef,
	match_seed: int,
	ticks: int,
	impl: int = 0
) -> Dictionary:
	var logged: Dictionary = play_logged(mission, scenario, bot, match_seed, ticks, impl)
	logged.erase("replay")
	logged.erase("state_hash")
	return logged


## `play` under `impl` (Impls.Impl: the GDScript phases or the native kernels; P717), with two
## more keys: `state_hash` (16 hex digits at the end) and `replay` (the loop's log, finished:
## its checkpoints every Replay.CHECKPOINT_PERIOD ticks and every Command the bots gave). A native
## run with no library asserts nothing here: it returns `end` "no_native", so a test fails on it.
static func play_logged(
	mission: MissionDef,
	scenario: ScenarioDef,
	bot: AiDef,
	match_seed: int,
	ticks: int,
	impl: int = Impls.Impl.GDSCRIPT
) -> Dictionary:
	var played: ScenarioDef = played_scenario(mission, scenario)
	var local: int = played.local_player
	var world: World = world_of(mission, scenario, match_seed)
	if not Impls.use(world, impl).is_empty():
		return {"end": "no_native", "ticks": 0, "winner": 0, "seed": match_seed}
	var loop: MatchLoop = MatchLoop.create(played, played.resource_path, match_seed, world)
	var controllers: Array[AiController] = []
	var seat: int = 0
	for player: int in range(1, world.player_count + 1):
		if player == local:
			if bot != null:
				controllers.append(_controller(bot, null, player, match_seed))
			continue
		if seat < mission.opponents.size() and mission.opponents[seat] != null:
			var level: AiDifficultyDef = (
				mission.opponent_levels[seat] if seat < mission.opponent_levels.size() else null
			)
			controllers.append(_controller(mission.opponents[seat], level, player, match_seed))
		seat += 1
	SmokeRun.run(world, loop, controllers, ticks)
	loop.replay.finish(world)
	var end: String = "stall"
	if world.match_end_tick > 0:
		end = "win" if world.winner == local else "loss"
	return {
		"end": end,
		"ticks": world.tick,
		"winner": world.winner,
		"seed": match_seed,
		"state_hash": World.hash_hex(world.state_hash()),
		"replay": loop.replay,
	}


## The scenario as the mission seats it: the mission's `local_seat` is the local player.
static func played_scenario(mission: MissionDef, scenario: ScenarioDef) -> ScenarioDef:
	if mission.local_seat > 0 and mission.local_seat != scenario.local_player:
		var played: ScenarioDef = scenario.duplicate() as ScenarioDef
		played.local_player = mission.local_seat
		return played
	return scenario


## A fresh World of the mission on `match_seed`, as `play` starts it (a replay plays on one).
static func world_of(mission: MissionDef, scenario: ScenarioDef, match_seed: int) -> World:
	return World.from_scenario(
		played_scenario(mission, scenario), DetRandom.create(match_seed, DetRandom.STREAM_SIM)
	)


static func _controller(
	def: AiDef, level: AiDifficultyDef, player: int, match_seed: int
) -> AiController:
	return AiFactory.create(
		def, level, player, DetRandom.create(match_seed, DetRandom.STREAM_AI_BASE + player)
	)
