extends RefCounted
## The match of a crafted transpose map for the AI suites (plan row P684): the fixture's World, its
## replay loop and the computer players, as `SmokeRun.start` makes them for a scenario file. It
## lives under tests/ai because it loads the AI's shipped data, which the sim support files may
## not (test_support_frozen_scan). Not a test suite.

const Transpose: GDScript = preload("res://tests/sim/support/transpose_world.gd")
const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")


## The World of `match_seed` on the fixture, its replay loop and the controllers of `levels`, as
## `SmokeRun.start` makes them for a scenario file.
static func start(match_seed: int, levels: Array[String]) -> Dictionary:
	var made: ScenarioDef = Transpose.scenario()
	var world: World = World.from_scenario(made, DetRandom.create(match_seed, DetRandom.STREAM_SIM))
	SmokeRun.seat_income(world, levels)
	var controllers: Array[AiController] = []
	for index: int in levels.size():
		var player: int = index + 1
		var rng: DetRandom = DetRandom.create(match_seed, DetRandom.STREAM_AI_BASE + player)
		var faction: String = String(made.factions[player].id)
		var level: AiDifficultyDef = (
			load("res://data/ai/difficulty/%s.tres" % levels[index]) as AiDifficultyDef
		)
		var def: AiDef = load(SmokeRun.def_path(faction, levels[index])) as AiDef
		controllers.append(AiFactory.create(def, level, player, rng))
	return {
		"world": world,
		"loop": MatchLoop.create(null, "", match_seed, world),
		"controllers": controllers,
	}
