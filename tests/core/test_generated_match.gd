extends GdUnitTestSuite
## The generated skirmish (ADR 0055 section 12, plan P695a): a template scenario on a generated
## map. The builder puts the generated MapDef in a copy and the Headquarters on the starts, with
## every other spawn on passable ground and the template untouched. A match on it replays to its
## final hash from the bytes of its replay, which hold the spec and the map symmetry, and a world
## of another symmetry, spec or generator version is refused. A fixed-map replay is unchanged.

const TEMPLATE: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const TYPES: Array[StringName] = [&"kestrel_flats", &"map_2", &"map_3"]
const SIZE: int = 48
const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6]
const TICKS: int = 300
const MATCH_SEED: int = 777


func _spec(type: StringName, map_seed: int, size: int = SIZE) -> MapSpec:
	return MapGen.spec_for(map_seed, type, size)


func _template(path: String = TEMPLATE) -> ScenarioDef:
	return load(path) as ScenarioDef


func _symmetry(type: StringName) -> int:
	return (load("res://data/mapgen/%s.tres" % type) as MapGenPresetDef).symmetry


func test_a_generated_scenario_has_the_generated_map_and_the_symmetry_of_its_type() -> void:
	for type: StringName in TYPES:
		for map_seed: int in SEEDS:
			var spec: MapSpec = _spec(type, map_seed)
			var scenario: ScenarioDef = GeneratedMatch.scenario_for(_template(), spec)
			var label: String = "%s %d" % [type, map_seed]
			assert_object(scenario).override_failure_message(label).is_not_null()
			assert_int(scenario.map.rows.size()).is_equal(SIZE)
			assert_array([scenario.map_size_tiles, scenario.map.symmetry]).is_equal(
				[Vector2i(SIZE, SIZE), _symmetry(type)]
			)
			assert_bool(scenario.map.relief).is_true()
			# The map is the one of the map seed's own stream, drawn independently here.
			var oracle: MapDef = _oracle(type, map_seed)
			assert_array(scenario.map.rows).is_equal(oracle.rows)
			assert_array(scenario.map.heights).is_equal(oracle.heights)
			assert_array(scenario.map.validate(scenario.rules)).is_empty()
			var world: World = World.from_scenario(scenario)
			assert_array([world.map_cols, world.map_rows]).is_equal([SIZE, SIZE])
			assert_int(world.map_symmetry).is_equal(_symmetry(type))


func test_the_same_spec_makes_the_same_scenario() -> void:
	var spec: MapSpec = _spec(&"map_3", 4242)
	var first: ScenarioDef = GeneratedMatch.scenario_for(_template(), spec)
	var second: ScenarioDef = GeneratedMatch.scenario_for(_template(), spec)
	assert_array(first.map.rows).is_equal(second.map.rows)
	assert_array(first.map.heights).is_equal(second.map.heights)
	assert_array(first.map.field_kinds).is_equal(second.map.field_kinds)
	var other: ScenarioDef = GeneratedMatch.scenario_for(_template(), _spec(&"map_3", 4243))
	(
		assert_bool(other.map.rows == first.map.rows and other.map.heights == first.map.heights)
		. is_false()
	)


func test_the_headquarters_stand_on_the_starts_and_every_spawn_is_on_passable_ground() -> void:
	for type: StringName in TYPES:
		var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type) as MapGenPresetDef
		for map_seed: int in SEEDS:
			var starts: PackedInt32Array = _starts(type, map_seed)
			var scenario: ScenarioDef = GeneratedMatch.scenario_for(
				_template(), _spec(type, map_seed)
			)
			var world: World = World.from_scenario(scenario)
			var label: String = "%s %d" % [type, map_seed]
			var rows_seen: int = 0
			for row: int in world.unit_count():
				var kind: int = world.type_index[row]
				var cell: int = world.cell_of(world.pos_x[row], world.pos_y[row])
				if world.type_foot_w[kind] > 1:
					# The Headquarters: its centre tile is the start of its owner.
					assert_int(cell).override_failure_message(label).is_equal(
						starts[world.owner[row] - 1]
					)
				else:
					assert_bool(world.is_passable(cell, world.type_move_class[kind])).is_true()
					# And inside the buildable square of the owner's start, off the Headquarters.
					var start: int = starts[world.owner[row] - 1]
					var dx: int = absi(cell % SIZE - start % SIZE)
					var dy: int = absi(cell / SIZE - start / SIZE)
					assert_bool(dx <= preset.build_reach and dy == preset.build_reach).is_true()
					# On the side of the square that faces the map's edge, away from the middle.
					var lower_start: bool = start / SIZE * 2 >= SIZE
					var lower_cell: bool = cell / SIZE > start / SIZE
					assert_bool(lower_cell == lower_start).override_failure_message(label).is_true()
				rows_seen += 1
			assert_int(rows_seen).is_equal(_template().spawns.size() + 2)
			assert_array([scenario.camera_start_tile]).is_equal(
				[Vector2i(starts[0] % SIZE, starts[0] / SIZE)]
			)


