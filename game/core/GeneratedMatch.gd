class_name GeneratedMatch
extends RefCounted
## A match on a generated map (ADR 0055 section 12, plan P695a): the generator runs once here,
## outside `game/sim`, before `World.from_scenario`, and the result goes into a copy of a template
## scenario (the factions, rules, spawn types and team triads of one side pairing). The template
## resource is cached by the loader and never touched. Pure and static; load time, not per tick.
##
## Placement. Owner 1 stands on the generator's first start, owner 2 on the second. The Headquarters
## (any building spawn) is centred on its start tile. Every other spawn of the owner is moved into
## the start's buildable square (low, buildable, clear of ramps: MapCheck checked it), onto the row
## of that square farthest from the map's middle, from its left edge on: the squares are 5 x 5, the
## Headquarters fills the middle 3 x 3, so that row is free of it. A unit block must therefore be
## one row and fit that row's width (it does in every shipped template); a template that does not is
## refused, never half placed. The offsets of the fixed template are not kept: they ran off the map
## on a start inset 3 tiles from a corner. The camera starts on the local player's start.

const TERRAIN_PATH: String = "res://data/terrain/standard.tres"
const PRESET_PATH: String = "res://data/mapgen/%s.tres"

## Whether the skirmish screen plays generated maps (ADR 0055 section 13). On since P698 (Michael,
## 2026-12-14: "ja, de faste kort må forsvinde"): every skirmish is a new map. Off, the catalog
## starts the templates' own maps (Kestrel, Heron and Curlew); tests turn it off to pin that path.
static var skirmish_enabled: bool = true


## The reasons `spec` cannot be made: the generator's own (`MapGen.problems`) and an unreadable
## preset. Empty when it can.
static func problems(spec: MapSpec) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var preset: MapGenPresetDef = preset_of(spec.type)
	if preset == null:
		out.append("no landscape type %s" % spec.type)  # alloc-ok
		return out
	return MapGen.problems(spec, preset)


## The spec of a new skirmish on landscape `type` from `map_seed`: this app's generator version
## and the preset's middle size (the medium one of ADR 0055 question 10). Null when the type has no
## preset or no size.
@warning_ignore("integer_division")
static func default_spec(type: StringName, map_seed: int) -> MapSpec:
	var preset: MapGenPresetDef = preset_of(type)
	if preset == null or preset.sizes.is_empty():
		return null
	return MapGen.spec_for(map_seed, type, preset.sizes[preset.sizes.size() / 2])


## Whether two specs name the same map (both null counts: a fixed map).
static func same_spec(a: MapSpec, b: MapSpec) -> bool:
	if a == null or b == null:
		return a == b
	return (
		a.version == b.version
		and a.map_seed == b.map_seed
		and a.type == b.type
		and a.size == b.size
		and a.players == b.players
	)


## The preset of landscape type `type`, or null. A type from a replay is untrusted, so only plain
## names are looked up.
static func preset_of(type: StringName) -> MapGenPresetDef:
	var name: String = String(type)
	if name == "" or not name.is_valid_ascii_identifier() or name != name.to_lower():
		return null
	var path: String = PRESET_PATH % name
	if not ResourceLoader.exists(path):
		return null
	return load(path) as MapGenPresetDef


## A copy of `template` played on the map of `spec`, or null when the spec is refused (another
## generator version among the reasons), the generator did not make a map, or the template's spawns
## do not fit the starts (see the class comment). `template` stays as it was.
static func scenario_for(template: ScenarioDef, spec: MapSpec) -> ScenarioDef:
	if template == null or spec == null or not problems(spec).is_empty():
		return null
	var preset: MapGenPresetDef = preset_of(spec.type)
	var terrain: TerrainSetDef = load(TERRAIN_PATH) as TerrainSetDef
	var rng: DetRandom = DetRng.create(spec.map_seed, DetRandom.STREAM_MAPGEN)
	var made: MapGen.Result = MapGen.generate(spec, preset, rng, terrain, template.rules)
	if not made.ok or made.starts.size() != 2:
		return null
	var map: MapDef = MapCheck.map_of(made, preset, terrain)
	if not map.validate(template.rules).is_empty():
		return null
	var out: ScenarioDef = template.duplicate() as ScenarioDef
	out.map = map
	out.map_size_tiles = Vector2i(spec.size, spec.size)
	var spawns: Array[SpawnDef] = []
	for spawn: SpawnDef in template.spawns:
		var moved: SpawnDef = _moved(spawn, made, preset, spec.size)
		if moved == null:
			return null
		spawns.append(moved)
	out.spawns = spawns
	if template.local_player < 1 or template.local_player > made.starts.size():
		return null
	out.camera_start_tile = _tile(made.starts[template.local_player - 1], spec.size)
	return out


## A world for `replay`, made as the match that recorded it was: the fixed scenario, or the
## generated one from its spec, with the sim stream of its seed and its income and bonus setup.
## Null when the scenario is missing, the spec is refused (another generator version, no map) or
## the map's symmetry is not the recorded one.
static func world_for(replay: Replay) -> World:
	if replay == null or not ResourceLoader.exists(replay.scenario_path):
		return null
	var template: ScenarioDef = load(replay.scenario_path) as ScenarioDef
	if template == null:
		return null
	var played: ScenarioDef = template
	if replay.map_spec != null:
		played = scenario_for(template, replay.map_spec)
	if played == null:
		return null
	var world: World = World.from_scenario(played, DetRng.create(replay.seed, DetRandom.STREAM_SIM))
	if not symmetry_ok(replay, world):
		return null
	replay.apply_setup(world)
	return world


## Whether `world` has the map symmetry `replay` recorded (a fixed-map replay records none).
static func symmetry_ok(replay: Replay, world: World) -> bool:
	return replay.map_spec == null or replay.map_symmetry == world.map_symmetry


## `spawn` of the template, copied and moved onto the start of its owner; null when it does not fit.
static func _moved(
	spawn: SpawnDef, made: MapGen.Result, preset: MapGenPresetDef, size: int
) -> SpawnDef:
	if spawn == null or spawn.unit == null or spawn.owner < 1 or spawn.owner > made.starts.size():
		return null
	var moved: SpawnDef = spawn.duplicate() as SpawnDef
	var start: Vector2i = _tile(made.starts[spawn.owner - 1], size)
	if spawn.unit is BuildingDef:
		moved.origin_tile = start - (spawn.unit as BuildingDef).footprint / 2
		return moved
	var reach: int = preset.build_reach
	var across: int = (maxi(spawn.columns, 1) - 1) * spawn.spacing / World.MILLI_PER_TILE
	if spawn.count > maxi(spawn.columns, 1) or across > 2 * reach:
		return null
	var row: int = start.y + (reach if start.y * 2 >= size else -reach)
	moved.origin_tile = Vector2i(start.x - reach, row)
	return moved


@warning_ignore("integer_division")
static func _tile(cell: int, size: int) -> Vector2i:
	return Vector2i(cell % size, cell / size)
