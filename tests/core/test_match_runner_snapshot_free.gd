extends GdUnitTestSuite
## The snapshot a publish replaces is freed by the worker, not in the publish frame (row 211).
## `MatchRunner._retire` hands it to the job, and `TickJob.run` lets go of it first thing. The
## cases: after a publish the job holds the one reference to the old snapshot (no layer or runner
## field does); the worker's drop is the last one (a weak reference to it is gone after the next
## job, on a thread that is not the main one); a SYNC runner drops it at the publish, on the main
## thread; a restart and a join let go of what is left; and a WORKER run's checkpoints equal a SYNC
## run's. Thread cases run 3 times in a row.

const GatedProbe: GDScript = preload("res://tests/core/gated_probe.gd")
const ARENA_PATH: String = "res://data/scenarios/perf_arena.tres"
const SEED: int = 42
const TICKS: int = 90

var _runners: Array[MatchRunner] = []


func after_test() -> void:
	for runner: MatchRunner in _runners:
		if is_instance_valid(runner):
			assert_bool(runner.wait_idle()).is_true()
	_runners.clear()
	CommandQueue.clear()


func _runner(mode: int) -> MatchRunner:
	var made: MatchRunner = MatchRunner.new()
	made.scenario = load(ARENA_PATH) as ScenarioDef
	made.match_seed = SEED
	made.tick_mode = mode
	made.sim_impl = MatchRunner.SimImpl.GDSCRIPT
	made.start()
	auto_free(made)
	_runners.append(made)
	return made


## One finished job published by hand (the worker is idle, nothing is posted yet).
func _publish_by_hand(runner: MatchRunner) -> void:
	runner._process(0.0)  # The refill: the first job is posted.
	assert_bool(runner.wait_idle()).is_true()
	runner._publish_job()


func test_the_job_holds_the_one_reference_to_the_replaced_snapshot_and_the_worker_frees_it(
) -> void:
	var runner: MatchRunner = _runner(MatchRunner.TickMode.WORKER)
	var weak: WeakRef = weakref(runner.snapshot)  # The snapshot start() published.
	var old_id: int = runner.snapshot.get_instance_id()
	runner._process(0.0)
	assert_bool(runner.wait_idle()).is_true()
	runner._publish_job()
	assert_bool(runner.snapshot.get_instance_id() != old_id).is_true()
	var held: MatchSnapshot = runner._job.discard
	assert_int(held.get_instance_id()).is_equal(old_id)
	assert_int(held.get_reference_count()).is_equal(2)  # The job's field and this local: no more.
	held = null
	assert_bool(weak.get_ref() != null).is_true()  # Not yet freed: the worker has not run.
	runner._post_next()
	assert_bool(runner.wait_idle()).is_true()
	assert_object(runner._job.discard).is_null()
	assert_object(weak.get_ref()).is_null()  # Freed, by the worker's drop.


func test_the_free_happens_while_the_main_thread_only_waits() -> void:
	var runner: MatchRunner = _runner(MatchRunner.TickMode.WORKER)
	var gated: SimProbe = GatedProbe.new()
	runner.probe = gated
	var weak: WeakRef = weakref(runner.snapshot)
	runner._process(0.0)  # Job 1: begins and ends.
	assert_bool(runner.wait_idle()).is_true()
	runner._publish_job()  # The start snapshot goes to the job.
	gated.hold(2)
	runner._post_next()  # Job 2 is held in its probe, after run() let go of the discard.
	assert_bool(gated.wait_blocked()).is_true()
	# The main thread has done nothing since the post, and the snapshot is already freed: only the
	# worker, which is the one inside the job, could have freed it.
	assert_object(weak.get_ref()).is_null()
	gated.release()
	assert_bool(runner.wait_idle()).is_true()


func test_a_restart_with_no_job_run_frees_the_old_match_and_holds_nothing() -> void:
	var runner: MatchRunner = _runner(MatchRunner.TickMode.WORKER)
	_publish_by_hand(runner)  # The start snapshot is retired to the job; the second is published.
	var weak: WeakRef = weakref(runner.snapshot)
	var older: WeakRef = weakref(runner._job.discard)
	runner.start()  # No job runs after it: a paused new match.
	assert_object(runner._job.discard).is_null()
	assert_object(weak.get_ref()).is_null()  # The old match's last snapshot is freed at once.
	assert_object(older.get_ref()).is_null()  # And the one the job held.


func test_the_publish_that_ends_the_match_retires_nothing_and_a_running_match_never_stacks(
) -> void:
	var runner: MatchRunner = _runner(MatchRunner.TickMode.WORKER)
	for round: int in 4:  # A running match: each publish follows a finished job, discard is clear.
		runner._process(0.0)
		assert_bool(runner.wait_idle()).is_true()
		assert_object(runner._job.discard).is_null()
		runner._publish_job()
		assert_bool(runner._job.discard != null).is_true()
		runner._post_next()
	assert_bool(runner.wait_idle()).is_true()
	assert_object(runner._job.discard).is_null()
	var weak: WeakRef = weakref(runner.snapshot)
	runner._job.snapshot.match_end_tick = 7  # The finished job's snapshot shows the end.
	runner._publish_job()
	assert_object(runner._job.discard).is_null()  # Nothing is handed to a job that never comes.
	assert_object(weak.get_ref()).is_null()  # The one before the last is freed in the publish.


func test_a_sync_runner_drops_the_old_snapshot_at_the_publish_on_the_main_thread() -> void:
	var runner: MatchRunner = _runner(MatchRunner.TickMode.SYNC)
	var weak: WeakRef = weakref(runner.snapshot)
	runner.run_ticks(1)
	assert_object(runner._job.discard).is_null()  # Nothing handed over: there is no worker.
	assert_object(weak.get_ref()).is_null()  # Freed in the publish, here.


func test_a_restart_and_the_end_of_the_runner_let_go_of_what_is_left() -> void:
	var runner: MatchRunner = _runner(MatchRunner.TickMode.WORKER)
	_publish_by_hand(runner)
	assert_bool(runner._job.discard != null).is_true()
	var weak: WeakRef = weakref(runner._job.discard)
	runner.start()  # Another match: the old one's snapshots are let go of.
	runner._process(0.0)
	assert_bool(runner.wait_idle()).is_true()
	assert_object(weak.get_ref()).is_null()
	runner._publish_job()
	assert_bool(runner._job.discard != null).is_true()
	var left: WeakRef = weakref(runner._job.discard)
	runner._join_worker()
	assert_object(left.get_ref()).is_null()  # The join frees the last one on the main thread.


func test_a_worker_run_with_the_drop_ends_on_the_checkpoints_of_a_sync_run() -> void:
	var sync: MatchRunner = _runner(MatchRunner.TickMode.SYNC)
	var worker: MatchRunner = _runner(MatchRunner.TickMode.WORKER)
	for tick: int in TICKS:
		sync.run_ticks(1)
		worker._process(1.0 / 15.0)
		assert_bool(worker.wait_idle()).is_true()
	worker._publish_job()
	var upto: int = mini(sync.snapshot.tick, worker.snapshot.tick)
	assert_int(upto).is_greater(30)
	assert_int(sync.replay.checkpoint_ticks.size()).is_greater(1)
	for index: int in mini(
		sync.replay.checkpoint_ticks.size(), worker.replay.checkpoint_ticks.size()
	):
		assert_int(worker.replay.checkpoint_ticks[index]).is_equal(
			sync.replay.checkpoint_ticks[index]
		)
		assert_int(worker.replay.checkpoint_hashes[index]).is_equal(
			sync.replay.checkpoint_hashes[index]
		)
