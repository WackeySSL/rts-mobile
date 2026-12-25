extends RefCounted
## The match behind scripts/run-sim-smoke.sh (plan rows P95 and P186, ADR 0031 sections 1 to 3):
## two computer players play a full match on Kestrel Flats (or a same-faction scenario) to the end
## or to the cap of `--ticks` ticks. Not a test suite; `run_sim_smoke.gd` is the entry point, which
## calls play() once per seed, and `test_smoke_run.gd` pins what a match and the report hold.
##
## The loop is MatchRunner's without the Node: the World comes from the scenario with the sim
## stream of the seed, every controller is `AiFactory.create(def, level, player, DetRandom.create(
## seed, STREAM_AI_BASE + player))`, and each tick is `AiDriver.lagged_tick` and then
## `MatchLoop.step` (ADR 0038 section 1), so the smoke run, the phone and the suites cannot drift.
## The implementation is AUTO: the native kernels when the library loads, else the GDScript twin
## (ADR 0013 section 3). Everything it reports is counted from the World and the controllers: no
## clock and no frame delta, so a seed gives the same record on every machine and every run.
##
## A match record (what play() returns) has these keys, all ints and strings so that it survives
## JSON: `seed`, `scenario`, `ticks` (ticks played), `end` ("victory", "draw" or "timeout"),
## `winner` (the player that won, 0 for none), `match_end_tick` (0 = still running),
## `state_hash` (16 hex digits of `World.state_hash()`), `dropped_commands`, `expired_commands` (the
## drops whose unit or target was gone, counted outside the sim by expired_in()), `spawn_refused`,
## `flow_full_ticks`, `flow_full_keys` (`SmokeCount.flow_full_keys`, P1215-1b) and `players`, one
## entry per player in player order. A player has `player`,
## `faction`, `seat`, `ai` (the AiDef id), `level`, `credits`, `units` and `buildings` (the rows
## alive at the end), `built`, `lost_units`, `lost_buildings`, `harvested`, `defeated_tick`, the
## per type maps of SmokeCount (`produced`, `free`, `lost`, `kills`, `spent`, `structures`), its
## `kills_by_layer` map, `reveals` and `research` (P254; added keys, schema 2 unchanged), the eleven
## strike keys of SmokeCount.STRIKE_KEYS (P571, ADR 0047 section 12; added keys too) and the
## controller's counters `waves`, `retreats`, `scouts`, `strikes`, `commands`, `think_work_max` and
## the three Dusk radar counts (P577c: `dusk_fires_radar_known`, `dusk_fires_radar_coverable`,
## `dusk_fires_radar_chosen`; added keys), and `closeout`, the close-out facts of
## `smoke_closeout.gd` (report only, an added key; empty for a controller that is not OpponentAi).

const Impls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const SmokeCount: GDScript = preload("res://tests/smoke/smoke_count.gd")
const SmokeCloseout: GDScript = preload("res://tests/smoke/smoke_closeout.gd")
const SmokeStandoff: GDScript = preload("res://tests/smoke/smoke_standoff.gd")

