extends GdUnitTestSuite
## AiDriver.think_all (plan row P82, ADR 0020 section 2): who thinks on a tick, in which order, on
## which view, where the Commands go, and that nothing thinks after the end of the match. The
## controllers are tests/core/support/recording_ai.gd on the rig's start of tests/ai (two players),
## with no step: the driver alone.

const Rig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const RecordingAi: GDScript = preload("res://tests/core/support/recording_ai.gd")
const StrengthAi: GDScript = preload("res://tests/core/support/strength_ai.gd")
## The fields of a journal record.
const LABEL: int = 0
const PLAYER: int = 1
const TICK: int = 2
const VIEW: int = 3
const OUT_SIZE: int = 4

var _journal: Array = []


func before_test() -> void:
	_journal = []


## Four controllers out of player order, one of them not due: the three due ones think once each,
## in ascending player order and, for the two of player 2, in list order. Each gets its own new
## view of its own player at the World's tick, and appends after what `out` held, so the human's
## command stays first.
func test_due_controllers_think_in_player_order_each_on_a_fresh_view_of_its_player() -> void:
	var world: World = Rig.start()
	world.tick = 30
	var controllers: Array[AiController] = [
		_recorder("b", 2, 15, 0), _recorder("a", 1, 15, 0), _recorder("c", 2, 1, 0)
	]
	controllers.append(_recorder("late", 1, 15, 1))
	var human: Command = Command.move(1, PackedInt32Array([2]), 10500, 4500)
	var out: Array[Command] = [human]
	AiDriver.think_all(world, controllers, out)
	var order: Array = _journal.map(func(record: Array) -> Array: return record.slice(0, 3))
	assert_array(order).is_equal([["a", 1, 30], ["b", 2, 30], ["c", 2, 30]])
	(
		assert_array(_journal.map(func(record: Array) -> int: return record[OUT_SIZE]))
		. is_equal([1, 2, 3])
	)
	var views: Array = _journal.map(func(record: Array) -> PlayerView: return record[VIEW])
	assert_bool(is_same(views[0], views[1]) or is_same(views[1], views[2])).is_false()
	assert_bool(is_same(views[0], views[2])).is_false()
	var senders: Array[int] = []
	for command: Command in out:
		senders.append(command.player_id)
	assert_array(senders).is_equal([1, 1, 2, 2])
	assert_bool(is_same(out[0], human)).is_true()
	assert_int(out[1].type).is_equal(Command.Type.STOP)
	# The driver changes neither the World nor the list of controllers.
	assert_array([world.tick, controllers.size(), world.dropped_commands]).is_equal([30, 4, 0])


## Three players interleaved, every one due: each thinks exactly once, the players ascending and
## the two of one player in list order, wherever they stand in the list.
func test_interleaved_players_think_once_each_ascending_and_in_list_order_within_a_player() -> void:
	var world: World = Rig.start()
	var controllers: Array[AiController] = [
		_recorder("d", 3, 1, 0),
		_recorder("b", 2, 1, 0),
		_recorder("e", 3, 1, 0),
		_recorder("c", 2, 1, 0),
		_recorder("a", 1, 1, 0),
	]
	var out: Array[Command] = []
	AiDriver.think_all(world, controllers, out)
	var order: Array = _journal.map(func(record: Array) -> Array: return record.slice(0, 2))
	assert_array(order).is_equal([["a", 1], ["b", 2], ["c", 2], ["d", 3], ["e", 3]])
	assert_int(out.size()).is_equal(5)


## A controller thinks on the ticks with `(tick + think_offset) % think_period == 0`: period 15
## and offset 8 (the shipped dummy's player 2) at ticks 7, 22 and 37 of 0 to 44; period 1 on every
## tick; a period of 0 or below counts as 1, so it thinks on every tick and divides by nothing.
func test_a_controller_thinks_on_the_ticks_its_period_and_offset_give() -> void:
	var world: World = Rig.start()
	var controllers: Array[AiController] = [
		_recorder("dummy", 2, 15, 8),
		_recorder("every", 1, 1, 0),
		_recorder("zero", 1, 0, 3),
		_recorder("negative", 1, -4, 0),
	]
	var out: Array[Command] = []
	for tick: int in 45:
		world.tick = tick
		AiDriver.think_all(world, controllers, out)
	var ticks: Dictionary[String, Array] = {}
	for record: Array in _journal:
		ticks.get_or_add(record[LABEL], []).append(record[TICK])
	assert_array(ticks["dummy"]).is_equal([7, 22, 37])
	for label: String in ["every", "zero", "negative"]:
		assert_array(ticks[label]).override_failure_message(label).is_equal(range(45))
	assert_int(out.size()).is_equal(3 + 3 * 45)


