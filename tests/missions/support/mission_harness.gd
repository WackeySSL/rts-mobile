extends RefCounted
## The clear and loss harness of the missions (plan row P713, ADR 0056 section 16): plays a mission
## headless to its end or a tick cap, with its bot on the local player's seat (any `AiDef`; a
## `TutorialScriptDef` is the usual one) and the `MissionDef`'s opponents on the other seats, as
## the phone would seat them. The loop is the smoke run's (`SmokeRun.run`: `AiDriver.lagged_tick`
## then `MatchLoop.step`), so a harness run, the smoke run and a match cannot drift. P718's Actions
## job reuses it on every mission. Not a test suite.
##
## A record (what `play` returns): `end` ("win", "loss" or "stall": no end before the cap),
## `ticks` (ticks played), `winner` and `seed`.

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
	var played: ScenarioDef = scenario
	if mission.local_seat > 0 and mission.local_seat != scenario.local_player:
		played = scenario.duplicate() as ScenarioDef
		played.local_player = mission.local_seat
	var local: int = played.local_player
	var world: World = World.from_scenario(
		played, DetRandom.create(match_seed, DetRandom.STREAM_SIM)
	)
	Impls.use(world, impl)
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
	var end: String = "stall"
	if world.match_end_tick > 0:
		end = "win" if world.winner == local else "loss"
	return {"end": end, "ticks": world.tick, "winner": world.winner, "seed": match_seed}


static func _controller(
	def: AiDef, level: AiDifficultyDef, player: int, match_seed: int
) -> AiController:
	return AiFactory.create(
		def, level, player, DetRandom.create(match_seed, DetRandom.STREAM_AI_BASE + player)
	)