const FLATS: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const FLATS_MIRRORED: String = "res://data/scenarios/skirmish_kestrel_flats_mirrored.tres"
const FOSSIL_MIRROR: String = "res://data/scenarios/skirmish_kestrel_flats_fossil_mirror.tres"
const RENEW_MIRROR: String = "res://data/scenarios/skirmish_kestrel_flats_renew_mirror.tres"
## `--map` (P554): the map the scenario kind is played on. The other maps have the same four
## scenarios under their own file names (skirmish_<map>, _mirrored, _fossil_mirror, _renew_mirror).
## `all` rotates the maps by seed (seed mod 3), so with the `cross` kind's seed parity, six
## consecutive seeds play every map from both seats. The report names the map of the run.
const MAP_KESTREL: String = "kestrel"
const MAP_ALL: String = "all"
const MAPS: Array[String] = ["kestrel", "heron", "curlew", "highland"]
const MAP_CHOICES: Array[String] = ["kestrel", "heron", "curlew", "highland", "all"]
## The scenario file stem of each map: Kestrel Flats, Heron Fords (map_2) and Curlew Crags (map_3).
const MAP_STEMS: Dictionary[String, String] = {
	"kestrel": "skirmish_kestrel_flats",
	"heron": "skirmish_heron_fords",
	"curlew": "skirmish_curlew_crags",
	"highland": "skirmish_highland_showcase",
}
## `--landscape` and `--size` (P696): a generated map of a landscape type instead of `--map`'s fixed
## one, through `GeneratedMatch.scenario_for` (the skirmish's path) on Kestrel Flats' scenario of
## the kind as the template. The landscape ids are `--map`'s (`all` rotates them by seed); the map
## seed is `map_seed_of` the match seed, so under `cross` the seeds 2k-1 and 2k play one map from
## both seats. The size is one of the preset's (48, 56, 64).
const LANDSCAPE_TYPES: Dictionary[String, String] = {
	"kestrel": "kestrel_flats",
	"heron": "map_2",
	"curlew": "map_3",
}
const SIZE_DEFAULT: int = 56
## Loaded at run time, only with a landscape: it names `GeneratedMatch`, which names the `DetRng`
## autoload. An `-s` script's preloads compile before the autoloads exist, so a preload of it fails
## to compile; by `_initialize` they are in the tree and a `load` compiles.
const LANDSCAPE_SCRIPT: String = "res://tests/smoke/smoke_landscape.gd"
## `--scenarios`: `cross` plays the odd seeds on FLATS and the even ones on FLATS_MIRRORED, so each
## faction holds each seat in half the matches.
const KIND_CROSS: String = "cross"
const KINDS: Array[String] = ["cross", "derrick", "lumen", "fossil-mirror", "renew-mirror"]
## `--levels`: the controller of a player. `dummy` is the faction's dummy AiDef; the others are the
## faction's OpponentDef at that AiDifficultyDef.
const LEVEL_DUMMY: String = "dummy"
const LEVELS: Array[String] = ["easy", "normal", "hard", "dummy"]
const DEFAULT_LEVELS: Array[String] = ["normal", "normal"]
## The unit orders whose units may die in the lag tick (ADR 0038 section 6, REPAIR from P283,
## STANCE from P300, LAY_MINE from P295).
const _UNIT_ORDERS: Array[int] = [
	Command.Type.ATTACK_MOVE,
	Command.Type.MOVE,
	Command.Type.ATTACK,
	Command.Type.STOP,
	Command.Type.STANCE,
	Command.Type.REPAIR,
	Command.Type.LAY_MINE,
]
## The seats of players 1 and 2 (the scenarios put player 1 at the top).
const SEATS: Array[String] = ["top", "bottom"]
## Ticks per match: 15 minutes of game at 15 Hz, the longest a match may run (ADR 0031 section 1).
const TICKS: int = 13500
## The report's schema number. 2: the top-level `scenario` moved to `matches[].scenario`, and the
## run's `commit`, `impl`, `seed_start`, `levels` and `scenarios` and the per match counts joined.
const SCHEMA: int = 2
## ADR 0038 section 6: the AI's Commands land one tick after their view, so the sim may drop a few
## that went stale. A match fails when its stale drops (`dropped_commands` less `expired_commands`)
## exceed `STALE_DROP_PERCENT * C / 100` (integer division), C the sum of its players' `commands`.
## Fixed-seed suites pin exact drops and expiries instead.
const STALE_DROP_PERCENT: int = 1
const IMPL_NATIVE: String = "native"
const IMPL_GDSCRIPT: String = "gdscript"
## The prefix of every line the run prints: the shell script shows these lines and nothing else.
const PREFIX: String = "run-sim-smoke: "
const END_VICTORY: String = "victory"
const END_DRAW: String = "draw"
const END_TIMEOUT: String = "timeout"