## Once `match_end_tick` is above 0 nothing thinks and `out` keeps what it held; a null entry and an
## empty list are skipped.
func test_nothing_thinks_after_the_end_and_a_null_entry_is_skipped() -> void:
	var world: World = Rig.start()
	var controllers: Array[AiController] = [null, _recorder("a", 1, 1, 0)]
	var out: Array[Command] = [Command.surrender(2)]
	world.match_end_tick = 5
	world.winner = 1
	AiDriver.think_all(world, controllers, out)
	assert_array([_journal.size(), out.size()]).is_equal([0, 1])
	world.match_end_tick = 0
	AiDriver.think_all(world, controllers, out)
	var none: Array[AiController] = []
	AiDriver.think_all(world, none, out)
	assert_array([_journal.size(), out.size()]).is_equal([1, 2])
	assert_array(_journal[0].slice(0, 3)).is_equal(["a", 1, 0])


## think_all returns how many controllers thought: the due ones, 0 for a tick where none is due, for
## an empty list, a list of nulls and a match that has ended.
func test_think_all_returns_the_number_of_controllers_that_thought() -> void:
	var world: World = Rig.start()
	var controllers: Array[AiController] = [
		_recorder("a", 1, 15, 0), _recorder("b", 2, 15, 0), _recorder("c", 2, 15, 3), null
	]
	var out: Array[Command] = []
	world.tick = 30
	assert_int(AiDriver.think_all(world, controllers, out)).is_equal(2)
	world.tick = 27
	assert_int(AiDriver.think_all(world, controllers, out)).is_equal(1)
	world.tick = 31
	assert_int(AiDriver.think_all(world, controllers, out)).is_equal(0)
	var none: Array[AiController] = []
	assert_int(AiDriver.think_all(world, none, out)).is_equal(0)
	var nulls: Array[AiController] = [null, null]
	assert_int(AiDriver.think_all(world, nulls, out)).is_equal(0)
	world.tick = 30
	world.match_end_tick = 5
	world.winner = 1
	assert_int(AiDriver.think_all(world, controllers, out)).is_equal(0)


## lagged_tick (ADR 0038 section 1): the Commands of the thinks of tick T are kept, and the call of
## tick T+1 appends them after the human's, then lets the controllers due at T+1 think on the view
## of T+1. Nothing is lost, doubled or reordered: the order is the human's, the batch's in think
## order.
func test_lagged_tick_applies_the_batch_of_the_tick_before_after_the_humans_commands() -> void:
	var world: World = Rig.start()
	var controllers: Array[AiController] = [_recorder("b", 2, 15, 0), _recorder("a", 1, 15, 0)]
	var batch: AiBatch = AiBatch.new()
	var out: Array[Command] = []
	world.tick = 30
	assert_int(AiDriver.lagged_tick(world, controllers, out, batch)).is_equal(2)
	assert_array(out).is_empty()
	assert_bool(batch.pending).is_true()
	assert_array(batch.commands.map(func(c: Command) -> int: return c.player_id)).is_equal([1, 2])
	world.tick = 31
	var human: Command = Command.move(1, PackedInt32Array([2]), 10500, 4500)
	out.append(human)
	assert_int(AiDriver.lagged_tick(world, controllers, out, batch)).is_equal(0)
	var senders: Array[int] = []
	for command: Command in out:
		senders.append(command.player_id)
	assert_array(senders).is_equal([1, 1, 2])
	assert_bool(is_same(out[0], human)).is_true()
	assert_bool(batch.pending).is_false()
	assert_array(batch.commands).is_empty()
	# The views were of tick 30, the one tick the controllers were due.
	assert_array(_journal.map(func(record: Array) -> int: return record[TICK])).is_equal([30, 30])
	# A tick with nothing pending and nobody due collects nothing.
	world.tick = 32
	out.clear()
	AiDriver.lagged_tick(world, controllers, out, batch)
	assert_array(out).is_empty()


