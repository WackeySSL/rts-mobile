class_name MatchSetup
extends RefCounted
## Everything a menu start decides about a match (plan P513, ADR 0042): the scenario, the seed, the
## local seat and side, the computer opponents with their levels, the starting-credits bonus, the
## map, the lesson and the mission. `apply(runner)` writes the fields of a new MatchRunner before
## it enters the tree (what `DevRoutes.open_main_with` wrote before); `to_dict` and `from_dict`
## carry it into the resume file. Not sim state: the sim reads none of it, and the seed only
## reaches it through the runner's `match_seed` (DetRng streams, never randi/randf).

## 2 added `mission_id` (P708, ADR 0056 section 13); a version-1 dictionary reads as no mission.
## 3 added `map_spec` (P695b, ADR 0055 section 12); versions 1 and 2 read as a fixed map.
const VERSION: int = 3
const KEY_VERSION: String = "version"
const KEY_SCENARIO: String = "scenario"
const KEY_SEED: String = "seed"
const KEY_SEAT: String = "local_seat"
const KEY_SIDE: String = "local_side"
const KEY_OPPONENTS: String = "opponents"
const KEY_LEVELS: String = "levels"
const KEY_FIRST: String = "first_opponent"
const KEY_BONUS: String = "bonus_starting_credits"
const KEY_MAP: String = "map_id"
const KEY_LESSON: String = "lesson_id"
const KEY_MISSION: String = "mission_id"
const KEY_MAP_SPEC: String = "map_spec"
## The keys of the saved spec; an empty dictionary under `KEY_MAP_SPEC` is a fixed map.
const SPEC_VERSION: String = "version"
const SPEC_SEED: String = "seed"
const SPEC_TYPE: String = "type"
const SPEC_SIZE: String = "size"
const SPEC_PLAYERS: String = "players"
## The bound of every saved int: a corrupt file cannot hold a huge value.
const LIMIT: int = 1000000000
## Only project files load from a saved path (a resume file is data, not a way to reach `user://`).
const PATH_PREFIX: String = "res://"

var scenario_path: String = "":
	set(value):
		scenario_path = value
		_scenario = null
var match_seed: int = 1
## Local player id; 0 keeps the scenario's own `local_player`. The runner reads the seat from the
## scenario, so `apply` refuses any other value until a later row supports other seats.
var local_seat: int = 0
## The side the player plays; 0 when the scenario decides. `apply` refuses any other value until a
## later row supports choosing a side.
var local_side: int = 0
## Entries may be null (a seat the computer leaves empty), as `MatchRunner.opponents` allows.
var opponents: Array[AiDef] = []
var opponent_levels: Array[AiDifficultyDef] = []
var first_opponent: int = MatchRunner.FIRST_OPPONENT
## Credits added at the start by the Phase 6 offer, carried and saved here; `apply` hands it to the
## runner, and the sim clamps it to `RulesDef.bonus_credits_max` (plan P512).
var bonus_starting_credits: int = 0
var map_id: StringName = &""
var lesson_id: StringName = &""
## The `MissionDef` id of a mission start; a mission, like a lesson, is never resumed (ADR 0056
## question 10 B) and keeps its seed on a restart.
var mission_id: StringName = &""
## The generated map of a skirmish (ADR 0055 section 12), or null for the fixed `scenario_path`
## map (tutorials, missions, dev routes). `scenario_path` stays the template of the side pairing.
## A restart keeps it (the same map again) with a fresh match seed.
var map_spec: MapSpec = null

var _scenario: ScenarioDef


## The scenario of `scenario_path`, loaded once per path; null when the path names no ScenarioDef.
func scenario() -> ScenarioDef:
	if _scenario == null and ResourceLoader.exists(scenario_path):
		_scenario = load(scenario_path) as ScenarioDef
	return _scenario


