extends GdUnitTestSuite
## CommanderQueue (ADR 0057 Amendment 1, plan 2026-11-30-commander-voice section 3), pure: one line
## at a time by priority and age, the gap after a line, cooldowns, merged counts, stale lines, the
## suppression of an attack line by a loss, the cut rule against a playing line, the quiet start,
## the turn through a list's lines, and fixed array sizes under many offers.

const E: GDScript = preload("res://game/view/audio/CommanderEventDef.gd")


## Settings with the given events (id -> [priority, cooldown, merge, stale, cuts_in]) and the
## gap, the quiet start and the cut bound of the plan.
func _settings(rows: Dictionary) -> CommanderVoiceSettings:
	var settings: CommanderVoiceSettings = CommanderVoiceSettings.new()
	settings.gap_ms = 300
	settings.start_quiet_ms = 2000
	settings.cut_over_max = 3
	for id: StringName in rows:
		var row: Array = rows[id]
		var def: CommanderEventDef = CommanderEventDef.new()
		def.id = id
		def.priority = row[0]
		def.cooldown_ms = row[1]
		def.merge_ms = row[2]
		def.stale_ms = row[3]
		def.cuts_in = row[4]
		settings.events.append(def)
	return settings


func _queue(rows: Dictionary) -> CommanderQueue:
	return CommanderQueue.make(_settings(rows))


func _slot(queue: CommanderQueue, id: StringName) -> int:
	return queue.index_of(id)


func test_every_event_id_has_a_slot_in_the_plans_order() -> void:
	var queue: CommanderQueue = _queue({})
	assert_int(E.IDS.size()).is_equal(13)
	for i: int in E.IDS.size():
		assert_int(queue.index_of(E.IDS[i])).is_equal(i)
		assert_str(String(queue.id_of(i))).is_equal(String(E.IDS[i]))
	assert_int(queue.index_of(&"no_such_event")).is_equal(CommanderQueue.NONE)


func test_the_highest_priority_plays_first_and_the_oldest_on_a_tie() -> void:
	var queue: CommanderQueue = _queue(
		{
			E.QUEUED_UNIT: [1, 0, 0, 10000, false],
			E.LOW_POWER: [4, 0, 0, 10000, false],
			E.STRIKE_READY: [4, 0, 0, 10000, false],
		}
	)
	assert_bool(queue.offer(_slot(queue, E.QUEUED_UNIT), 100)).is_true()
	assert_bool(queue.offer(_slot(queue, E.STRIKE_READY), 200)).is_true()
	assert_bool(queue.offer(_slot(queue, E.LOW_POWER), 300)).is_true()
	assert_int(queue.pick(400)).is_equal(_slot(queue, E.STRIKE_READY))
	queue.line_ended(1400)
	assert_int(queue.pick(1500)).is_equal(CommanderQueue.NONE)  # Inside the 300 ms gap.
	assert_int(queue.pick(1700)).is_equal(_slot(queue, E.LOW_POWER))
	queue.line_ended(2700)
	assert_int(queue.pick(3000)).is_equal(_slot(queue, E.QUEUED_UNIT))
	assert_int(queue.pick(9000)).is_equal(CommanderQueue.NONE)


func test_nothing_new_starts_while_a_line_plays_unless_it_cuts_in() -> void:
	var queue: CommanderQueue = _queue(
		{E.LOW_POWER: [4, 0, 0, 10000, false], E.BASE_ATTACKED: [5, 0, 0, 10000, true]}
	)
	queue.offer(_slot(queue, E.LOW_POWER), 0)
	assert_int(queue.pick(10, CommanderQueue.UNIT_LINE)).is_equal(CommanderQueue.NONE)
	assert_bool(queue.is_pending(_slot(queue, E.LOW_POWER))).is_true()
	queue.offer(_slot(queue, E.BASE_ATTACKED), 20)
	# A cutting line over a unit line (0) or a commander line of priority 3 or less: yes.
	assert_int(queue.pick(30, CommanderQueue.UNIT_LINE)).is_equal(_slot(queue, E.BASE_ATTACKED))
	queue.offer(_slot(queue, E.BASE_ATTACKED), 40)  # Inside no cooldown (0): waits again.
	assert_int(queue.pick(50, 3)).is_equal(_slot(queue, E.BASE_ATTACKED))
	queue.offer(_slot(queue, E.BASE_ATTACKED), 60)
	# Over a line of priority 4 or 5: no; it waits for the end.
	assert_int(queue.pick(70, 4)).is_equal(CommanderQueue.NONE)
	assert_int(queue.pick(80, 5)).is_equal(CommanderQueue.NONE)
	queue.line_ended(100)
	assert_int(queue.pick(400)).is_equal(_slot(queue, E.BASE_ATTACKED))