## A batch collected after the end of the match is dropped unsent, and nothing thinks.
func test_lagged_tick_drops_a_batch_collected_after_the_end() -> void:
	var world: World = Rig.start()
	var controllers: Array[AiController] = [_recorder("a", 1, 15, 0)]
	var batch: AiBatch = AiBatch.new()
	var out: Array[Command] = []
	world.tick = 30
	AiDriver.lagged_tick(world, controllers, out, batch)
	assert_bool(batch.pending).is_true()
	world.tick = 31
	world.match_end_tick = 30
	world.winner = 1
	assert_int(AiDriver.lagged_tick(world, controllers, out, batch)).is_equal(0)
	assert_array(out).is_empty()
	assert_bool(batch.pending).is_false()
	assert_array(batch.commands).is_empty()
	assert_int(_journal.size()).is_equal(1)


## clear() drops a pending batch, with its time, and collect() reports the time of the batch it
## took (0 when it took none).
func test_the_batch_clears_and_reports_the_time_of_the_batch_it_collected() -> void:
	var batch: AiBatch = AiBatch.new()
	var out: Array[Command] = []
	batch.commands.append(Command.stop(1, PackedInt32Array()))
	batch.pending = true
	batch.usec = 40
	assert_int(batch.collect(out, false)).is_equal(1)
	assert_array([batch.collected_usec, batch.usec, batch.pending]).is_equal([40, 0, false])
	assert_int(batch.collect(out, false)).is_equal(0)
	assert_int(batch.collected_usec).is_equal(0)
	batch.commands.append(Command.stop(1, PackedInt32Array()))
	batch.pending = true
	batch.clear()
	assert_array([batch.commands.size(), batch.pending]).is_equal([0, false])
	assert_int(batch.collect(out, false)).is_equal(0)
	assert_int(out.size()).is_equal(1)


## The slot table (ADR 0065 sections 1 to 3 and 9): per seating, the think ticks, the tick the
## slot's Commands land in, how many land, and `lag_ticks` of every view. Rows: label, seats as
## [player, period, offset], think ticks of the first slot, landing tick, lag.
func test_slots_land_together_after_the_last_think_and_a_lone_seat_lands_next_tick() -> void:
	var rows: Array = [
		["one seat", [[1, 5, 0]], [0], 1, 1],
		["two seats", [[1, 5, 0], [2, 5, 4]], [0, 1], 2, 2],
		["human and three", [[2, 5, 4], [3, 5, 3], [4, 5, 2]], [1, 2, 3], 4, 3],
		["four seats", [[1, 5, 0], [2, 5, 4], [3, 5, 3], [4, 5, 2]], [0, 1, 2, 3], 4, 4],
		["same tick", [[1, 5, 0], [2, 5, 0]], [0, 0], 1, 1],
		["period one pair", [[1, 1, 0], [2, 1, 0]], [0, 0], 1, 1],
		["dummy pair", [[1, 15, 9], [2, 15, 8]], [6, 7], 8, 2],
	]
	for row: Array in rows:
		_journal.clear()
		var seats: Array = row[1]
		var controllers: Array[AiController] = []
		for seat: Array in seats:
			controllers.append(_recorder("p%d" % seat[0], seat[0], seat[1], seat[2]))
		var landed: Array[int] = []
		var world: World = Rig.start()
		var batch: AiBatch = AiBatch.new()
		for tick: int in range(row[2][0], row[3] + 1):
			world.tick = tick
			var out: Array[Command] = []
			AiDriver.lagged_tick(world, controllers, out, batch)
			if tick == row[3]:
				landed.append(out.size())
			else:
				assert_array(out).override_failure_message(str(row[0])).is_empty()
		# The seats' Commands of the slot, all of them, in the landing tick; a seat that thought
		# again at the landing tick (period one) adds its own to the next slot.
		assert_int(landed[0]).override_failure_message(str(row[0])).is_equal(seats.size())
		var views: Array = _journal.slice(0, seats.size())
		for record: Array in views:
			assert_int(record[VIEW].tick).override_failure_message(str(row[0])).is_equal(row[2][0])
			assert_int(record[VIEW].lag_ticks).override_failure_message(str(row[0])).is_equal(
				row[4]
			)


