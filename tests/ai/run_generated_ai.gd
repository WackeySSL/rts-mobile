extends Node
## The entry point of scripts/run-ai-generated.sh (plan row P697, ADR 0055 section 15): the AI on
## generated maps. For each landscape type and size, seeds 1 to N each make a map from the spec
## (`MapGen.spec_for`) through `GeneratedMatch.scenario_for`, the path P698's skirmish takes, on
## the cross template of the seed (odd seeds Kestrel Flats, even seeds its mirror, so each faction
## holds each seat), and two Normal opponents play it for `--ticks` ticks through `SmokeRun.run`
## (the loop of run-sim-smoke.sh and the phone). One line per match, then the report JSON at
## `--report PATH`: a record per match with the spec, `refused` when no map was made, smoke_run's
## record otherwise (each player with its complete `refineries`, its first ticks, the AI's stall
## answers and its `dock_walk` added), the rules' `problems` and its `pass_tick`
## (`support/generated_ai_rules.gd`). `dock_walk` (P697g-0, report only) is the lower median over
## the side's complete refineries of the ground walk from the unload point to its nearest ore
## (`support/dock_walk.gd`, 10 a tile), taken at the bar tick (or at the end of a match that ends
## before it); -1 when the side has none.
## `--types authored` plays the control instead: the authored skirmish maps (see CONTROL).
## scripts/ci/ai-generated-report.py tabulates and gates it.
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
const DockWalk: GDScript = preload("res://tests/ai/support/dock_walk.gd")
const PREFIX: String = "ai-generated: "
const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
## The control (P697): the authored skirmish maps the AI is tuned on (Kestrel Flats, Heron Fords,
## Curlew Crags in turn by seed, `SmokeRun.MAP_ALL`), played and judged the same way, so the bar
## itself is checked. Its size is the map's.
const CONTROL: String = "authored"
const SIZES: Array[int] = [56]
const SEEDS: int = 30
const TICKS: int = 9000  ## Past the bar (7500): "never" means "not by 9000".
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
		elif args[index] == "--types" and _types_ok(value):  # The control counts as a type.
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
		# The control's maps have their own size: it plays each seed once.
		for size: int in [0] if type == CONTROL else sizes:
			for match_seed: int in range(1, seeds + 1):
				# ROW 149 PROBE: R149_SEED narrows the run to one seed (its match is unchanged).
				if _r149_seed() > 0 and match_seed != _r149_seed():
					continue
				matches.append(_play(type, size, match_seed, ticks, report_path))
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


## One match: the generated map of (`type`, `size`, `match_seed`) on the seed's cross template, or
## the control's authored map of the seed, Normal against Normal for `ticks` ticks. A record with
## `refused` true when no map was made. Each player gets its first tick of two refineries, of a
## wave and of a kill (-1 = never), read every second by the watch; the match its `pass_tick`.
func _play(type: String, size: int, match_seed: int, ticks: int, report_path: String) -> Dictionary:
	var control: bool = type == CONTROL
	var template_path: String = Smoke.scenario_path(
		Smoke.KIND_CROSS, match_seed, Smoke.MAP_ALL if control else Smoke.MAP_KESTREL
	)
	var template: ScenarioDef = load(template_path) as ScenarioDef
	var head: Dictionary = {"type": type, "seed": match_seed, "template": template_path.get_file()}
	var scenario: ScenarioDef = template
	if control:
		size = template.map_size_tiles.x
	else:
		scenario = GeneratedMatch.scenario_for(
			template, MapGen.spec_for(match_seed, StringName(type), size)
		)
	head["size"] = size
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
	var firsts: Array[Dictionary] = []
	for _index: int in controllers.size():
		(
			firsts
			. append(
				{
					"first_refineries_tick": -1,
					"first_wave_tick": -1,
					"first_kill_tick": -1,
					"dock_walk": -1,
					"dock_walked": false,
				}
			)
		)
	# ROW 149 PROBE (logging only, reads the World): lines "ai-generated: R149 ..." and r149.log.
	var probe: R149Probe = null
	if _r149_seed() > 0 and type == "kestrel_flats":
		probe = R149Probe.new(report_path.get_base_dir().path_join("r149.log"))
	var watch: Callable = func(at: World) -> void:
		if probe != null:
			probe.observe(at, controllers)
		if at.tick % Sim.TICK_RATE != 0:
			return
		for index: int in controllers.size():
			var first: Dictionary = firsts[index]
			if at.tick == Rules.BAR_TICK:
				first["dock_walk"] = DockWalk.median_of(at, index + 1)
				first["dock_walked"] = true
			if (
				int(first["first_refineries_tick"]) < 0
				and Rules.refineries(at, index + 1) >= Rules.REFINERIES
			):
				first["first_refineries_tick"] = at.tick
			if int(first["first_wave_tick"]) < 0 and controllers[index].waves > 0:
				first["first_wave_tick"] = at.tick
			if int(first["first_kill_tick"]) < 0 and Rules.kills_of(counter.kills[index + 1]) > 0:
				first["first_kill_tick"] = at.tick
	Smoke.run(world, loop, controllers, ticks, counter, watch)
	var record: Dictionary = Smoke.record_of(
		world, match_seed, template_path, seats, controllers, counter
	)
	for index: int in controllers.size():
		var first: Dictionary = firsts[index]
		if not first["dock_walked"]:
			first["dock_walk"] = DockWalk.median_of(world, index + 1)  # Ended before the bar.
		first.erase("dock_walked")
		var player: Dictionary = record["players"][index]
		player.merge(first, true)
		player["refineries"] = Rules.refineries(world, index + 1)
		var army: AiArmy = controllers[index].get("army") as AiArmy
		player["stall_attacks"] = army.stall_attacks() if army != null else 0
		player["stall_scouts"] = army.stall_scouts() if army != null else 0
	record.merge(head, true)
	if probe != null:
		probe.finish(world, record)
	record["refused"] = false
	record["problems"] = Array(Rules.problems(record))
	record["pass_tick"] = Rules.pass_tick(record)
	print(
		(
			"%s%s %d seed %d: %s at tick %d, %d problems, pass tick %d"
			% [
				PREFIX,
				type,
				size,
				match_seed,
				record["end"],
				record["ticks"],
				record["problems"].size(),
				record["pass_tick"]
			]
		)
	)
	return record


func _r149_seed() -> int:
	var value: String = OS.get_environment("R149_SEED")
	return int(value) if value.is_valid_int() else 0


func _types_ok(value: String) -> bool:
	if value.is_empty():
		return false
	for type: String in value.split(","):
		if not TYPES.has(type) and type != CONTROL:
			return false
	return true


func _sizes_ok(value: String) -> bool:
	if value.is_empty():
		return false
	for size: String in value.split(","):
		if not size.is_valid_int() or int(size) not in [48, 56, 64]:
			return false
	return true