## Plays one match from `match_seed` and returns its record. It stops after `ticks` ticks, or at
## the tick that ends the match (`match_end_tick` above 0). When a Command was dropped,
## `drops[match_seed]` is the tick of the first drop (outside the record, which keeps the schema's
## keys).
static func play(
	match_seed: int,
	ticks: int = TICKS,
	kind: String = KIND_CROSS,
	levels: Array[String] = DEFAULT_LEVELS,
	drops: Dictionary[int, int] = {},
	map: String = MAP_KESTREL,
	landscape: String = "",
	size: int = SIZE_DEFAULT
) -> Dictionary:
	var match_setup: Dictionary = start(match_seed, kind, levels, map, landscape, size)
	if match_setup.is_empty():
		return {}
	var world: World = match_setup["world"]
	var counter: SmokeCount = match_setup["counter"]
	var controllers: Array[AiController] = match_setup["controllers"]
	var watch: SmokeCloseout.Watch = SmokeCloseout.Watch.new(controllers)  # Report only (M1b).
	var seat_players: PackedInt32Array = PackedInt32Array()
	for seat: Dictionary in match_setup["seats"]:
		seat_players.append(seat["player"])
	var standoff: RefCounted = SmokeStandoff.new(controllers, seat_players)  # Report only (row 206).
	var watches: Callable = func(at: World) -> void:
		watch.each_tick(at)
		standoff.each_tick(at)
	var expired: int = run(world, match_setup["loop"], controllers, ticks, counter, watches)
	if counter.first_drop_tick >= 0:
		drops[match_seed] = counter.first_drop_tick
	var record: Dictionary = record_of(
		world, match_seed, match_setup["path"], match_setup["seats"], controllers, counter
	)
	var players: Array = record["players"]
	for index: int in players.size():
		var closeout: Dictionary = players[index]["closeout"]
		if not closeout.is_empty():
			closeout["moves"] = watch.moves(index)
			closeout["standoff"] = standoff.facts(world, index)
	record["expired_commands"] = expired
	if not landscape.is_empty():
		record["map_spec"] = match_setup["map_spec"]
	return record


## The match of `match_seed` ready to run: `path`, `world` (on the implementation AUTO picks, a
## problem of the library is a push_error, which the script's error scan fails), `loop`, `seats`,
## `controllers` and a `counter` that has read the scenario's rows. With a `landscape` (P696) the
## world is the generated map of `size` on the kind's Kestrel Flats template, `path` that template,
## and `map_spec` the map's type, seed and size; empty when no map is made.
static func start(
	match_seed: int,
	kind: String,
	levels: Array[String],
	map: String = MAP_KESTREL,
	landscape: String = "",
	size: int = SIZE_DEFAULT
) -> Dictionary:
	var path: String = scenario_path(kind, match_seed, MAP_KESTREL if landscape != "" else map)
	var world: World = null
	var loop: MatchLoop = null
	var map_spec: Dictionary = {}
	if landscape.is_empty():
		world = world_of(match_seed, path)
	else:
		var made: Dictionary = (load(LANDSCAPE_SCRIPT) as GDScript).call(
			"scenario_of", path, match_seed, landscape_type(landscape, match_seed), size
		)
		if made.is_empty():
			return {}
		var scenario: ScenarioDef = made["scenario"]
		world = World.from_scenario(scenario, DetRandom.create(match_seed, DetRandom.STREAM_SIM))
		loop = MatchLoop.create(scenario, path, match_seed, world)
		map_spec = made["map_spec"]
	seat_income(world, levels)
	var problems: Array[String] = attach_impl(world)
	if not problems.is_empty():
		push_error("run-sim-smoke: the native library is wrong: %s" % "; ".join(problems))
	var seats: Array[Dictionary] = seats_of(path, levels)
	var counter: SmokeCount = SmokeCount.new(seats.size())
	counter.start(world)
	return {
		"path": path,
		"world": world,
		"loop": loop if loop != null else loop_of(world, match_seed, path),
		"map_spec": map_spec,
		"seats": seats,
		"controllers": controllers_of(match_seed, path, levels),
		"counter": counter,
	}


