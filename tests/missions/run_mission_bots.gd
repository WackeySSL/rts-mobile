extends SceneTree
## The entry point of scripts/run-mission-bots.sh (plan row P718): plays every mission of the
## catalog with its bot (`tests/missions/bots/<id>.tres`) through the clear harness on the
## mission's own seed and on seeds 1 to `--seeds N`, under the GDScript sim and, when the library
## loads, the native one too. One line per run, then the report JSON at `--report PATH`
## (scripts/ci/mission-report.py reads it). A mission with no bot is a run of end "no bot".
##
## Run: godot --headless --path . -s res://tests/missions/run_mission_bots.gd -- --report PATH
##      [--seeds N] [--ticks T]   (PATH is absolute; the shell script resolves it)
## Output: lines that start with "mission-bots: ", the last "mission-bots: OK, K runs" (exit 0) or
##   "mission-bots: FAILED, <what>" (exit 1); exit 2 for a bad argument. A lost or stalled run is
##   no failure here: the report says it.
## A plain script, no GdUnitTestSuite (as run_sim_smoke.gd), so run-tests.sh never runs it.

const Harness: GDScript = preload("res://tests/missions/support/mission_harness.gd")
const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const Impls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const BOTS: String = "res://tests/missions/bots/%s.tres"
const PREFIX: String = "mission-bots: "
const SEEDS: int = 2
const TICKS: int = 20 * 60 * Sim.TICK_RATE  ## The longest mission's clear cap (the finale suite).


func _initialize() -> void:
	quit(_run(OS.get_cmdline_user_args()))


func _run(args: PackedStringArray) -> int:
	var seeds: int = SEEDS
	var ticks: int = TICKS
	var report_path: String = ""
	for index: int in range(0, args.size(), 2):
		var value: String = args[index + 1] if index + 1 < args.size() else ""
		var number: bool = value.is_valid_int() and int(value) > 0
		if args[index] == "--seeds" and number:
			seeds = int(value)
		elif args[index] == "--ticks" and number:
			ticks = int(value)
		elif args[index] == "--report" and value.is_absolute_path():
			report_path = value
		else:
			printerr(
				(
					"%sbad argument '%s' (--report PATH [--seeds N] [--ticks T])"
					% [PREFIX, args[index]]
				)
			)
			return 2
	if report_path.is_empty():
		printerr(PREFIX + "--report PATH is required")
		return 2
	var impls: Array[int] = [Impls.Impl.GDSCRIPT]
	if Impls.create_kernels() != null:
		var problems: Array[String] = Smoke.impl_problems()
		if not problems.is_empty():
			print("%sFAILED, native library: %s" % [PREFIX, "; ".join(problems)])
			return 1
		impls.append(Impls.Impl.NATIVE)
	var runs: Array[Dictionary] = []
	for chapter: MissionChapterDef in MissionCatalog.load_default().chapters:
		for mission: MissionDef in chapter.missions:
			_play_mission(mission, seeds, ticks, impls, runs)
	var report: Dictionary = {
		"schema": 1,
		"commit": OS.get_environment("GITHUB_SHA") if OS.has_environment("GITHUB_SHA") else "local",
		"ticks": ticks,
		"tick_rate": Sim.TICK_RATE,
		"runs": runs,
	}
	var file: FileAccess = FileAccess.open(report_path, FileAccess.WRITE)
	if file == null:
		print("%sFAILED, cannot write the report to %s" % [PREFIX, report_path])
		return 1
	file.store_string(JSON.stringify(report, "  ") + "\n")
	file.close()
	print("%sOK, %d runs" % [PREFIX, runs.size()])
	return 0


## The runs of one mission, appended to `runs`: its own seed first, then 1 to `seeds` (each once).
func _play_mission(
	mission: MissionDef, seeds: int, ticks: int, impls: Array[int], runs: Array[Dictionary]
) -> void:
	var id: String = String(mission.id)
	if not ResourceLoader.exists(BOTS % id):
		runs.append({"mission": id, "end": "no bot", "par": mission.par_ticks})
		print("%s%s: no bot at %s" % [PREFIX, id, BOTS % id])
		return
	var bot: AiDef = load(BOTS % id) as AiDef
	var scenario: ScenarioDef = load(mission.scenario_path) as ScenarioDef
	var played: Array[int] = [mission.match_seed]
	for match_seed: int in range(1, seeds + 1):
		if not played.has(match_seed):
			played.append(match_seed)
	for match_seed: int in played:
		for impl: int in impls:
			var run: Dictionary = Harness.play(mission, scenario, bot, match_seed, ticks, impl)
			run["mission"] = id
			run["impl"] = Smoke.IMPL_NATIVE if impl == Impls.Impl.NATIVE else Smoke.IMPL_GDSCRIPT
			run["par"] = mission.par_ticks
			runs.append(run)
			print(
				(
					"%s%s seed %d %s: %s in %d ticks"
					% [PREFIX, id, match_seed, run["impl"], run["end"], run["ticks"]]
				)
			)