func test_an_offer_inside_the_cooldown_after_a_line_is_dropped() -> void:
	var queue: CommanderQueue = _queue({E.LOW_POWER: [4, 30000, 0, 10000, false]})
	var slot: int = _slot(queue, E.LOW_POWER)
	queue.offer(slot, 0)
	assert_int(queue.pick(0)).is_equal(slot)
	queue.line_ended(1000)
	assert_bool(queue.offer(slot, 29999)).is_false()
	assert_int(queue.pick(31000)).is_equal(CommanderQueue.NONE)
	assert_bool(queue.offer(slot, 30000)).is_true()
	assert_int(queue.pick(30000)).is_equal(slot)


func test_offers_inside_the_merge_window_count_and_later_ones_are_dropped() -> void:
	var queue: CommanderQueue = _queue(
		{E.UNIT_READY: [2, 0, 1500, 5000, false], E.CANT_AFFORD: [2, 0, 0, 5000, false]}
	)
	var ready: int = _slot(queue, E.UNIT_READY)
	assert_bool(queue.offer(ready, 0)).is_true()
	assert_bool(queue.offer(ready, 700, 2)).is_true()
	assert_bool(queue.offer(ready, 1500)).is_true()
	assert_bool(queue.offer(ready, 1501)).is_false()
	assert_int(queue.pick(1600)).is_equal(ready)
	assert_int(queue.picked_count()).is_equal(4)
	var broke: int = _slot(queue, E.CANT_AFFORD)
	assert_bool(queue.offer(broke, 2000)).is_true()
	assert_bool(queue.offer(broke, 2001)).is_false()  # No merge: one waiting line only.
	queue.line_ended(1700)
	assert_int(queue.pick(2100)).is_equal(broke)
	assert_int(queue.picked_count()).is_equal(1)


func test_a_waiting_line_older_than_its_stale_time_is_dropped_unheard() -> void:
	var queue: CommanderQueue = _queue({E.QUEUED_STRUCTURE: [1, 0, 0, 800, false]})
	var slot: int = _slot(queue, E.QUEUED_STRUCTURE)
	queue.offer(slot, 0)
	assert_int(queue.pick(500, 2)).is_equal(CommanderQueue.NONE)
	assert_int(queue.pick(801)).is_equal(CommanderQueue.NONE)
	assert_bool(queue.is_pending(slot)).is_false()
	queue.offer(slot, 900)
	assert_int(queue.pick(1700)).is_equal(slot)  # Exactly 800 ms old: still played.


func test_a_loss_clears_a_waiting_attack_line_and_silences_it_after_it_plays() -> void:
	var settings: CommanderVoiceSettings = _settings(
		{E.BASE_ATTACKED: [5, 0, 0, 3000, true], E.BUILDING_LOST: [5, 0, 0, 4000, true]}
	)
	var lost: CommanderEventDef = settings.event_of(E.BUILDING_LOST)
	lost.suppresses = [E.BASE_ATTACKED]
	lost.suppress_ms = 2000
	var queue: CommanderQueue = CommanderQueue.make(settings)
	var attacked: int = _slot(queue, E.BASE_ATTACKED)
	queue.offer(attacked, 0)
	queue.offer(_slot(queue, E.BUILDING_LOST), 100)
	assert_bool(queue.is_pending(attacked)).is_false()
	assert_int(queue.pick(200)).is_equal(_slot(queue, E.BUILDING_LOST))
	assert_bool(queue.offer(attacked, 2199)).is_false()
	assert_bool(queue.offer(attacked, 2200)).is_true()


