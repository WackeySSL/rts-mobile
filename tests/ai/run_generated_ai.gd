extends Node
## The entry point of scripts/run-ai-generated.sh (plan row P697, ADR 0055 section 15): the AI on
## generated maps. For each landscape type and size, seeds 1 to N each make a map from the spec
## (`MapGen.spec_for`) through `GeneratedMatch.scenario_for`, the path P698's skirmish takes, on
## the cross template of the seed (odd seeds Kestrel Flats, even seeds its mirror, so each faction
## holds each seat), and two Normal opponents play it for `--ticks` ticks through `SmokeRun.run`
## (the loop of run-sim-smoke.sh and the phone). One line per match, then the report JSON at
## `--report PATH`: a record per match with the spec, `refused` when no map was made, smoke_run's
## record otherwise (each player with its complete `refineries`, its first ticks and the AI's stall
## answers added), the rules' `problems` and its `pass_tick` (`support/generated_ai_rules.gd`).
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
## P697c (a): the tick the trip columns read the harvested credits at.
const TRIP_HARVEST_TICK: int = 4500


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


## One match: the generated map of (`type`, `size`, `match_seed`) on the seed's cross template, or
## the control's authored map of the seed, Normal against Normal for `ticks` ticks. A record with
## `refused` true when no map was made. Each player gets its first tick of two refineries, of a
## wave and of a kill (-1 = never), read every second by the watch; the match its `pass_tick`.
func _play(type: String, size: int, match_seed: int, ticks: int) -> Dictionary:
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
					"trip_tenths": -1,
					"trip_route": -1,
					"dock_away": -1,
					"harvested_4500": -1,
				}
			)
		)
	var watch: Callable = func(at: World) -> void:
		if at.tick % Sim.TICK_RATE != 0:
			return
		for index: int in controllers.size():
			var first: Dictionary = firsts[index]
			if (
				int(first["first_refineries_tick"]) < 0
				and Rules.refineries(at, index + 1) >= Rules.REFINERIES
			):
				first["first_refineries_tick"] = at.tick
			if int(first["first_wave_tick"]) < 0 and controllers[index].waves > 0:
				first["first_wave_tick"] = at.tick
			if int(first["first_kill_tick"]) < 0 and Rules.kills_of(counter.kills[index + 1]) > 0:
				first["first_kill_tick"] = at.tick
			if int(first["trip_tenths"]) < 0:
				first.merge(_trip(at, index + 1), true)
			if at.tick == TRIP_HARVEST_TICK:
				first["harvested_4500"] = at.stat_harvested[index + 1]
	Smoke.run(world, loop, controllers, ticks, counter, watch)
	var record: Dictionary = Smoke.record_of(
		world, match_seed, template_path, seats, controllers, counter
	)
	for index: int in controllers.size():
		var player: Dictionary = record["players"][index]
		player.merge(firsts[index], true)
		player["refineries"] = Rules.refineries(world, index + 1)
		var army: AiArmy = controllers[index].get("army") as AiArmy
		player["stall_attacks"] = army.stall_attacks() if army != null else 0
		player["stall_scouts"] = army.stall_scouts() if army != null else 0
	record.merge(head, true)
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


## P697c (a), the trip of `player`'s first complete refinery, once it stands ({} before): the
## straight distance from its dock point (`Harvest._dock`, the P697e fallback included) to the
## nearest ore cell of the player's kind in tenths of a tile, the ground walk there for the
## harvester's move class (8-neighbour steps, 10 straight and 14 diagonal, -1 when no way), and
## whether the dock faces away from that cell (1: the dock's side and the cell lie on opposite
## sides of the footprint's centre).
@warning_ignore("integer_division")
static func _trip(world: World, player: int) -> Dictionary:
	var refinery: int = -1
	var tanker: int = -1
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if world.owner[row] != player:
			continue
		var docked: bool = world.type_dock_x[type] != 0 or world.type_dock_y[type] != 0
		if refinery < 0 and docked and world.build_left[row] == 0:
			refinery = row
		if tanker < 0 and world.type_harvest[type] > 0:
			tanker = type
	if refinery < 0 or tanker < 0:
		return {}
	var move_class: int = world.type_move_class[tanker]
	var kind: int = world.type_harvest_kind[tanker]
	var dock: Vector2i = Harvest._dock(world, refinery, move_class)
	var cols: int = world.map_cols
	var best: int = -1
	var best_d2: int = 0
	for index: int in world.ore_cell.size():
		if world.ore_mixed != 0 and world.ore_kind[index] != kind:
			continue
		var cell: int = world.ore_cell[index]
		var dx: int = cell % cols * 1000 + 500 - dock.x
		var dy: int = cell / cols * 1000 + 500 - dock.y
		if best < 0 or dx * dx + dy * dy < best_d2:
			best = cell
			best_d2 = dx * dx + dy * dy
	if best < 0:
		return {}
	var origin: Vector2i = world.footprint_origin(refinery)
	var wide: int = world.type_foot_w[world.type_index[refinery]]
	var centre: Vector2i = origin * 1000 + Vector2i(wide * 500, wide * 500)
	var to_dock: Vector2i = dock - centre
	var to_ore: Vector2i = Vector2i(best % cols * 1000 + 500, best / cols * 1000 + 500) - centre
	var away: int = 1 if to_dock.x * to_ore.x + to_dock.y * to_ore.y < 0 else 0
	return {
		"trip_tenths": int(round(sqrt(float(best_d2)) / 100.0)),
		"trip_route": _route(world, dock / 1000, best, move_class),
		"dock_away": away,
	}


## The 8-neighbour ground walk from `from` (a tile) to the cell `goal` for `move_class` (10 a
## straight step, 14 a diagonal one, no corner cutting past a blocked tile), -1 when no way.
@warning_ignore("integer_division")
static func _route(world: World, from: Vector2i, goal: int, move_class: int) -> int:
	var cols: int = world.map_cols
	var cells: int = cols * world.map_rows
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(cells)
	dist.fill(-1)
	var start: int = from.y * cols + from.x
	dist[start] = 0
	var open: Array[int] = [start]
	while not open.is_empty():
		var at: int = open[0]
		var at_d: int = dist[at]
		for other: int in open:
			if dist[other] < at_d:
				at = other
				at_d = dist[other]
		open.erase(at)
		if at == goal:
			return at_d
		var x: int = at % cols
		var y: int = at / cols
		for step: Vector2i in [
			Vector2i(1, 0),
			Vector2i(-1, 0),
			Vector2i(0, 1),
			Vector2i(0, -1),
			Vector2i(1, 1),
			Vector2i(1, -1),
			Vector2i(-1, 1),
			Vector2i(-1, -1)
		]:
			var nx: int = x + step.x
			var ny: int = y + step.y
			if nx < 0 or ny < 0 or nx >= cols or ny >= world.map_rows:
				continue
			var next: int = ny * cols + nx
			if next != goal and not world.is_passable(next, move_class):
				continue
			if step.x != 0 and step.y != 0:
				if not world.is_passable(y * cols + nx, move_class):
					continue
				if not world.is_passable(ny * cols + x, move_class):
					continue
			var cost: int = at_d + (14 if step.x != 0 and step.y != 0 else 10)
			if dist[next] < 0 or cost < dist[next]:
				if dist[next] < 0:
					open.append(next)
				dist[next] = cost
	return -1
