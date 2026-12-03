extends Node
## The entry point of scripts/run-ai-generated.sh (plan row P697, ADR 0055 section 15): the AI on
## generated maps. For each landscape type and size, seeds 1 to N each make a map from the spec
## (`MapGen.spec_for`) through `GeneratedMatch.scenario_for`, the path P698's skirmish takes, on
## the cross template of the seed (odd seeds Kestrel Flats, even seeds its mirror, so each faction
## holds each seat), and two Normal opponents play it for `--ticks` ticks through `SmokeRun.run`
## (the loop of run-sim-smoke.sh and the phone). One line per match, then the report JSON at
## `--report PATH`: a record per match with the spec, `refused` when no map was made, smoke_run's
## record otherwise (each player with its complete `refineries` and the AI's stall answers added),
## and the rules' `problems` (`support/generated_ai_rules.gd`). scripts/ci/ai-generated-report.py
## tabulates and gates it.
##
## Run: godot --headless --path . res://tests/ai/run_generated_ai.tscn -- --report PATH
##      [--types a,b] [--sizes 48,56] [--seeds N] [--ticks T]   (PATH is absolute)
## A scene, not a `-s` script: `GeneratedMatch` draws the map's stream from the `DetRng` autoload,
## and autoloads load only with a scene.
## Output: lines that start with "ai-generated: ", the last "ai-generated: OK, K matches" (exit 0)
##   or "ai-generated: FAILED, <what>" (exit 1); exit 2 for a bad argument. A match that breaks a
##   rule is no failure here: the report says it.
## No GdUnitTestSuite: run-tests.sh never runs it, and a session never runs it (AI-vs-AI runs
## belong to GitHub Actions, CLAUDE.md, Token budget).

const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const SmokeCount: GDScript = preload("res://tests/smoke/smoke_count.gd")
const Rules: GDScript = preload("res://tests/ai/support/generated_ai_rules.gd")
const PREFIX: String = "ai-generated: "
const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
const SIZES: Array[int] = [56]
const SEEDS: int = 30
const TICKS: int = 6000
const LEVELS: Array[String] = ["normal", "normal"]


func _ready() -> void:
	get_tree().quit(_run(OS.get_cmdline_user_args()))


func _run(args: PackedStringArray) -> int:
	var types: Array[String] = TYPES.duplicate()
	var sizes: Array[int] = SIZES.duplicate()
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
		elif args[index] == "--types" and _types_ok(value):
			types.assign(Array(value.split(",")))
		elif args[index] == "--sizes" and _sizes_ok(value):
			sizes.clear()
			for size: String in value.split(","):
				sizes.append(int(size))
		else:
			printerr(
				(
					(
						"%sbad argument '%s' (--report PATH [--types a,b] [--sizes 48,56] [--seeds N]"
						+ " [--ticks T])"
					)
					% [PREFIX, args[index]]
				)
			)
			return 2
	if report_path.is_empty():
		printerr(PREFIX + "--report PATH is required")
		return 2
	var problems: Array[String] = Smoke.impl_problems()
	if not problems.is_empty():
		print("%sFAILED, native library: %s" % [PREFIX, "; ".join(problems)])
		return 1
	var matches: Array[Dictionary] = []
	for type: String in types:
		for size: int in sizes:
			for match_seed: int in range(1, seeds + 1):
				matches.append(_play(type, size, match_seed, ticks))
	var report: Dictionary = {
		"schema": 1,
		"commit": OS.get_environment("GITHUB_SHA") if OS.has_environment("GITHUB_SHA") else "local",
		"impl": Smoke.impl_name(),
		"ticks": ticks,
		"tick_rate": Sim.TICK_RATE,
		"matches": matches,
	}
	var file: FileAccess = FileAccess.open(report_path, FileAccess.WRITE)
	if file == null:
		print("%sFAILED, cannot write the report to %s" % [PREFIX, report_path])
		return 1
	file.store_string(JSON.stringify(report, "  ") + "\n")
	file.close()
	print("%sOK, %d matches" % [PREFIX, matches.size()])
	return 0


## One match: the generated map of (`type`, `size`, `match_seed`) on the seed's cross template,
## Normal against Normal for `ticks` ticks. A record with `refused` true when no map was made.
func _play(type: String, size: int, match_seed: int, ticks: int) -> Dictionary:
	var template_path: String = Smoke.scenario_path(Smoke.KIND_CROSS, match_seed)
	var template: ScenarioDef = load(template_path) as ScenarioDef
	var spec: MapSpec = MapGen.spec_for(match_seed, StringName(type), size)
	var head: Dictionary = {
		"type": type, "size": size, "seed": match_seed, "template": template_path.get_file()
	}
	var scenario: ScenarioDef = GeneratedMatch.scenario_for(template, spec)
	if scenario == null:
		head["refused"] = true
		head["problems"] = []
		print("%s%s %d seed %d: map refused" % [PREFIX, type, size, match_seed])
		return head
	var world: World = World.from_scenario(
		scenario, DetRandom.create(match_seed, DetRandom.STREAM_SIM)
	)
	Smoke.seat_income(world, LEVELS)
	Smoke.attach_impl(world)
	var loop: MatchLoop = MatchLoop.create(scenario, template_path, match_seed, world)
	var seats: Array[Dictionary] = Smoke.seats_of(template_path, LEVELS)
	var counter: SmokeCount = SmokeCount.new(seats.size())
	counter.start(world)
	var controllers: Array[AiController] = Smoke.controllers_of(match_seed, template_path, LEVELS)
	Smoke.run(world, loop, controllers, ticks, counter)
	var record: Dictionary = Smoke.record_of(
		world, match_seed, template_path, seats, controllers, counter
	)
	for index: int in controllers.size():
		var player: Dictionary = record["players"][index]
		player["refineries"] = Rules.refineries(world, index + 1)
		var army: AiArmy = controllers[index].get("army") as AiArmy
		player["stall_attacks"] = army.stall_attacks() if army != null else 0
		player["stall_scouts"] = army.stall_scouts() if army != null else 0
	record.merge(head, true)
	record["refused"] = false
	record["problems"] = Array(Rules.problems(record))
	print(
		(
			"%s%s %d seed %d: %s at tick %d, %d problems"
			% [
				PREFIX,
				type,
				size,
				match_seed,
				record["end"],
				record["ticks"],
				record["problems"].size()
			]
		)
	)
	return record


func _types_ok(value: String) -> bool:
	if value.is_empty():
		return false
	for type: String in value.split(","):
		if not TYPES.has(type):
			return false
	return true


func _sizes_ok(value: String) -> bool:
	if value.is_empty():
		return false
	for size: String in value.split(","):
		if not size.is_valid_int() or int(size) not in [48, 56, 64]:
			return false
	return true