func test_the_quiet_start_takes_no_offer_and_a_new_match_forgets_the_last() -> void:
	var queue: CommanderQueue = _queue({E.LOW_POWER: [4, 30000, 0, 10000, false]})
	var slot: int = _slot(queue, E.LOW_POWER)
	queue.offer(slot, 0)
	assert_int(queue.pick(0)).is_equal(slot)
	queue.begin(5000)
	assert_bool(queue.offer(slot, 6999)).is_false()
	# A new match forgets the last match's cooldown.
	assert_bool(queue.offer(slot, 7000)).is_true()
	queue.clear()
	assert_bool(queue.is_pending(slot)).is_false()


func test_an_event_without_a_def_and_a_bad_offer_are_dropped() -> void:
	var queue: CommanderQueue = _queue({E.LOW_POWER: [4, 0, 0, 10000, false]})
	assert_bool(queue.offer(_slot(queue, E.STRIKE_READY), 0)).is_false()
	assert_bool(queue.offer(CommanderQueue.NONE, 0)).is_false()
	assert_bool(queue.offer(99, 0)).is_false()
	assert_bool(queue.offer(_slot(queue, E.LOW_POWER), 0, 0)).is_false()


func test_a_list_plays_its_lines_in_turn_and_unit_ready_takes_its_count_bucket() -> void:
	var queue: CommanderQueue = _queue({})
	var lines: CommanderLineSet = CommanderLineSet.new()
	var a: AudioStream = AudioStreamWAV.new()
	var b: AudioStream = AudioStreamWAV.new()
	var two: AudioStream = AudioStreamWAV.new()
	var many: AudioStream = AudioStreamWAV.new()
	lines.lists = [_list(E.UNIT_READY, 1, [a, b]), _list(E.UNIT_READY, 2, [two])]
	lines.lists.append(_list(E.UNIT_READY, 4, [many]))
	var ready: int = queue.index_of(E.UNIT_READY)
	assert_object(queue.next_line(lines, ready, 1)).is_same(a)
	assert_object(queue.next_line(lines, ready, 1)).is_same(b)
	assert_object(queue.next_line(lines, ready, 1)).is_same(a)
	assert_object(queue.next_line(lines, ready, 3)).is_same(two)
	assert_object(queue.next_line(lines, ready, 9)).is_same(many)
	assert_object(queue.next_line(lines, queue.index_of(E.LOW_POWER), 1)).is_null()
	assert_object(queue.next_line(null, ready, 1)).is_null()
	assert_bool(lines.is_empty()).is_false()
	assert_bool(CommanderLineSet.new().is_empty()).is_true()


func test_ten_thousand_offers_and_picks_keep_the_arrays_their_size() -> void:
	var rows: Dictionary = {}
	for id: StringName in E.IDS:
		rows[id] = [1 + E.IDS.find(id) % 5, 500, 300, 2000, E.IDS.find(id) % 4 == 0]
	var queue: CommanderQueue = _queue(rows)
	var played: int = 0
	for step: int in 10000:
		var now: int = 2000 + step * 37
		queue.offer(step % 13, now, 1 + step % 3)
		if queue.pick(now, CommanderQueue.NONE if step % 5 else CommanderQueue.UNIT_LINE) >= 0:
			played += 1
			queue.line_ended(now + 20)
	assert_int(played).is_greater(0)
	for array: Variant in [queue._pending, queue._count, queue._first, queue._played]:
		assert_int(array.size()).is_equal(13)
	assert_int(queue._suppresses.size()).is_equal(13)
	assert_int(queue._turns.size()).is_equal(0)


func _list(event: StringName, count_min: int, streams: Array) -> CommanderLineList:
	var list: CommanderLineList = CommanderLineList.new()
	list.event = event
	list.count_min = count_min
	list.streams.assign(streams)
	return list