## The scenario file that seed `match_seed` plays under the scenario kind `kind` on the map `map`
## (`all` picks the map of the seed).
static func scenario_path(kind: String, match_seed: int, map: String = MAP_KESTREL) -> String:
	var stem: String = String(MAP_STEMS[map_of_seed(map, match_seed)])
	var pattern: String = "res://data/scenarios/%s%s.tres"
	match kind:
		"derrick":
			return pattern % [stem, ""]
		"lumen":
			return pattern % [stem, "_mirrored"]
		"fossil-mirror":
			return pattern % [stem, "_fossil_mirror"]
		"renew-mirror":
			return pattern % [stem, "_renew_mirror"]
		_:
			return pattern % [stem, "" if match_seed % 2 == 1 else "_mirrored"]


## The map seed `match_seed` plays under the `--map` value `map`: itself, or for `all` the rotation.
static func map_of_seed(map: String, match_seed: int) -> String:
	return MAPS[match_seed % MAPS.size()] if map == MAP_ALL else map


## The landscape type (`kestrel_flats`, `map_2`, `map_3`) seed `match_seed` plays under the
## `--landscape` value `landscape`: `all` rotates as `--map all` does, by the map seed, so both
## seats of one map play the same type.
static func landscape_type(landscape: String, match_seed: int) -> String:
	return LANDSCAPE_TYPES[map_of_seed(landscape, map_seed_of(match_seed))]


## The map seed of `match_seed` under `--landscape`: seeds 2k-1 and 2k share map k, so `cross`
## plays each map from both seats.
@warning_ignore("integer_division")
static func map_seed_of(match_seed: int) -> int:
	return (match_seed + 1) / 2


## The map id (kestrel, heron or curlew) of the scenario file at `path`, "" for any other file.
static func map_of_path(path: String) -> String:
	for map: String in MAPS:
		if path.get_file().begins_with(String(MAP_STEMS[map])):
			return map
	return ""


## The implementation AUTO picks: native when the library loads, else GDScript.
static func impl_name() -> String:
	return IMPL_NATIVE if Impls.create_kernels() != null else IMPL_GDSCRIPT


## What is wrong with the native library when it is loaded (a kernels object that is no SimKernels
## or reports other phases than SimImpls.EXPECTED_PHASES); empty for GDScript and for a good
## library.
static func impl_problems() -> Array[String]:
	var problems: Array[String] = []
	var kernels: Object = Impls.create_kernels()
	if kernels == null:
		return problems
	if kernels.get_class() != "SimKernels":
		problems.append("the kernels are a %s, not a SimKernels" % kernels.get_class())
	elif kernels.phases() != Impls.expected_mask():
		problems.append(
			"the library reports phases %d, not %d" % [kernels.phases(), Impls.expected_mask()]
		)
	return problems


## Makes `world` run `impl` (default: `impl_name()`); the problems of a bad library, empty when it
## worked (the entry checks `impl_problems()` once before the first match).
static func attach_impl(world: World, impl: String = "") -> Array[String]:
	if (impl_name() if impl.is_empty() else impl) == IMPL_GDSCRIPT:
		return Impls.use(world, Impls.Impl.GDSCRIPT)
	return Impls.use(world, Impls.Impl.NATIVE)


## The World of the scenario at `path` with the sim stream of `match_seed`, as MatchRunner makes it.
static func world_of(match_seed: int, path: String = FLATS) -> World:
	var scenario: ScenarioDef = load(path) as ScenarioDef
	return World.from_scenario(scenario, DetRandom.create(match_seed, DetRandom.STREAM_SIM))


