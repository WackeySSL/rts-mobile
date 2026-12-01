extends GdUnitTestSuite
## ADR 0065: the seats of one think slot read one view and land together. Two probe controllers on
## residues 0 and 1 (players 1 and 2, period 5) play a MatchRunner over 90 ticks, in SYNC and in
## WORKER. No seat's think reads another seat's orders of the same slot: both views of a slot are
## of the slot's first tick, and every Command of the slot is stamped two ticks above it, after the
## human's of that tick, in think order. A lone seat keeps view.tick + 1. A thread suite: it runs
## three times in a row (CLAUDE.md).

const DummyStart: GDScript = preload("res://tests/core/support/dummy_start.gd")
const SlotProbe: GDScript = preload("res://tests/core/support/slot_probe.gd")
const FOSSIL: AiDef = preload("res://data/ai/opponent_fossil.tres")
const SEED: int = 42
const TICKS: int = 90
const SYNC: int = MatchRunner.TickMode.SYNC
const WORKER: int = MatchRunner.TickMode.WORKER
const HUMAN_MARK: int = 777777
const FRAMES: Array[float] = [0.0167, 0.0121, 0.0213, 0.0158, 0.0175, 0.0098, 0.0236, 0.0166]

var _runners: Array[MatchRunner] = []


func after_test() -> void:
	for runner: MatchRunner in _runners:
		if is_instance_valid(runner):
			assert_bool(runner.wait_idle()).is_true()
	_runners.clear()
	CommandQueue.clear()


func test_every_seat_of_a_slot_reads_one_view_and_lands_together_in_sync() -> void:
	_check_two_seats(SYNC)


func test_every_seat_of_a_slot_reads_one_view_and_lands_together_in_worker() -> void:
	_check_two_seats(WORKER)


## SYNC and WORKER play the same Command log and hashes.
func test_sync_and_worker_log_the_same_commands() -> void:
	var sync: Array = _play(SYNC, 2, [11, 26, 41])
	var worker: Array = _play(WORKER, 2, [11, 26, 41])
	assert_array(worker[0].replay.commands).is_equal(sync[0].replay.commands)
	assert_array(worker[0].replay.checkpoint_hashes).is_equal(sync[0].replay.checkpoint_hashes)
	assert_int(worker[0].last_hash).is_equal(sync[0].last_hash)


## A lone seat is stamped view.tick + 1 and its view says lag 1 (the shipped path, ADR 0065 s3).
func test_a_lone_seat_is_stamped_one_tick_after_its_view() -> void:
	for mode: int in [SYNC, WORKER]:
		var played: Array = _play(mode, 1, [])
		var probes: Array = played[1]
		var seen: int = 0
		for record: Array in probes[0].journal:
			assert_int(record[2]).is_equal(1)
		for command: Command in _log(played[0]):
			if command.target_x == HUMAN_MARK:
				continue
			assert_int(command.tick).is_equal(command.target_x + 1)
			seen += 1
		assert_int(seen).is_greater(10)


## The human is never held: a MOVE submitted so that it lands on the hold tick of a slot is stamped
## that tick and recorded before the slot's Commands, which land one tick later.
func test_the_human_is_not_delayed_on_a_hold_tick() -> void:
	for mode: int in [SYNC, WORKER]:
		var played: Array = _play(mode, 2, [26])
		var log: Array[Command] = _log(played[0])
		var human_at: int = -1
		var first_slot_at: int = -1
		for index: int in log.size():
			if log[index].target_x == HUMAN_MARK:
				human_at = index
			elif log[index].target_x == 25 and first_slot_at < 0:
				first_slot_at = index
		assert_int(human_at).is_greater_equal(0)
		assert_int(log[human_at].tick % 5).is_equal(1)  # The hold tick: the slot's second tick.
		assert_int(log[human_at].tick).is_equal(log[first_slot_at].tick - 1)
		assert_int(human_at).is_less(first_slot_at)


## A match that ends with a held part drops it unsent: nothing of it is stamped after the end.
func test_the_end_of_a_match_drops_the_held_part() -> void:
	var runner: MatchRunner = _runner(SYNC, 2)
	runner.run_ticks(7)  # Ticks 5 and 6 think; tick 5's part is held after tick 6's job.
	var job: TickJob = runner._job
	assert_int(job.batch.held.size()).is_equal(1)
	runner.world.match_end_tick = runner.world.tick
	runner.world.winner = 1
	var before: int = runner.replay.commands.size()
	runner.run_ticks(5)
	assert_int(runner.replay.commands.size()).is_equal(before)
	assert_bool(job.batch.held.is_empty() and job.batch.slot_mask == 0).is_true()
	assert_bool(job.batch.queued_views.is_empty()).is_true()