## lands_at and lag_of on their own: the mask of the thinkers so far decides.
func test_lands_at_and_lag_of_follow_the_mask() -> void:
	var controllers: Array[AiController] = [
		_recorder("a", 1, 5, 0), _recorder("b", 2, 5, 4), _recorder("c", 3, 5, 3)
	]
	# Residues 0, 1 and 2: a slot of three ticks, landing at 3.
	assert_int(AiDriver.lag_of(controllers, 0, 0)).is_equal(3)
	assert_int(AiDriver.lag_of(controllers, 5, 0)).is_equal(3)
	assert_int(AiDriver.lag_of(controllers, 1, 1)).is_equal(2)  # Seat a thought; b and c to come.
	assert_int(AiDriver.lag_of(controllers, 3, 0)).is_equal(0)  # Nobody due.
	assert_bool(AiDriver.lands_at(controllers, 1, 1)).is_false()
	assert_bool(AiDriver.lands_at(controllers, 2, 3)).is_false()
	assert_bool(AiDriver.lands_at(controllers, 3, 7)).is_true()
	assert_bool(AiDriver.lands_at(controllers, 5, 7)).is_true()  # a is due again: a new slot.
	assert_bool(AiDriver.lands_at(controllers, 3, 0)).is_false()  # No slot open.
	assert_bool(AiDriver.lands_at(controllers, 0, 1)).is_true()  # a is due and already in the mask.
	var none: Array[AiController] = []
	assert_int(AiDriver.lag_of(none, 0, 0)).is_equal(0)
	assert_bool(AiDriver.lands_at(none, 0, 0)).is_false()


## A due seat already in the mask closes the slot even when another controller is due too and has
## not thought in it (ADR 0065 section 1: none of the due controllers has thought yet).
func test_a_due_seat_in_the_mask_closes_the_slot_although_another_is_due() -> void:
	var controllers: Array[AiController] = [_recorder("a", 1, 5, 0), _recorder("b", 2, 10, 5)]
	assert_bool(AiDriver.lands_at(controllers, 5, 1)).is_true()
	assert_bool(AiDriver.slot_goes_on(controllers, 5, 1)).is_false()
	assert_bool(AiDriver.slot_goes_on(controllers, 5, 0)).is_true()


## collect() drops the held part on the end by itself, and build_views() hands off only the queued
## views due at the tick: an older entry is dropped, a later one waits.
func test_collect_drops_the_slot_at_the_end_and_the_queue_hands_off_only_the_due_views() -> void:
	var batch: AiBatch = AiBatch.new()
	var out: Array[Command] = []
	batch.held.append(Command.stop(1, PackedInt32Array()))
	batch.slot_mask = 1
	assert_int(batch.collect(out, true, true)).is_equal(0)
	assert_array([out.size(), batch.held.size(), batch.slot_mask]).is_equal([0, 0, 0])
	var world: World = Rig.start()
	var controllers: Array[AiController] = [_recorder("a", 1, 5, 0), _recorder("b", 2, 5, 4)]
	world.tick = 4
	batch.slot_mask = 1
	for tick: int in [3, 4, 6]:
		batch.queued_controllers.append(controllers[1])
		batch.queued_views.append(PlayerView.of(world, 2))
		batch.queued_strengths.append(null)
		batch.queued_tick.append(tick)
		batch.queued_usec.append(5)
	# The stale entry of tick 3 is a driver bug: it is dropped, and says so.
	var made: Array[int] = []
	(
		assert_error(func() -> void: made.append(AiDriver.build_views(world, controllers, batch)))
		. is_push_error("AiDriver: a view queued for tick 3 was never thought on (tick 4)")
	)
	assert_array(made).is_equal([1])
	assert_array([batch.queued_tick, batch.carried_usec, batch.slot_mask]).is_equal(
		[PackedInt32Array([6]), 5, 3]
	)


## A controller list with a null entry and a list bigger than the mask's bits still answers.
func test_a_null_entry_never_joins_a_slot() -> void:
	var controllers: Array[AiController] = [null, _recorder("a", 1, 5, 0)]
	assert_int(AiDriver.lag_of(controllers, 0, 0)).is_equal(1)
	assert_bool(AiDriver.lands_at(controllers, 1, 2)).is_true()