## Gives player 1, 2, ... the `income_percent` of the level's file, as MatchRunner does for an
## OpponentDef (the dummy keeps 100). Before `loop_of`, which records it in the replay.
## `dir` is where the level files are (a test points it at a temporary one).
static func seat_income(
	world: World, levels: Array[String], dir: String = "res://data/ai/difficulty"
) -> void:
	for index: int in levels.size():
		if levels[index] != LEVEL_DUMMY:
			var level: AiDifficultyDef = (
				load("%s/%s.tres" % [dir, levels[index]]) as AiDifficultyDef
			)
			WorldLoad.set_income(world, index + 1, level.income_percent)


## The loop of `world`, which `world_of(match_seed, path)` made: it records the scenario, seed and
## defs.
static func loop_of(world: World, match_seed: int, path: String = FLATS) -> MatchLoop:
	var scenario: ScenarioDef = load(path) as ScenarioDef
	return MatchLoop.create(scenario, scenario.resource_path, match_seed, world)


## The seats of the scenario at `path`, player 1 first: `player`, `faction` (the id of the player's
## FactionDef), `seat`, `ai` (the AiDef id the level gives that faction) and `level`.
static func seats_of(path: String, levels: Array[String]) -> Array[Dictionary]:
	var scenario: ScenarioDef = load(path) as ScenarioDef
	var seats: Array[Dictionary] = []
	for index: int in levels.size():
		var faction: String = String(scenario.factions[index + 1].id)
		(
			seats
			. append(
				{
					"player": index + 1,
					"faction": faction,
					"seat": SEATS[index],
					"ai": String((load(def_path(faction, levels[index])) as AiDef).id),
					"level": levels[index],
				}
			)
		)
	return seats


## The AiDef file of a computer player of `faction` at `level`.
static func def_path(faction: String, level: String) -> String:
	var kind: String = "dummy" if level == LEVEL_DUMMY else "opponent"
	return "res://data/ai/%s_%s.tres" % [kind, faction]


## The controllers of player 1, 2, ..., each with its own stream of `match_seed`, as MatchRunner
## builds them: `AiFactory.create` with the level's AiDifficultyDef (none for the dummy).
static func controllers_of(
	match_seed: int, path: String, levels: Array[String]
) -> Array[AiController]:
	var scenario: ScenarioDef = load(path) as ScenarioDef
	var controllers: Array[AiController] = []
	for index: int in levels.size():
		var player: int = index + 1
		var rng: DetRandom = DetRandom.create(match_seed, DetRandom.STREAM_AI_BASE + player)
		var faction: String = String(scenario.factions[player].id)
		var level: AiDifficultyDef = null
		if levels[index] != LEVEL_DUMMY:
			level = load("res://data/ai/difficulty/%s.tres" % levels[index]) as AiDifficultyDef
		var def: AiDef = load(def_path(faction, levels[index])) as AiDef
		controllers.append(AiFactory.create(def, level, player, rng))
	return controllers


## Steps `world` through `loop` for at most `ticks` ticks, each one `AiDriver.lagged_tick` (the AI's
## Commands of the tick before, then the thinks on this tick's views) and then `MatchLoop.step`
## (ADR 0038 section 1), and stops after the tick that ends the match. A `counter` (made and started
## by the caller) reads each step, and `each_tick` (P697: the generated-map AI runner's first-tick
## watch) is called with the World after each step; neither writes to the World.
static func run(
	world: World,
	loop: MatchLoop,
	controllers: Array[AiController],
	ticks: int,
	counter: SmokeCount = null,
	each_tick: Callable = Callable()
) -> int:
	var commands: Array[Command] = []
	var batch: AiBatch = AiBatch.new()
	var expired: int = 0
	# The expired Commands of the open slot's thinks, counted against the World of their view (ADR
	# 0065 section 12, exact since SEAT2-4): every view of a slot is of the slot's first tick, so a
	# waiting seat's think, one tick or more after its view, is checked against the ids and owners
	# of that tick, not of its own. Gone at the view is no lag's doing and stays stale; alive at the
	# view and gone at the landing is excused. They leave the count when the slot lands.
	var gone_at_view: int = 0
	var view_ids: PackedInt32Array = PackedInt32Array()
	var view_owners: PackedInt32Array = PackedInt32Array()
	while world.tick < ticks and world.match_end_tick == 0:
		var lands: bool = AiDriver.lands_at(controllers, world.tick, batch.slot_mask)
		if lands or batch.slot_mask == 0:
			# Views made this tick are of this World: the ids of a new slot's view (copies share
			# storage until the World writes).
			view_ids = world.unit_id.duplicate()
			view_owners = world.owner.duplicate()
		AiDriver.lagged_tick(world, controllers, commands, batch)
		expired += expired_in(world, commands) - (gone_at_view if lands else 0)
		if lands:
			gone_at_view = 0
		gone_at_view += expired_at(view_ids, view_owners, batch.commands)
		if counter != null:
			counter.before_step(world, commands)
		loop.step(world, commands)
		commands.clear()
		if counter != null:
			counter.after_step(world)
		if each_tick.is_valid():
			each_tick.call(world)
	return expired