## start() with a held part and waiting views drops them: the second match plays to the first one's
## checkpoint hashes.
func test_a_restart_with_a_held_part_plays_the_same_match_again() -> void:
	var reference: MatchRunner = _play(SYNC, 2, [])[0]
	var runner: MatchRunner = _runner(SYNC, 2)
	runner.run_ticks(7)
	assert_int(runner._job.batch.held.size()).is_equal(1)
	assert_int(runner._job.batch.slot_mask).is_not_equal(0)
	runner.start()
	assert_array(runner._job.batch.held).is_empty()
	assert_int(runner._job.batch.slot_mask).is_equal(0)
	runner._job.controllers = [_probe(1, 0), _probe(2, 4)]
	runner.run_ticks(TICKS)
	assert_array(runner.replay.checkpoint_hashes).is_equal(reference.replay.checkpoint_hashes)
	assert_array(runner.replay.commands).is_equal(reference.replay.commands)


## start() in WORKER with a view still waiting for its think drops it: the second match plays to
## the SYNC reference's Commands and hashes.
func test_a_worker_restart_with_a_waiting_view_plays_the_same_match_again() -> void:
	var reference: MatchRunner = _runner_of(SYNC, [0, 4])
	reference.run_ticks(TICKS)
	var runner: MatchRunner = _runner_of(WORKER, [0, 4])
	runner.run_ticks(6)  # Tick 5 opens the slot: player 2's view of tick 5 waits for tick 6.
	assert_bool(runner.wait_idle()).is_true()
	assert_int(runner._job.batch.queued_views.size()).is_equal(1)
	runner.start()
	assert_int(runner._job.batch.queued_views.size()).is_equal(0)
	runner._job.controllers = _probes([0, 4])
	runner.run_ticks(TICKS)
	assert_bool(runner.wait_idle()).is_true()
	assert_array(runner.replay.commands).is_equal(reference.replay.commands)
	assert_array(runner.replay.checkpoint_hashes).is_equal(reference.replay.checkpoint_hashes)


## A match that ends while a view still waits for its think drops it, and sends nothing more.
func test_the_end_of_a_match_drops_a_waiting_view() -> void:
	for mode: int in [SYNC, WORKER]:
		var runner: MatchRunner = _runner_of(mode, [0, 4])
		runner.run_ticks(6)
		assert_bool(runner.wait_idle()).is_true()
		assert_int(runner._job.batch.queued_views.size()).is_equal(1)
		runner.world.match_end_tick = runner.world.tick
		runner.world.winner = 1
		var before: int = runner.replay.commands.size()
		runner.run_ticks(5)
		assert_bool(runner.wait_idle()).is_true()
		assert_int(runner.replay.commands.size()).is_equal(before)
		assert_int(runner._job.batch.queued_views.size()).is_equal(0)


## Three seats on residues 0, 1 and 2 (offsets 0, 4, 3): every slot reads the view of its first
## tick with lag 3, and its three Commands land together three ticks after it, players 1, 2, 3.
func test_three_seats_read_one_view_and_land_together_in_order() -> void:
	for mode: int in [SYNC, WORKER]:
		var runner: MatchRunner = _runner_of(mode, [0, 4, 3])
		var frames: int = 0
		while runner.snapshot.tick < TICKS and frames < 8 * TICKS + 8:
			runner._process(FRAMES[frames % FRAMES.size()])
			frames += 1
			assert_bool(runner.wait_idle()).is_true()
		for controller: AiController in runner._job.controllers:
			var journal: Array = controller.get(&"journal")
			assert_int(journal.size()).is_greater(10)
			for record: Array in journal:
				assert_int(record[1] % 5).is_equal(0)
				assert_int(record[2]).is_equal(3)
		var log: Array[Command] = _log(runner)
		assert_int(log.size() % 3).is_equal(0)
		assert_int(log.size()).is_greater(30)
		for at: int in range(0, log.size(), 3):
			var view_tick: int = log[at].target_x
			for seat: int in 3:
				var command: Command = log[at + seat]
				(
					assert_array([command.player_id, command.target_x, command.tick])
					. override_failure_message("mode %d at %d" % [mode, at + seat])
					. is_equal([seat + 1, view_tick, view_tick + 3])
				)


## think_usec is stamped in the snapshot of the tick after each think, whether that tick lands the
## slot or holds it: two seats on residues 0 and 1 stamp ticks 1 and 2 of every five.
func test_think_usec_is_stamped_after_each_think() -> void:
	for mode: int in [SYNC, WORKER]:
		var runner: MatchRunner = _runner(mode, 2)
		var stamped: Array[int] = []
		runner.ticked.connect(
			func(_tick: int) -> void:
				if runner.snapshot.think_usec > 0:
					stamped.append(runner.snapshot.tick)
		)
		var frames: int = 0
		while runner.snapshot.tick < 30 and frames < 400:
			runner._process(FRAMES[frames % FRAMES.size()])
			frames += 1
			assert_bool(runner.wait_idle()).is_true()
		assert_int(stamped.size()).is_greater(8)
		for tick: int in stamped:
			(
				assert_bool(tick % 5 == 2 or tick % 5 == 3)
				. override_failure_message(str(tick))
				. is_true()
			)