## The held part never reaches `out` before the landing, and the match's end and clear() drop it.
func test_a_held_part_is_dropped_by_the_end_and_by_clear() -> void:
	var controllers: Array[AiController] = [_recorder("a", 1, 5, 0), _recorder("b", 2, 5, 4)]
	var world: World = Rig.start()
	var batch: AiBatch = AiBatch.new()
	var out: Array[Command] = []
	AiDriver.lagged_tick(world, controllers, out, batch)
	world.tick = 1
	AiDriver.lagged_tick(world, controllers, out, batch)
	assert_array([out.size(), batch.held.size(), batch.slot_mask]).is_equal([0, 1, 3])
	world.tick = 2
	world.match_end_tick = 1
	world.winner = 1
	AiDriver.lagged_tick(world, controllers, out, batch)
	assert_array([out.size(), batch.held.size(), batch.slot_mask]).is_equal([0, 0, 0])
	assert_bool(batch.queued_views.is_empty()).is_true()
	world.match_end_tick = 0
	world.tick = 0
	AiDriver.lagged_tick(world, controllers, out, batch)
	assert_int(batch.queued_views.size()).is_equal(1)
	batch.clear()
	assert_array([batch.held.size(), batch.slot_mask, batch.queued_views.size()]).is_equal(
		[0, 0, 0]
	)


## ADR 0069 section 2 (ADAPT2): an OpponentAi with an `adapt_target` is handed that player's
## strength, read at its view's tick, on both paths; one with target 0 and any other controller get
## none. In the lagged path the second seat of a slot thinks a tick later on the view, and the
## strength, of the slot's first tick.
func test_an_adapting_seat_gets_the_targets_strength_at_its_view_tick() -> void:
	var world: World = Rig.start()
	var adapting: AiController = StrengthAi.new()
	adapting.player_id = 2
	adapting.think_period = 5
	adapting.set(&"adapt_target", 1)
	var plain: AiController = StrengthAi.new()
	plain.player_id = 2
	plain.think_period = 5
	var out: Array[Command] = []
	world.tick = 10
	AiDriver.think_all(world, [adapting, plain], out)
	var record: Array = adapting.get(&"journal")[0]
	var strength: SideStrength = record[1]
	assert_int(strength.player).is_equal(1)
	assert_int(strength.tick).is_equal(10)
	assert_int(strength.army_value).is_equal(SideStrength.of(world, 1).army_value)
	assert_object(plain.get(&"journal")[0][1]).is_null()
	assert_object(AiDriver.strength_for(world, _recorder("x", 2, 5, 0))).is_null()
	var off: AiController = StrengthAi.new()  # Hard: the cap off, so no read, target or not.
	off.player_id = 2
	off.set(&"adapt_target", 1)
	(off.get(&"adapt") as AiAdapt).army_percent = 0
	assert_object(AiDriver.strength_for(world, off)).is_null()
	var first: AiController = StrengthAi.new()
	first.player_id = 1
	first.think_period = 5
	first.set(&"adapt_target", 2)
	var second: AiController = StrengthAi.new()
	second.player_id = 2
	second.think_period = 5
	second.think_offset = 4
	second.set(&"adapt_target", 1)
	var batch: AiBatch = AiBatch.new()
	for tick: int in range(0, 3):
		world.tick = tick
		AiDriver.lagged_tick(world, [first, second], out, batch)
	var late: Array = second.get(&"journal")[0]
	assert_int(late[0]).is_equal(0)
	assert_int((late[1] as SideStrength).tick).is_equal(0)
	assert_int((late[1] as SideStrength).player).is_equal(1)
	assert_int((first.get(&"journal")[0][1] as SideStrength).player).is_equal(2)
	assert_array(batch.turn_strengths).is_empty()
	assert_array(batch.queued_strengths).is_empty()


## A recording controller of `player` with `label`, `period` and `offset`, on the case's journal.
func _recorder(label: String, player: int, period: int, offset: int) -> AiController:
	var controller: AiController = RecordingAi.new()
	controller.player_id = player
	controller.think_period = period
	controller.think_offset = offset
	controller.set(&"label", label)
	controller.set(&"journal", _journal)
	return controller