## Writes the runner's fields (the arrays are copies); the runner starts its match in its own
## `_ready`, so this runs before the scene enters the tree. Nothing is written and an error comes
## back when the scenario is missing (ERR_FILE_NOT_FOUND) or a seat or side other than the
## scenario's is asked for (ERR_UNAVAILABLE).
func apply(runner: MatchRunner) -> Error:
	var loaded: ScenarioDef = scenario()
	if loaded == null:
		return ERR_FILE_NOT_FOUND
	if (local_seat != 0 and local_seat != loaded.local_player) or local_side != 0:
		return ERR_UNAVAILABLE
	runner.scenario = loaded
	runner.map_spec = map_spec
	runner.match_seed = match_seed
	runner.opponents = opponents.duplicate()
	runner.opponent_levels = opponent_levels.duplicate()
	runner.first_opponent = first_opponent
	runner.bonus_seat = local_seat if local_seat != 0 else loaded.local_player
	# A lesson never takes the grant, and a seat a computer plays (AI-vs-AI) never gets it.
	var granted: bool = lesson_id == &"" and not _is_ai_seat(runner.bonus_seat)
	runner.bonus_credits = bonus_starting_credits if granted else 0
	# ADR 0069 section 3: the computer adapts to the human seat in a Skirmish only.
	var skirmish: bool = not restarts_only() and not _is_ai_seat(runner.bonus_seat)
	runner.adapt_target = runner.bonus_seat if skirmish else 0
	runner.rescue_seat = runner.bonus_seat if skirmish else 0  # Easy only (plan row 238).
	return OK


## A lesson or a mission: it restarts with its own seed and is never resumed.
func restarts_only() -> bool:
	return lesson_id != &"" or mission_id != &""


## Whether a non-null entry of `opponents` plays `seat` (entry i plays `first_opponent` + i).
func _is_ai_seat(seat: int) -> bool:
	var index: int = seat - first_opponent
	return index >= 0 and index < opponents.size() and opponents[index] != null


func to_dict() -> Dictionary:
	var opponent_paths: Array[String] = []
	for def: AiDef in opponents:
		opponent_paths.append(def.resource_path if def != null else "")
	var level_paths: Array[String] = []
	for level: AiDifficultyDef in opponent_levels:
		level_paths.append(level.resource_path if level != null else "")
	return {
		KEY_VERSION: VERSION,
		KEY_SCENARIO: scenario_path,
		KEY_SEED: match_seed,
		KEY_SEAT: local_seat,
		KEY_SIDE: local_side,
		KEY_OPPONENTS: opponent_paths,
		KEY_LEVELS: level_paths,
		KEY_FIRST: first_opponent,
		KEY_BONUS: bonus_starting_credits,
		KEY_MAP: String(map_id),
		KEY_LESSON: String(lesson_id),
		KEY_MISSION: String(mission_id),
		KEY_MAP_SPEC: _spec_dict(map_spec),
	}


## The setup of `data`, or null when it is malformed: not a dictionary, an unknown version, a
## missing or wrongly typed key, an out-of-range int (the seat and the first opponent against the
## scenario's players), more levels than opponents, or a path that is not a `res://` scenario, AI
## def or level ("" or null in a list is a null entry). Whole numbers that came back as floats
## are accepted. Version 1 has no `mission_id` key and reads as no mission; versions 1 and 2 have
## no `map_spec` and read as a fixed map, and version 3 requires the key, empty or well formed: a
## seed outside 0 to 2^31 - 1, a type with no preset, a size or player count out of range or a
## missing field is refused. Another generator version is well formed (as in `Replay`); the start
## and the restore refuse it through `GeneratedMatch.problems`, so a stale file is not "corrupt".
static func from_dict(data: Variant) -> MatchSetup:
	if not (data is Dictionary):
		return null
	var dict: Dictionary = data
	for key: String in [
		KEY_VERSION,
		KEY_SCENARIO,
		KEY_SEED,
		KEY_SEAT,
		KEY_SIDE,
		KEY_OPPONENTS,
		KEY_LEVELS,
		KEY_FIRST,
		KEY_BONUS,
		KEY_MAP,
		KEY_LESSON
	]:
		if not dict.has(key):
			return null
	var numbers: Array[int] = [
		_int_in(dict[KEY_VERSION], 0, LIMIT),
		_int_in(dict[KEY_SEED], 0, DetRandom.SEED_MASK),
		_int_in(dict[KEY_SEAT], 0, LIMIT),
		_int_in(dict[KEY_SIDE], 0, LIMIT),
		_int_in(dict[KEY_FIRST], 1, LIMIT),
		_int_in(dict[KEY_BONUS], 0, LIMIT),
	]
	if numbers.has(-1) or numbers[0] < 1 or numbers[0] > VERSION:
		return null
	if numbers[0] >= 2 and not dict.get(KEY_MISSION) is String:
		return null
	var spec: MapSpec = null
	if numbers[0] >= 3:
		if not dict.get(KEY_MAP_SPEC) is Dictionary:
			return null
		if not (dict[KEY_MAP_SPEC] as Dictionary).is_empty():
			spec = _spec_of(dict[KEY_MAP_SPEC] as Dictionary)
			if spec == null:
				return null
	for key: String in [KEY_SCENARIO, KEY_MAP, KEY_LESSON]:
		if not dict[key] is String:
			return null
	if not (dict[KEY_OPPONENTS] is Array and dict[KEY_LEVELS] is Array):
		return null
	var setup: MatchSetup = MatchSetup.new()
	setup.scenario_path = dict[KEY_SCENARIO]
	if not setup.scenario_path.begins_with(PATH_PREFIX) or setup.scenario() == null:
		return null
	var players: int = _player_count(setup.scenario())
	if numbers[2] > players or numbers[4] > players:
		return null
	if (dict[KEY_LEVELS] as Array).size() > (dict[KEY_OPPONENTS] as Array).size():
		return null
	setup.match_seed = numbers[1]
	setup.local_seat = numbers[2]
	setup.local_side = numbers[3]
	setup.first_opponent = numbers[4]
	setup.bonus_starting_credits = numbers[5]
	setup.map_id = StringName(dict[KEY_MAP] as String)
	setup.lesson_id = StringName(dict[KEY_LESSON] as String)
	setup.mission_id = StringName(dict.get(KEY_MISSION, "") as String)
	setup.map_spec = spec
	for path: Variant in dict[KEY_OPPONENTS] as Array:
		var def: Resource = _load_entry(path)
		if def == null and not _is_empty(path):
			return null
		if def != null and not def is AiDef:
			return null
		setup.opponents.append(def as AiDef)
	for path: Variant in dict[KEY_LEVELS] as Array:
		var level: Resource = _load_entry(path)
		if level == null and not _is_empty(path):
			return null
		if level != null and not level is AiDifficultyDef:
			return null
		setup.opponent_levels.append(level as AiDifficultyDef)
	return setup