func _check_two_seats(mode: int) -> void:
	var played: Array = _play(mode, 2, [11, 26, 41, 53])
	var runner: MatchRunner = played[0]
	var probes: Array = played[1]
	# One view per slot, for both seats, of the slot's first tick, with lag 2.
	var first: Array = probes[0].journal
	var second: Array = probes[1].journal
	# The match may be read between the two thinks of its last slot.
	assert_int(first.size() - second.size()).is_between(0, 1)
	assert_int(first.size()).is_greater(10)
	for at: int in second.size():
		assert_int(first[at][1] % 5).is_equal(0)
		assert_int(second[at][1]).is_equal(first[at][1])
		assert_array([first[at][2], second[at][2]]).is_equal([2, 2])
	# Every Command of the slot is stamped view tick + 2 (above every seat's view tick), the human's
	# of the landing tick first, then player 1's, then player 2's.
	var log: Array[Command] = _log(runner)
	var at: int = 0
	var slots: int = 0
	while at < log.size():
		var command: Command = log[at]
		if command.target_x == HUMAN_MARK:
			at += 1
			continue
		assert_int(command.player_id).is_equal(1)
		assert_int(at + 1).is_less(log.size())
		var other: Command = log[at + 1]
		assert_array([other.player_id, other.target_x]).is_equal([2, command.target_x])
		assert_array([command.tick, other.tick]).is_equal(
			[command.target_x + 2, command.target_x + 2]
		)
		slots += 1
		at += 2
	# The last slot may still be held when the match is read.
	assert_int(slots).is_between(second.size() - 1, second.size())
	# A human Command recorded in a landing step comes before that step's AI Commands.
	for index: int in log.size():
		if log[index].target_x == HUMAN_MARK and index + 1 < log.size():
			assert_bool(log[index + 1].tick >= log[index].tick).is_true()


## Plays TICKS ticks of a match with `seats` probes (players 1 and 2, residues 0 and 1) and a human
## MOVE submitted at each of `human_ticks` (each lands one tick later). Returns [runner, probes].
func _play(mode: int, seats: int, human_ticks: Array[int]) -> Array:
	var runner: MatchRunner = _runner(mode, seats)
	runner.ticked.connect(
		func(tick: int) -> void:
			if human_ticks.has(tick):
				CommandQueue.submit(Command.move(1, PackedInt32Array(), HUMAN_MARK, 0))
	)
	var frames: int = 0
	while runner.snapshot.tick < TICKS and frames < 8 * TICKS + 8:
		runner._process(FRAMES[frames % FRAMES.size()])
		frames += 1
		assert_bool(runner.wait_idle()).is_true()
	assert_int(runner.snapshot.tick).is_equal(TICKS)
	var probes: Array = []
	for controller: AiController in runner._job.controllers:
		probes.append(controller)
	return [runner, probes]


func _runner(mode: int, seats: int) -> MatchRunner:
	var offsets: Array[int] = [0, 4]
	if seats < 2:
		offsets = [0]
	return _runner_of(mode, offsets)


## A runner with one probe per entry of `offsets`, players 1, 2, 3 in that order.
func _runner_of(mode: int, offsets: Array[int]) -> MatchRunner:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = DummyStart.scenario()
	runner.match_seed = SEED
	runner.tick_mode = mode
	runner.opponents = [FOSSIL]
	runner.start()
	_runners.append(runner)
	runner._job.controllers = _probes(offsets)
	return runner


func _probes(offsets: Array[int]) -> Array[AiController]:
	var out: Array[AiController] = []
	for index: int in offsets.size():
		out.append(_probe(index + 1, offsets[index]))
	return out


## A probe of `player` thinking every 5th tick with the given offset.
func _probe(player: int, offset: int) -> AiController:
	var probe: AiController = SlotProbe.new()
	probe.player_id = player
	probe.think_period = 5
	probe.think_offset = offset
	return probe


func _log(runner: MatchRunner) -> Array[Command]:
	var out: Array[Command] = []
	var data: PackedInt32Array = runner.replay.commands
	var at: int = 0
	while at < data.size():
		var command: Command = Command.new()
		at = Command.decode(data, at, command)
		assert_int(at).is_greater(0)
		if at <= 0:
			break
		out.append(command)
	return out
