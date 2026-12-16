extends GdUnitTestSuite
## `UnitLayer._note_hits` returns at once when the hp column is what it saw (row 211). The hit
## times, the hp it remembers and the damage stage each rig wants must be what the old loop
## (`tests/support/old_unit_hits.gd`) leaves, after every tick of a fixed match: tanks driven into
## the red block (hits, a death and so a merge) and hp written up and down in between.

const OldHits: GDScript = preload("res://tests/support/old_unit_hits.gd")
const SCENARIO: String = "res://data/scenarios/controls_test.tres"

var _runner: MatchRunner
var _camera: RtsCamera
var _now: Array[int] = [100]
var _new: UnitLayer
var _old: UnitLayer


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = load(SCENARIO)
	_runner.start()
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_new = _layer(UnitLayer.new())
	_old = _layer(OldHits.new())


func after_test() -> void:
	CommandQueue.clear()


func _layer(made: UnitLayer) -> UnitLayer:
	made.runner = _runner
	made.camera = _camera
	made.clock = func() -> int: return _now[0]
	auto_free(made)
	add_child(made)
	made.set_process(false)
	return made


func _frame() -> void:
	_now[0] += 17
	for layer: UnitLayer in [_new, _old]:
		layer._process(0.017)
	assert_array(_new._hit_ms).override_failure_message("hit times").is_equal(_old._hit_ms)
	assert_array(_new._last_hp).override_failure_message("last hp").is_equal(_old._last_hp)
	for row: int in _new._rigs.size():
		var a: UnitRig = _new._rigs[row] as UnitRig
		var b: UnitRig = _old._rigs[row] as UnitRig
		if a != null and a.damage != null:
			assert_int(a.damage.want).override_failure_message("stage %d" % row).is_equal(
				b.damage.want
			)


func test_hits_deaths_and_untouched_ticks_leave_the_same_hit_times_and_stages() -> void:
	var ids: PackedInt32Array = PackedInt32Array([1, 2, 3, 4, 5, 6, 7, 8])
	CommandQueue.submit(Command.attack_move(1, ids, 33000, 10000))
	for tick: int in 70:
		_runner.run_ticks(1)
		var snap: MatchSnapshot = _runner.snapshot
		if tick == 20:  # hp written down and up by hand, the way a strike or a repair leaves it.
			_runner.world.hp[3] = maxi(_runner.world.hp[3] - 20, 1)
		if tick == 30:
			_runner.world.hp[3] += 10
		assert_int(snap.hp.size()).is_equal(_runner.world.hp.size())
		_frame()
	var hit: bool = false
	for stamp: int in _new._hit_ms:
		hit = hit or stamp != UnitLayer.NEVER_HIT
	assert_bool(hit).is_true()  # The run did hit something.