## How many of `commands` the sim must drop at the start of this tick because their subject or their
## target is gone: a unit order whose units are all gone (or no longer the player's), an ATTACK
## whose target is gone (the lead's note in ADR 0038 section 6). run() subtracts the ones already
## gone at the view tick, so only a death in the lag tick is excused. The World is read as it
## stands before the step, which is the state the commands are applied to. It changes nothing and
## keeps no sim state: the count lives in the match record, outside the hash.
static func expired_in(world: World, commands: Array[Command]) -> int:
	var expired: int = 0
	for command: Command in commands:
		if _expired(world, command):
			expired += 1
	return expired


## expired_in() against a World's `ids` (its sorted `unit_id`) and `owners` as they stood at some
## tick: the Commands that were already invalid then.
static func expired_at(
	ids: PackedInt32Array, owners: PackedInt32Array, commands: Array[Command]
) -> int:
	var expired: int = 0
	for command: Command in commands:
		if _expired_in_rows(ids, owners, command):
			expired += 1
	return expired


static func _expired_in_rows(
	ids: PackedInt32Array, owners: PackedInt32Array, command: Command
) -> bool:
	if not _UNIT_ORDERS.has(command.type):
		return false
	if command.type == Command.Type.ATTACK and _row_in(ids, command.target_id) < 0:
		return true
	if command.unit_ids.is_empty():
		return false
	for id: int in command.unit_ids:
		var row: int = _row_in(ids, id)
		if row >= 0 and owners[row] == command.player_id:
			return false
	return true


static func _row_in(ids: PackedInt32Array, id: int) -> int:
	var at: int = ids.bsearch(id)
	return at if at < ids.size() and ids[at] == id else -1


static func _expired(world: World, command: Command) -> bool:
	if not _UNIT_ORDERS.has(command.type):
		return false
	if command.type == Command.Type.ATTACK and world.index_of(command.target_id) < 0:
		return true
	if command.unit_ids.is_empty():
		return false
	for id: int in command.unit_ids:
		var row: int = world.index_of(id)
		if row >= 0 and world.owner[row] == command.player_id:
			return false
	return true


## How a match ended: a winner is a "victory", an end without one a "draw", no end a "timeout".
static func end_of(world: World) -> String:
	if world.match_end_tick == 0:
		return END_TIMEOUT
	return END_VICTORY if world.winner != 0 else END_DRAW


## The record of `world` as it stands: `seats` is seats_of(path, levels), `controllers` the ones
## that played and `counter` the one that read every step.
static func record_of(
	world: World,
	match_seed: int,
	path: String,
	seats: Array[Dictionary],
	controllers: Array[AiController],
	counter: SmokeCount
) -> Dictionary:
	var players: Array[Dictionary] = []
	for index: int in seats.size():
		players.append(_player(world, seats[index], controllers[index], counter))
	return {
		"seed": match_seed,
		"scenario": path,
		"ticks": world.tick,
		"end": end_of(world),
		"winner": world.winner,
		"match_end_tick": world.match_end_tick,
		"state_hash": World.hash_hex(world.state_hash()),
		"dropped_commands": world.dropped_commands,
		"spawn_refused": world.spawn_refused,
		"flow_full_ticks": counter.flow_full_ticks,
		"flow_full_keys": counter.flow_full_keys(),
		"players": players,
	}