## The templates of a generated map are the scenarios the map catalog lists (`MapSelect.make_setup`
## takes `scenario_path` from it and pairs it with the spec); a fixed showcase or dev scenario that
## the catalog does not list is never one (P691).
func test_every_skirmish_template_fits_the_starts_at_every_size() -> void:
	var catalog: MapCatalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
	var paths: Array[String] = []
	for entry: Dictionary in catalog.entries:
		for row: Dictionary in entry[MapCatalog.KEY_SCENARIOS] as Array:
			paths.append(str(row[MapCatalog.KEY_PATH]))
	# Every map of the catalog, each in its four side pairings.
	assert_int(paths.size()).is_equal(catalog.map_ids().size() * 4)
	assert_bool(paths.is_empty()).is_false()
	for path: String in paths:
		for type: StringName in TYPES:
			var scenario: ScenarioDef = GeneratedMatch.scenario_for(_template(path), _spec(type, 9))
			assert_object(scenario).override_failure_message(path).is_not_null()
	for size: int in [56, 64]:
		for type: StringName in TYPES:
			(
				assert_object(GeneratedMatch.scenario_for(_template(), _spec(type, 3, size)))
				. is_not_null()
			)


func test_the_template_is_not_changed() -> void:
	var template: ScenarioDef = _template()
	var before: Dictionary = _facts(template)
	var generated: ScenarioDef = GeneratedMatch.scenario_for(template, _spec(&"map_2", 31))
	assert_object(generated).is_not_same(template)
	assert_dict(_facts(template)).is_equal(before)
	assert_object(_template()).is_same(template)  # The cache gave the very resource back.
	assert_object(template.map).is_not_same(generated.map)
	for k: int in template.spawns.size():
		assert_object(template.spawns[k]).is_not_same(generated.spawns[k])
	assert_str(template.resource_path).is_equal(TEMPLATE)


func test_a_refused_spec_makes_no_scenario() -> void:
	var template: ScenarioDef = _template()
	assert_object(GeneratedMatch.scenario_for(template, null)).is_null()
	assert_object(GeneratedMatch.scenario_for(null, _spec(&"map_2", 1))).is_null()
	var other_version: MapSpec = MapSpec.make(MapGen.VERSION + 1, 1, &"map_2", SIZE)
	assert_object(GeneratedMatch.scenario_for(template, other_version)).is_null()
	assert_array(GeneratedMatch.problems(other_version)).contains([MapGen.REFUSE_VERSION])
	assert_object(GeneratedMatch.scenario_for(template, _spec(&"map_2", 1, 50))).is_null()
	assert_object(GeneratedMatch.scenario_for(template, _spec(&"nowhere", 1))).is_null()
	assert_object(GeneratedMatch.scenario_for(template, _spec(&"../map_2", 1))).is_null()
	assert_array(GeneratedMatch.problems(_spec(&"nowhere", 1))).is_not_empty()


func test_a_generated_match_replays_to_its_final_hash_from_the_bytes() -> void:
	for type: StringName in TYPES:
		var spec: MapSpec = _spec(type, 11)
		var played: Dictionary = _play(spec)
		var replay: Replay = Replay.from_bytes((played["replay"] as Replay).to_bytes())
		assert_object(replay).is_not_null()
		(
			assert_array([replay.map_spec.version, replay.map_spec.map_seed, replay.map_spec.size])
			. is_equal([MapGen.VERSION, 11, SIZE])
		)
		assert_array([replay.map_spec.type, replay.map_spec.players]).is_equal([type, 2])
		assert_int(replay.map_symmetry).is_equal(_symmetry(type))
		assert_str(replay.scenario_path).is_equal(TEMPLATE)
		var fresh: World = GeneratedMatch.world_for(replay)
		assert_object(fresh).is_not_null()
		assert_int(Replay.play(replay, fresh, TICKS)).is_equal(Replay.PLAY_MATCHED)
		assert_int(fresh.state_hash()).is_equal(replay.final_hash)
		assert_int(replay.final_hash).is_equal(played["hash"])
		# The orders moved something: the match is not an idle one.
		assert_bool(played["moved"]).is_true()