## `spec` as the saved dictionary; empty for a fixed map.
static func _spec_dict(spec: MapSpec) -> Dictionary:
	if spec == null:
		return {}
	return {
		SPEC_VERSION: spec.version,
		SPEC_SEED: spec.map_seed,
		SPEC_TYPE: String(spec.type),
		SPEC_SIZE: spec.size,
		SPEC_PLAYERS: spec.players,
	}


## The spec of a saved dictionary, or null when a field is missing, out of range or not a type
## that has a preset (the ranges are `Replay`'s).
static func _spec_of(raw: Dictionary) -> MapSpec:
	for key: String in [SPEC_VERSION, SPEC_SEED, SPEC_TYPE, SPEC_SIZE, SPEC_PLAYERS]:
		if not raw.has(key):
			return null
	var numbers: Array[int] = [
		_int_in(raw[SPEC_VERSION], 1, LIMIT),
		_int_in(raw[SPEC_SEED], 0, Replay.MAP_SEED_MAX),
		_int_in(raw[SPEC_SIZE], Replay.MAP_SIZE_MIN, Replay.MAP_SIZE_MAX),
		_int_in(raw[SPEC_PLAYERS], 1, Replay.MAP_PLAYERS_MAX),
	]
	if numbers.has(-1) or not raw[SPEC_TYPE] is String:
		return null
	var type: StringName = StringName(raw[SPEC_TYPE] as String)
	if GeneratedMatch.preset_of(type) == null:
		return null
	var spec: MapSpec = MapSpec.make(numbers[0], numbers[1], type, numbers[2])
	spec.players = numbers[3]
	return spec


## The players of a scenario: `player_count`, or its highest spawn owner when that is 0.
static func _player_count(scenario_def: ScenarioDef) -> int:
	var highest: int = scenario_def.player_count
	if highest <= 0:
		for spawn: SpawnDef in scenario_def.spawns:
			highest = maxi(highest, spawn.owner)
	return maxi(highest, scenario_def.local_player)


## `value` as an int within [low, high] (a whole float counts), else -1.
static func _int_in(value: Variant, low: int, high: int) -> int:
	var number: int = -1
	if value is int:
		number = value
	elif value is float and is_finite(value) and value == floorf(value):
		number = int(value)
	return number if number >= low and number <= high else -1


static func _is_empty(path: Variant) -> bool:
	return path == null or (path is String and (path as String).is_empty())


## The resource at a `res://` path that exists, else null.
static func _load_entry(path: Variant) -> Resource:
	if not (path is String) or not (path as String).begins_with(PATH_PREFIX):
		return null
	if not ResourceLoader.exists(path as String, "Resource"):
		return null
	return ResourceLoader.load(path as String, "Resource")