## The report JSON's content for the `records` of one run, in seed order, as scripts/
## run-sim-smoke.sh was asked for it. Its `status` is "failed" when failures() names a problem.
## `summary` (ADR 0031 section 4) is the merge script's, not the smoke's.
static func report(
	records: Array[Dictionary],
	requested: int,
	ticks: int = TICKS,
	seed_start: int = 1,
	levels: Array[String] = DEFAULT_LEVELS,
	kind: String = KIND_CROSS,
	map: String = MAP_KESTREL,
	landscape: String = "",
	size: int = SIZE_DEFAULT
) -> Dictionary:
	var commit: String = OS.get_environment("GITHUB_SHA")
	var data: Dictionary = {
		"schema": SCHEMA,
		"status": "ok" if failures(records).is_empty() else "failed",
		"commit": "local" if commit.is_empty() else commit,
		"impl": impl_name(),
		"ticks_per_match": ticks,
		"seed_start": seed_start,
		"matches_requested": requested,
		"levels": levels,
		"scenarios": kind,
		"map": map if landscape.is_empty() else "",
		"matches": records,
	}
	if not landscape.is_empty():
		data["landscape"] = landscape
		data["size"] = size
	return data


## The text of the report file: the JSON of `report` with sorted keys, indented, and a newline at
## the end. Equal reports give equal text.
static func report_text(report_data: Dictionary) -> String:
	return JSON.stringify(report_data, "  ") + "\n"