func test_the_runner_makes_the_generated_map_and_records_the_spec() -> void:
	var spec: MapSpec = _spec(&"map_3", 21)
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = _template()
	runner.match_seed = MATCH_SEED
	runner.map_spec = spec
	runner.start()
	assert_int(runner.world.map_cols).is_equal(SIZE)
	assert_int(runner.world.map_symmetry).is_equal(_symmetry(&"map_3"))
	assert_object(runner.played_scenario).is_not_same(runner.scenario)
	assert_object(runner.replay.map_spec).is_same(spec)
	assert_int(runner.replay.map_symmetry).is_equal(_symmetry(&"map_3"))
	assert_str(runner.replay.scenario_path).is_equal(TEMPLATE)
	runner.run_ticks(45)
	assert_int(runner.world.state_hash()).is_equal(runner.replay.checkpoint_hashes[2])
	# No spec: the fixed scenario as it was, and a replay with no spec.
	var fixed: MatchRunner = auto_free(MatchRunner.new())
	fixed.scenario = _template()
	fixed.match_seed = MATCH_SEED
	fixed.start()
	assert_int(fixed.world.map_cols).is_equal(_template().map_size_tiles.x)
	assert_object(fixed.replay.map_spec).is_null()
	assert_object(fixed.played_scenario).is_same(fixed.scenario)


func test_a_world_of_another_symmetry_spec_or_version_is_refused() -> void:
	var spec: MapSpec = _spec(&"map_2", 11)
	var replay: Replay = _play(spec)["replay"] as Replay
	var world: World = GeneratedMatch.world_for(replay)
	# The same world with the symmetry flipped: not in the state hash, so only the check stops it.
	var flipped: World = GeneratedMatch.world_for(replay)
	flipped.map_symmetry = 1 - flipped.map_symmetry
	assert_int(Replay.play(replay, flipped, 30)).is_equal(Replay.PLAY_DEFS_DIFFER)
	assert_bool(GeneratedMatch.symmetry_ok(replay, flipped)).is_false()
	assert_int(Replay.play(replay, world, 30)).is_equal(Replay.PLAY_MATCHED)
	# A recorded symmetry that the regenerated map does not have: no world.
	var lying: Replay = Replay.from_bytes(replay.to_bytes())
	lying.map_symmetry = 1 - lying.map_symmetry
	assert_object(GeneratedMatch.world_for(lying)).is_null()
	# Another map seed regenerates another map (another defs hash or hash): never matched.
	var moved: Replay = Replay.from_bytes(replay.to_bytes())
	moved.map_spec.map_seed = 12
	var elsewhere: World = GeneratedMatch.world_for(moved)
	if elsewhere != null:
		assert_int(Replay.play(moved, elsewhere, TICKS)).is_not_equal(Replay.PLAY_MATCHED)
	# Another generator version is refused without a crash.
	var old: Replay = Replay.from_bytes(replay.to_bytes())
	old.map_spec.version = MapGen.VERSION - 1
	assert_object(GeneratedMatch.world_for(old)).is_null()
	assert_array(GeneratedMatch.problems(old.map_spec)).contains([MapGen.REFUSE_VERSION])
	# A fixed-map replay carries no spec and no symmetry check.
	var fixed: Replay = Replay.begin(TEMPLATE, 5, 6)
	assert_object(fixed.map_spec).is_null()
	assert_bool(GeneratedMatch.symmetry_ok(fixed, world)).is_true()


func test_a_fixed_map_replay_round_trips_with_an_empty_spec() -> void:
	var scenario: ScenarioDef = _template()
	var world: World = World.from_scenario(scenario, DetRandom.create(5, DetRandom.STREAM_SIM))
	var loop: MatchLoop = MatchLoop.create(scenario, TEMPLATE, 5, world)
	for _t: int in 60:
		loop.step(world, [])
	loop.replay.finish(world)
	var data: Dictionary = bytes_to_var(loop.replay.to_bytes())
	(
		assert_array([data["map_version"], data["map_seed"], data["map_type"], data["map_size"]])
		. is_equal([0, 0, "", 0])
	)
	assert_array([data["map_players"], data["map_symmetry"]]).is_equal([0, 0])
	var back: Replay = Replay.from_bytes(loop.replay.to_bytes())
	assert_object(back.map_spec).is_null()
	var fresh: World = GeneratedMatch.world_for(back)
	assert_int(Replay.play(back, fresh, 60)).is_equal(Replay.PLAY_MATCHED)
	assert_int(fresh.state_hash()).is_equal(back.final_hash)


