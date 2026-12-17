extends GdUnitTestSuite
## Resume of a generated match (ADR 0055 section 12, plan P695a): the file carries the map spec and
## the map symmetry in its replay (Replay FORMAT 4) and the spec in its setup (P695b), the
## Restorer makes the map again from it and plays on to the stored tick, and the match ends on the
## uninterrupted match's hash. A file whose spec is of another generator version, or whose recorded
## symmetry is not the regenerated map's, is refused.
##
## A thread suite for the WORKER case (the AI thread): it runs three times in a row (CLAUDE.md).

const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const TEMPLATE: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const SEED: int = 4242
const STAGE: int = 307
const MORE: int = 90
const UNITS: PackedInt32Array = [2, 3]
const SLICE_TICKS: int = 64
const FRAME_LIMIT: int = 2000
const SYNC: int = MatchRunner.TickMode.SYNC
const WORKER: int = MatchRunner.TickMode.WORKER

var _bytes: PackedByteArray = PackedByteArray()
var _hash_at: Dictionary = {}
var _clock: int = 0
var _spec: MapSpec = null


func before() -> void:
	CommandQueue.clear()
	_spec = MapGen.spec_for(31, &"map_2", 48)
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.map_spec = _spec
	assert_int(_setup().apply(runner)).is_equal(OK)
	runner.start()
	_play_to(runner, STAGE)
	_hash_at[STAGE] = runner.world.state_hash()
	_bytes = ResumeStore.encode(
		_setup(),
		runner.replay,
		STAGE,
		runner.world.defs_hash(),
		ResumeStore.app_version(),
		_hash_at[STAGE]
	)
	assert_bool(_bytes.is_empty()).is_false()
	_play_to(runner, STAGE + MORE)
	_hash_at[STAGE + MORE] = runner.world.state_hash()
	CommandQueue.clear()


func before_test() -> void:
	PrefsRig.begin()
	_clock = 0
	CommandQueue.clear()


func after_test() -> void:
	ResumeWatcher.restoring = false
	AudioService.clear_mute_reason(AudioService.REASON_RESTORING)
	CommandQueue.clear()
	PrefsRig.end()


func _setup() -> MatchSetup:
	var setup: MatchSetup = MatchSetup.new()
	setup.scenario_path = TEMPLATE
	setup.match_seed = SEED
	setup.opponents = [load(DevRoutes.OPPONENT_RENEW) as AiDef]
	setup.opponent_levels = [load(DevRoutes.LEVEL_HARD) as AiDifficultyDef]
	setup.map_spec = MapGen.spec_for(_spec.map_seed, _spec.type, _spec.size)
	return setup


func _play_to(runner: MatchRunner, target: int) -> void:
	while runner.snapshot.tick < target:
		if runner.snapshot.tick == 20:
			CommandQueue.submit(Command.move(1, UNITS, 20500, 9500))
		runner.run_ticks(1)


func _scene(mode: int) -> Node:
	var scene: Node = auto_free(Node.new())
	var runner: MatchRunner = MatchRunner.new()
	runner.name = "MatchRunner"
	runner.tick_mode = mode as MatchRunner.TickMode
	scene.add_child(runner)
	return scene


func _restorer() -> Restorer:
	var restorer: Restorer = auto_free(Restorer.new())
	restorer.clock = func() -> int:
		_clock += 1
		return _clock
	restorer.slice_usec = SLICE_TICKS
	return restorer


func _data() -> ResumeData:
	var data: ResumeData = ResumeStore.decode(
		_bytes, ResumeStore.app_version(), ResumeStore.ANY_DEFS_HASH
	)
	assert_object(data).is_not_null()
	return data


func _run(restorer: Restorer) -> Error:
	var done: Array[Error] = []
	restorer.finished.connect(func(result: Error) -> void: done.append(result))
	for _frame: int in FRAME_LIMIT:
		if not done.is_empty():
			break
		restorer._process(0.0)
	return done[0] if not done.is_empty() else ERR_TIMEOUT


func test_the_file_carries_the_spec_and_the_symmetry_in_its_replay() -> void:
	var data: ResumeData = _data()
	assert_object(data.replay.map_spec).is_not_null()
	(
		assert_array(
			[
				data.replay.map_spec.version,
				data.replay.map_spec.map_seed,
				data.replay.map_spec.type,
				data.replay.map_spec.size
			]
		)
		. is_equal([MapGen.VERSION, 31, &"map_2", 48])
	)
	# River Valley turns half since row 247 (MapGen.VERSION 14).
	assert_int(data.replay.map_symmetry).is_equal(MapRelief.SYM_HALF_TURN)
	assert_str(data.replay.scenario_path).is_equal(TEMPLATE)