## Writes the report text to the file `path` (a path on the file system); false when the file
## cannot be opened.
static func write_report(path: String, report_data: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(report_text(report_data))
	file.close()
	return true


## The drops that count against the bound: `dropped_commands` less the `expired_commands` (a match
## record without the key, an older report, has none). An expired Command lost its unit or target
## during the lag tick, which is harmless; every other drop is stale (ADR 0038 section 6).
static func stale_drops(record: Dictionary) -> int:
	return int(record["dropped_commands"]) - int(record.get("expired_commands", 0))


## The most stale drops a match may have (ADR 0038 section 6): STALE_DROP_PERCENT of the
## Commands its players sent, by integer division, so a match of under 100 Commands allows none.
static func drop_limit(record: Dictionary) -> int:
	return STALE_DROP_PERCENT * _sent(record) / 100


## What is wrong with the `records` of a run, one text per problem. A match that dropped more than
## drop_limit() Commands fails: the AI's Commands are one tick stale (ADR 0038 section 6), so a few
## drops are expected and many mean an AI bug. A timeout is no failure: the gate judges it (ADR
## 0031 section 2).
static func failures(
	records: Array[Dictionary], drops: Dictionary[int, int] = {}
) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for record: Dictionary in records:
		var dropped: int = stale_drops(record)
		if dropped > drop_limit(record):
			found.append(
				(
					"seed %d: stale drops %d of %d%s"
					% [
						int(record["seed"]),
						dropped,
						_sent(record),
						_drop_text(drops, int(record["seed"]))
					]
				)
			)
	return found


## The last line of a run of `matches` matches of at most `ticks` ticks on `impl` that ended with
## the problems `failed`.
static func summary(
	records: Array[Dictionary], ticks: int, impl: String, failed: PackedStringArray
) -> String:
	if not failed.is_empty():
		return "%sFAILED, %s" % [PREFIX, "; ".join(failed)]
	var timeouts: int = 0
	for record: Dictionary in records:
		if record["end"] == END_TIMEOUT:
			timeouts += 1
	return (
		"%sOK, %d matches of at most %d ticks, impl %s, %d timeouts, stale drops within the bound"
		% [PREFIX, records.size(), ticks, impl, timeouts]
	)


## The line that the run prints for the match `number` of `total`.
static func line(
	record: Dictionary, number: int, total: int, drops: Dictionary[int, int] = {}
) -> String:
	var winner: String = "none" if int(record["winner"]) == 0 else str(record["winner"])
	var text: String = (
		(
			"%smatch %d of %d: seed %d, %s, %d ticks, %s, winner %s, hash %s, "
			+ "dropped %d, expired %d%s, flow full %d"
		)
		% [
			PREFIX,
			number,
			total,
			record["seed"],
			String(record["scenario"]).get_file().get_basename(),
			record["ticks"],
			record["end"],
			winner,
			record["state_hash"],
			record["dropped_commands"],
			record.get("expired_commands", 0),
			_drop_text(drops, int(record["seed"])),
			record["flow_full_ticks"],
		]
	)
	for player: Dictionary in record["players"]:
		text += (
			"; player %d %s %s: %d units, %d buildings, %d credits, built %d, lost %d+%d"
			% [
				player["player"],
				player["ai"],
				player["level"],
				player["units"],
				player["buildings"],
				player["credits"],
				player["built"],
				player["lost_units"],
				player["lost_buildings"],
			]
		)
	return text


## The Commands the players of `record` sent (the sum of their `commands`).
static func _sent(record: Dictionary) -> int:
	var sent: int = 0
	for player: Dictionary in record["players"]:
		sent += int(player["commands"])
	return sent


## ", the first in tick T" for a match whose first drop is in `drops`, else nothing.
static func _drop_text(drops: Dictionary[int, int], match_seed: int) -> String:
	return ", the first in tick %d" % drops[match_seed] if drops.has(match_seed) else ""


static func _player(
	world: World, seat: Dictionary, controller: AiController, counter: SmokeCount
) -> Dictionary:
	var player: int = seat["player"]
	var units: int = 0
	var buildings: int = 0
	var base_value: int = 0
	var army_value: int = 0
	for row: int in world.unit_count():
		if world.owner[row] != player:
			continue
		var type: int = world.type_index[row]
		var max_hp: int = world.type_max_hp[type]
		var value: int = (
			world.type_cost[type] * clampi(world.hp[row], 0, max_hp) / max_hp
			if max_hp > 0
			else world.type_cost[type]
		)
		if world.type_foot_w[type] > 0:
			buildings += 1
			base_value += value
		else:
			units += 1
			army_value += value if world.type_weapon[type] >= 0 else 0
	var data: Dictionary = {
		"player": player,
		"faction": seat["faction"],
		"seat": seat["seat"],
		"ai": seat["ai"],
		"level": seat["level"],
		"credits": world.credits[player],
		"units": units,
		"buildings": buildings,
		# Row 206 (report only): the buildings' and armed units' value at the end, cost scaled by
		# hp, for the summary's timeout leader (`timeout_leader_summary.gd`).
		"end_value": {"base": base_value, "army": army_value},
		"built": world.stat_built[player],
		"lost_units": world.stat_lost_units[player],
		"lost_buildings": world.stat_lost_buildings[player],
		"harvested": world.stat_harvested[player],
		"defeated_tick": world.defeated_tick[player],
		"waves": controller.waves,
		"retreats": controller.retreats,
		"scouts": controller.scouts,
		"strikes": controller.strikes,
		"commands": controller.commands,
		"think_work_max": controller.work_max,
		"dusk_fires_radar_known": controller.dusk_fires_radar_known,
		"dusk_fires_radar_coverable": controller.dusk_fires_radar_coverable,
		"dusk_fires_radar_chosen": controller.dusk_fires_radar_chosen,
	}
	data.merge(counter.player_counts(world, player))
	data["closeout"] = SmokeCloseout.facts(world, controller, player)  # Report only (close-out row).
	return data