func test_a_malformed_spec_in_the_bytes_is_refused() -> void:
	var replay: Replay = _play(_spec(&"map_2", 11))["replay"]
	var base: Dictionary = bytes_to_var(replay.to_bytes())
	assert_object(Replay.from_bytes(var_to_bytes(base))).is_not_null()
	var bad: Array[Dictionary] = [
		{"map_version": 0},
		{"map_seed": -1},
		{"map_seed": 2147483648},
		{"map_type": ""},
		{"map_size": 0},
		{"map_size": 129},
		{"map_players": 0},
		{"map_players": 9},
		{"map_symmetry": 2},
		{"map_symmetry": -1},
		{"map_type": 5},
		{"map_size": "56"},
	]
	for change: Dictionary in bad:
		var data: Dictionary = base.duplicate()
		data.merge(change, true)
		(
			assert_object(Replay.from_bytes(var_to_bytes(data)))
			. override_failure_message(str(change))
			. is_null()
		)
	# A half-empty spec (a type with nothing else) is malformed too, not a fixed map.
	var half: Dictionary = base.duplicate()
	half.merge({"map_version": 0, "map_seed": 0, "map_size": 0, "map_players": 0}, true)
	assert_object(Replay.from_bytes(var_to_bytes(half))).is_null()
	# Format 3 (no map fields) is refused.
	var three: Dictionary = base.duplicate()
	three["format"] = 3
	for key: String in ["map_version", "map_seed", "map_type", "map_size"]:
		three.erase(key)
	three.erase("map_players")
	three.erase("map_symmetry")
	assert_object(Replay.from_bytes(var_to_bytes(three))).is_null()


## The generator's map for `type` at `map_seed` (SIZE), made without the builder.
func _oracle(type: StringName, map_seed: int) -> MapDef:
	var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type) as MapGenPresetDef
	var terrain: TerrainSetDef = load(GeneratedMatch.TERRAIN_PATH) as TerrainSetDef
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	var made: MapGen.Result = MapGen.generate(
		_spec(type, map_seed), preset, rng, terrain, _template().rules
	)
	return MapCheck.map_of(made, preset, terrain)


## The two start cells of the generator for `type` at `map_seed` (SIZE), the oracle for placement.
func _starts(type: StringName, map_seed: int) -> PackedInt32Array:
	var spec: MapSpec = _spec(type, map_seed)
	var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type) as MapGenPresetDef
	var terrain: TerrainSetDef = load(GeneratedMatch.TERRAIN_PATH) as TerrainSetDef
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	return MapGen.generate(spec, preset, rng, terrain, _template().rules).starts


## A match of TICKS ticks on the generated map of `spec`: each side's rifles are sent at the other
## side's corner. Returns the replay (finished), the final hash and whether the first one moved.
func _play(spec: MapSpec) -> Dictionary:
	var template: ScenarioDef = _template()
	var scenario: ScenarioDef = GeneratedMatch.scenario_for(template, spec)
	var world: World = World.from_scenario(
		scenario, DetRng.create(MATCH_SEED, DetRandom.STREAM_SIM)
	)
	var loop: MatchLoop = MatchLoop.create(scenario, TEMPLATE, MATCH_SEED, world)
	loop.replay.set_map(spec, world.map_symmetry)
	var squads: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	for row: int in world.unit_count():
		if world.type_foot_w[world.type_index[row]] <= 1:
			squads[world.owner[row] - 1].append(world.unit_id[row])
	var hero: int = world.unit_id.find(squads[0][0])
	var from: Vector2i = Vector2i(world.pos_x[hero], world.pos_y[hero])
	var half: int = SIZE * World.MILLI_PER_TILE
	for _t: int in TICKS:
		var queued: Array[Command] = []
		if world.tick == 10:
			queued.append(Command.attack_move(1, squads[0], half - 4500, 4500))
			queued.append(Command.attack_move(2, squads[1], 4500, half - 4500))
		loop.step(world, queued)
	loop.replay.finish(world)
	return {
		"replay": loop.replay,
		"hash": world.state_hash(),
		"moved": Vector2i(world.pos_x[hero], world.pos_y[hero]) != from,
	}


## What the builder must leave alone, as a comparable dictionary.
func _facts(scenario: ScenarioDef) -> Dictionary:
	var spawns: Array = []
	for spawn: SpawnDef in scenario.spawns:
		spawns.append([spawn.owner, spawn.origin_tile, spawn.count, spawn.columns, spawn.spacing])
	return {
		"size": scenario.map_size_tiles,
		"camera": scenario.camera_start_tile,
		"spawns": spawns,
		"map": scenario.map,
		"rows": scenario.map.rows.size(),
		"first_row": scenario.map.rows[0],
		"heights": scenario.map.heights.size(),
		"symmetry": scenario.map.symmetry,
		"path": scenario.resource_path,
		"players": scenario.player_count,
	}