func _prove(mode: int) -> void:
	var data: ResumeData = _data()
	var scene: Node = _scene(mode)
	var restorer: Restorer = _restorer()
	assert_int(restorer.begin(data, scene)).is_equal(OK)
	assert_int(_run(restorer)).is_equal(OK)
	var runner: MatchRunner = restorer.runner
	assert_bool(runner.wait_idle()).is_true()
	assert_object(runner.map_spec).is_not_null()
	assert_int(runner.world.map_symmetry).is_equal(data.replay.map_symmetry)
	assert_int(runner.world.tick).is_equal(STAGE)
	assert_int(runner.world.state_hash()).is_equal(_hash_at[STAGE])
	_play_to(runner, STAGE + MORE)
	assert_bool(runner.wait_idle()).is_true()
	assert_int(runner.world.state_hash()).is_equal(_hash_at[STAGE + MORE])
	# The restored log holds the same spec, so a second resume of it would work again.
	assert_int(runner.replay.map_spec.map_seed).is_equal(31)
	restorer.abandon()
	assert_bool(runner.wait_idle()).is_true()


func test_a_generated_match_restores_to_the_uninterrupted_hash_sync() -> void:
	_prove(SYNC)


func test_a_generated_match_restores_to_the_uninterrupted_hash_worker() -> void:
	_prove(WORKER)


func test_a_spec_of_another_generator_version_is_refused() -> void:
	var data: ResumeData = _data()
	data.replay.map_spec.version = MapGen.VERSION - 1
	var restorer: Restorer = _restorer()
	assert_int(restorer.begin(data, _scene(SYNC))).is_equal(ERR_FILE_CORRUPT)
	assert_bool(ResumeWatcher.restoring).is_false()


func test_a_recorded_symmetry_that_the_map_does_not_have_is_refused() -> void:
	var data: ResumeData = _data()
	data.replay.map_symmetry = MapRelief.SYM_TRANSPOSE  # River Valley turns half (row 247).
	var restorer: Restorer = _restorer()
	assert_int(restorer.begin(data, _scene(SYNC))).is_equal(ERR_FILE_CORRUPT)
	assert_bool(ResumeWatcher.restoring).is_false()


func test_a_changed_map_seed_fails_the_restore() -> void:
	var data: ResumeData = _data()
	data.replay.map_spec.map_seed = 32
	data.setup.map_spec.map_seed = 32  # Both copies agree, so only the replay check can fail.
	var restorer: Restorer = _restorer()
	var begun: Error = restorer.begin(data, _scene(SYNC))
	if begun == OK:
		assert_int(_run(restorer)).is_not_equal(OK)
	restorer.abandon()


func test_a_setup_spec_that_differs_from_the_replays_is_refused() -> void:
	for change: int in 4:
		var data: ResumeData = _data()
		match change:
			0:
				data.setup.map_spec.map_seed += 1
			1:
				data.setup.map_spec.size = 56
			2:
				data.setup.map_spec.type = &"map_3"
			_:
				data.setup.map_spec = null
		var restorer: Restorer = _restorer()
		assert_int(restorer.begin(data, _scene(SYNC))).is_equal(ERR_FILE_CORRUPT)
		assert_bool(ResumeWatcher.restoring).is_false()


func test_a_fixed_setup_with_a_generated_replay_is_refused() -> void:
	var data: ResumeData = _data()
	data.replay.map_spec = null
	var restorer: Restorer = _restorer()
	assert_int(restorer.begin(data, _scene(SYNC))).is_equal(ERR_FILE_CORRUPT)


func test_the_store_drops_a_file_whose_two_specs_differ() -> void:
	var data: ResumeData = _data()
	var other: MatchSetup = _setup()
	other.map_spec.map_seed = 32
	var bytes: PackedByteArray = ResumeStore.encode(
		other, data.replay, data.tick, data.defs_hash, ResumeStore.app_version(), data.end_hash
	)
	assert_bool(bytes.is_empty()).is_false()
	var warned: Array[String] = []
	ResumeStore.warning_sink = func(text: String) -> void: warned.append(text)
	assert_object(ResumeStore.decode(bytes, ResumeStore.app_version(), data.defs_hash)).is_null()
	(
		assert_object(
			ResumeStore.decode(_bytes, ResumeStore.app_version(), ResumeStore.ANY_DEFS_HASH)
		)
		. is_not_null()
	)
	ResumeStore.warning_sink = Callable()
	assert_int(warned.size()).is_equal(1)
