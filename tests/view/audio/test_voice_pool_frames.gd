extends GdUnitTestSuite
## The per-frame start limit of world voices (row 211, Michael, 2026-12-16): at most
## `voices_started_per_frame` world players start in one frame, the rest wait in the order they
## were asked for and start in the next frames; none is dropped that the pool's own rules (the
## tick budget, priorities, `max_voices`, steals) would not have refused or cut anyway. With no
## more voices in a frame than the limit, every call is the same as without the limit. Frames are
## driven by hand through `frame_clock`; nothing here reads a clock.

const RecordingPool: GDScript = preload("res://tests/view/audio/support/recording_pool.gd")
const SETTINGS_PATH: String = "res://data/audio_settings.tres"
## A limit no frame reaches: the pool as it was before the limit.
const UNLIMITED: int = 1000
## The `starts` columns of RecordingPool.
const AT_FRAME: int = 0
const AT_SLOT: int = 1
const AT_POINT: int = 3

var _frame: int = 0
var _settings: AudioSettings
var _stream: AudioStream


func before_test() -> void:
	_frame = 0
	_settings = load(SETTINGS_PATH) as AudioSettings
	_stream = PlaceholderTone.make(440, 200, 0)


func _pool(per_frame: int, voices: int = 0) -> RecordingPool:
	var settings: AudioSettings = _settings.duplicate() as AudioSettings
	settings.voices_started_per_frame = per_frame
	if voices > 0:
		settings.world_voices = voices
	var pool: RecordingPool = auto_free(RecordingPool.new())
	add_child(pool)
	pool.setup(settings)
	pool.frame_clock = func() -> int: return _frame
	return pool


## Request `n` of a burst: its point is its number, so a start names its request.
func _ask(pool: VoicePool, n: int, priority: int = 0, cue: StringName = &"shot") -> bool:
	return pool.play_world(_stream, Vector2(n, 0), cue, priority)


func _next_frame(pool: VoicePool) -> void:
	_frame += 1
	pool.pump()


func _numbers(pool: RecordingPool) -> Array[int]:
	var numbers: Array[int] = []
	for start: Array in pool.starts:
		numbers.append(int((start[AT_POINT] as Vector2).x))
	return numbers


func _started_in(pool: RecordingPool, frame: int) -> int:
	var count: int = 0
	for start: Array in pool.starts:
		if int(start[AT_FRAME]) == frame:
			count += 1
	return count


func test_the_limit_is_the_data_files_number() -> void:
	assert_int(_settings.voices_started_per_frame).is_equal(2)
	for per_frame: int in [1, 3]:
		var pool: RecordingPool = _pool(per_frame)
		for n: int in 5:
			assert_bool(_ask(pool, n)).is_true()
		assert_int(pool.starts.size()).is_equal(per_frame)
		assert_int(pool.held_world()).is_equal(5 - per_frame)


func test_a_burst_of_ten_keeps_its_order_and_the_limit_of_each_frame() -> void:
	var per_frame: int = _settings.voices_started_per_frame
	var pool: RecordingPool = _pool(per_frame)
	for n: int in 10:
		assert_bool(_ask(pool, n)).is_true()  # Each one has its slot at once.
	assert_int(pool.active_world()).is_equal(10)
	var frames: int = 0
	while pool.held_world() > 0:
		_next_frame(pool)
		frames += 1
	# The backlog drains at the limit: ten voices take ceil(10 / N) frames, the first one included.
	assert_int(frames + 1).is_equal(ceili(10.0 / per_frame))
	assert_array(_numbers(pool)).is_equal([0, 1, 2, 3, 4, 5, 6, 7, 8, 9])
	for frame: int in frames + 1:
		assert_int(_started_in(pool, frame)).is_less_equal(per_frame)
	for start: Array in pool.starts:
		var n: int = int((start[AT_POINT] as Vector2).x)
		assert_int(int(start[AT_FRAME])).is_equal(n / per_frame)
	_next_frame(pool)
	assert_int(pool.starts.size()).is_equal(10)  # Nothing more once the queue is empty.


func test_up_to_twice_the_limit_in_a_frame_starts_at_most_one_frame_late() -> void:
	var per_frame: int = _settings.voices_started_per_frame
	for burst: int in range(1, 2 * per_frame + 1):
		_frame = 0
		var pool: RecordingPool = _pool(per_frame)
		for n: int in burst:
			_ask(pool, n)
		# The next frame is as busy, and its voices are asked for before the pump runs.
		_frame = 1
		for n: int in burst:
			_ask(pool, 100 + n)
		pool.pump()
		for start: Array in pool.starts:
			if (start[AT_POINT] as Vector2).x < 100:
				assert_int(int(start[AT_FRAME])).is_less_equal(1)
		var first_frame: int = 0
		for n: int in _numbers(pool):
			if n < 100:
				first_frame += 1
		assert_int(first_frame).override_failure_message("burst %d" % burst).is_equal(burst)
		assert_int(_started_in(pool, 1)).is_less_equal(per_frame)


func test_with_no_more_than_the_limit_a_frame_every_call_is_as_without_the_limit() -> void:
	var per_frame: int = _settings.voices_started_per_frame
	var limited: RecordingPool = _pool(per_frame)
	var plain: RecordingPool = _pool(UNLIMITED)
	var cues: Array[StringName] = [&"a", &"b", &"c", &"d"]
	var other: AudioStream = PlaceholderTone.make(660, 200, 0)
	var n: int = 0
	# 60 frames, a tick every 4, 16 voices: the pool fills, steals by priority, by `max_voices`
	# and by the spent tick budget, and refuses.
	for frame: int in 60:
		_frame = frame
		if frame % 4 == 0:
			limited.begin_tick()
			plain.begin_tick()
		for r: int in [1, 2, 0, 2, 1][frame % 5]:
			n += 1
			var cue: StringName = cues[(frame + r) % cues.size()]
			var priority: int = (frame * 7 + r) % 4
			var max_voices: int = 2 if cue == &"d" else 0
			var stream: AudioStream = _stream if n % 3 == 0 else other
			var at: Vector2 = Vector2(n % 7, frame % 3)
			var db: float = -float(frame % 5)
			var pitch: float = 1.0 + 0.01 * float(n % 3)
			var got: bool = limited.play_world(stream, at, cue, priority, max_voices, db, pitch)
			var want: bool = plain.play_world(stream, at, cue, priority, max_voices, db, pitch)
			assert_bool(got).override_failure_message("request %d" % n).is_equal(want)
			assert_int(limited.held_world()).is_equal(0)
		limited.pump()
		plain.pump()
		assert_array(limited.starts).is_equal(plain.starts)
		for i: int in limited.world_capacity():
			var player: AudioStreamPlayer2D = limited._world[i]
			var twin: AudioStreamPlayer2D = plain._world[i]
			assert_bool(player.playing).is_equal(twin.playing)
			assert_object(player.stream).is_same(twin.stream)
			assert_vector(player.global_position).is_equal(twin.global_position)
			assert_float(player.volume_db).is_equal(twin.volume_db)
			assert_float(player.pitch_scale).is_equal(twin.pitch_scale)
			assert_str(String(limited._world_slots[i].cue)).is_equal(plain._world_slots[i].cue)
	assert_int(n).is_greater(limited.world_capacity() * 2)


func test_nothing_is_dropped_that_the_pools_rules_would_not_have_cut() -> void:
	var limited: RecordingPool = _pool(_settings.voices_started_per_frame)
	var plain: RecordingPool = _pool(UNLIMITED)
	var cues: Array[StringName] = [&"a", &"b", &"c", &"d"]
	var granted: Array[int] = []
	var most_held: int = 0
	var n: int = 0
	# Bursts of up to 5 a frame, a tick every 4 frames: the backlog spans frames and ticks.
	for frame: int in 48:
		_frame = frame
		if frame % 4 == 0:
			limited.begin_tick()
			plain.begin_tick()
		limited.pump()
		plain.pump()
		for r: int in [0, 5, 1, 3, 2, 4][frame % 6]:
			n += 1
			var cue: StringName = cues[(frame + r) % cues.size()]
			var priority: int = (r * 5 + frame) % 4
			var max_voices: int = 2 if cue == &"d" else 0
			var at: Vector2 = Vector2(n, 0)
			var got: bool = limited.play_world(_stream, at, cue, priority, max_voices)
			var want: bool = plain.play_world(_stream, at, cue, priority, max_voices)
			# The same voices get a slot: the limit changes when they start, not whether.
			assert_bool(got).override_failure_message("request %d" % n).is_equal(want)
			if got:
				granted.append(n)
		most_held = maxi(most_held, limited.held_world())
	assert_int(most_held).is_greater(_settings.voices_started_per_frame)  # A backlog over frames.
	while limited.held_world() > 0:
		_next_frame(limited)
	# The slot of each request, as the unlimited pool gave it.
	var slot_of: Dictionary[int, int] = {}
	for start: Array in plain.starts:
		slot_of[int((start[AT_POINT] as Vector2).x)] = int(start[AT_SLOT])
	var started: Dictionary[int, int] = {}
	for start: Array in limited.starts:
		started[int((start[AT_POINT] as Vector2).x)] = int(start[AT_SLOT])
	var cut: int = 0
	for request: int in granted:
		if started.has(request):
			assert_int(started[request]).is_equal(slot_of[request])
			continue
		# Not started: a later voice took its slot while it waited, as it would have cut it.
		var taken: bool = false
		for later: int in granted:
			if later > request and slot_of[later] == slot_of[request]:
				taken = true
				break
		assert_bool(taken).override_failure_message("request %d dropped" % request).is_true()
		cut += 1
	assert_int(started.size() + cut).is_equal(granted.size())
	assert_int(started.size()).is_greater(cut)
	for i: int in limited.world_capacity():
		assert_bool(limited._world_slots[i].busy).is_equal(plain._world_slots[i].busy)
		assert_str(String(limited._world_slots[i].cue)).is_equal(plain._world_slots[i].cue)


## Match end and leaving the match: what waits is dropped, its slots are freed, and nothing of
## the finished match starts in a later frame (no burst of starts either).
func test_end_ticking_drops_what_waits_and_frees_its_slots() -> void:
	var per_frame: int = _settings.voices_started_per_frame
	var pool: RecordingPool = _pool(per_frame)
	pool.begin_tick()
	for n: int in 6:
		_ask(pool, n)
	assert_int(pool.held_world()).is_equal(6 - per_frame)
	pool.end_ticking()
	assert_int(pool.held_world()).is_equal(0)
	assert_int(pool.active_world()).is_equal(per_frame)  # Only the ones that started.
	assert_int(pool.starts.size()).is_equal(per_frame)
	var playing: int = 0
	for i: int in pool.world_capacity():
		var player: AudioStreamPlayer2D = pool._world[i]
		var slot: VoicePool.Slot = pool._world_slots[i]
		assert_bool(slot.held).is_false()
		assert_object(slot.held_stream).is_null()
		if player.playing:
			playing += 1
			assert_bool(slot.busy).is_true()
		else:
			assert_bool(slot.busy).is_false()
	assert_int(playing).is_equal(per_frame)
	for _frame_after: int in 3:
		_next_frame(pool)
	pool.begin_tick()
	assert_int(pool.starts.size()).is_equal(per_frame)


## A dropped voice that had taken a sounding slot leaves that slot silent and free: its old voice
## was stopped when it was taken.
func test_end_ticking_after_a_waiting_steal_leaves_the_slot_silent_and_free() -> void:
	var pool: RecordingPool = _pool(1, 2)
	var other: AudioStream = PlaceholderTone.make(660, 200, 0)
	pool.play_world(_stream, Vector2.ZERO, &"a", 0)
	_next_frame(pool)
	pool.play_world(_stream, Vector2.ZERO, &"a", 0)
	assert_bool(pool.play_world(other, Vector2.ZERO, &"b", 5)).is_true()  # Steals slot 0, waits.
	pool.end_ticking()
	assert_bool(pool._world[0].playing).is_false()
	assert_bool(pool._world_slots[0].busy).is_false()
	assert_int(pool.active_world()).is_equal(1)
	_next_frame(pool)
	assert_bool(pool.play_world(_stream, Vector2(7, 0), &"c", 0)).is_true()  # The free slot.
	assert_vector(pool._world[0].global_position).is_equal(Vector2(7, 0))
	assert_bool(pool._world[0].playing).is_true()


func test_a_mute_or_sfx_step_zero_clears_what_waits() -> void:
	for bus_stop: bool in [false, true]:
		var pool: RecordingPool = _pool(_settings.voices_started_per_frame)
		for n: int in 5:
			_ask(pool, n)
		if bus_stop:
			pool.stop_voices(&"Sfx")
		else:
			pool.stop_all()
		assert_int(pool.held_world()).is_equal(0)
		assert_int(pool.active_world()).is_equal(0)
		for _frame_after: int in 3:
			_next_frame(pool)
		assert_int(pool.starts.size()).is_equal(_settings.voices_started_per_frame)


func test_a_late_finished_of_the_old_voice_keeps_a_waiting_slot_busy() -> void:
	var per_frame: int = _settings.voices_started_per_frame
	var pool: RecordingPool = _pool(per_frame)
	for n: int in per_frame:
		_ask(pool, n, 0, StringName("fill_%d" % n))
	# The frame's starts are spent: a voice that takes the first one's slot (`max_voices` 1) waits.
	var first: int = int(pool.starts[0][AT_SLOT])
	assert_bool(pool.play_world(_stream, Vector2(99, 0), &"fill_0", 0, 1)).is_true()
	assert_int(pool.held_world()).is_equal(1)
	pool._world[first].finished.emit()  # The old sound ends before the new one starts.
	assert_bool(pool._world_slots[first].busy).is_true()
	_next_frame(pool)
	var last: Array = pool.starts[-1]
	assert_int(int(last[AT_SLOT])).is_equal(first)
	assert_vector(last[AT_POINT] as Vector2).is_equal(Vector2(99, 0))
	assert_bool(bool(last[6])).is_true()  # Its player is stopped first, as for any busy slot.
	assert_bool(pool._world[first].playing).is_true()


func test_a_waiting_voice_on_a_free_slot_is_not_stopped_first() -> void:
	var pool: RecordingPool = _pool(1)
	_ask(pool, 0)
	_ask(pool, 1)
	_next_frame(pool)
	assert_bool(bool(pool.starts[1][6])).is_false()


func test_interface_voices_are_never_held() -> void:
	var pool: RecordingPool = _pool(_settings.voices_started_per_frame)
	for n: int in _settings.voices_started_per_frame + 2:
		_ask(pool, n)
	assert_int(pool.held_world()).is_equal(2)
	for n: int in pool.ui_capacity():
		assert_bool(pool.play_ui(_stream, StringName("click_%d" % n))).is_true()
	for player: AudioStreamPlayer in pool._ui:
		assert_bool(player.playing).is_true()
	assert_int(pool.held_world()).is_equal(2)


func _starts_by_frame(pool: RecordingPool, frames: int) -> Array[int]:
	var counts: Array[int] = []
	for frame: int in frames:
		counts.append(_started_in(pool, frame))
	return counts


## A frame that catches up on two ticks starts two ticks' share, and the next frame as many: two
## ticks of 2N voices each are all playing one frame after their own.
func test_a_frame_of_two_ticks_of_twice_the_limit_is_all_started_by_the_next_frame() -> void:
	var per_frame: int = _settings.voices_started_per_frame
	var pool: RecordingPool = _pool(per_frame)
	var n: int = 0
	for _tick: int in 2:
		pool.begin_tick()
		for _i: int in 2 * per_frame:
			assert_bool(_ask(pool, n)).is_true()
			n += 1
	assert_int(_started_in(pool, 0)).is_equal(2 * per_frame)
	_next_frame(pool)
	assert_int(pool.held_world()).is_equal(0)
	assert_array(_starts_by_frame(pool, 2)).is_equal([2 * per_frame, 2 * per_frame])
	var order: Array[int] = []
	for i: int in n:
		order.append(i)
	assert_array(_numbers(pool)).is_equal(order)


## Two ticks of a full tick budget (`voices_per_tick`, more than 2N) in one frame: order kept, the
## second tick starts all that the first left waiting, the next frame two ticks' share, then N.
func test_two_ticks_of_a_full_budget_in_one_frame_keep_order_and_drain_by_the_ticks() -> void:
	var per_frame: int = _settings.voices_started_per_frame
	var per_tick: int = _settings.voices_per_tick
	var pool: RecordingPool = _pool(per_frame)
	for tick: int in 2:
		pool.begin_tick()
		for i: int in per_tick:
			assert_bool(_ask(pool, tick * per_tick + i)).is_true()
	var frames: int = 1
	while pool.held_world() > 0:
		_next_frame(pool)
		frames += 1
	var order: Array[int] = []
	for i: int in 2 * per_tick:
		order.append(i)
	assert_array(_numbers(pool)).is_equal(order)
	var counts: Array[int] = _starts_by_frame(pool, frames)
	# The second tick starts all of the first (none waits past its tick), then two ticks' share.
	assert_int(counts[0]).is_equal(per_tick)
	assert_int(counts[1]).is_equal(mini(2 * per_frame, per_tick))
	for frame: int in range(2, frames):
		assert_int(counts[frame]).is_less_equal(per_frame)
	# 6 a tick and N = 2: 6, 4 and 2.
	if per_frame == 2 and per_tick == 6:
		assert_array(counts).is_equal([6, 4, 2])


func _sounding(pool: VoicePool, stream: AudioStream) -> int:
	var count: int = 0
	for player: AudioStreamPlayer2D in pool._world:
		if player.playing and player.stream == stream:
			count += 1
	return count


func test_a_voice_that_takes_a_sounding_slot_and_waits_stops_the_old_voice_at_once() -> void:
	var pool: RecordingPool = _pool(1, 2)
	var other: AudioStream = PlaceholderTone.make(660, 200, 0)
	assert_bool(pool.play_world(_stream, Vector2.ZERO, &"a", 0)).is_true()
	_next_frame(pool)
	assert_bool(pool.play_world(_stream, Vector2.ZERO, &"a", 0)).is_true()
	# The frame's start is spent: B steals the oldest "a" and waits; that "a" is silent now.
	assert_bool(pool.play_world(other, Vector2.ZERO, &"b", 5)).is_true()
	assert_int(pool.held_world()).is_equal(1)
	assert_int(_sounding(pool, _stream)).is_equal(pool.active_of(&"a"))
	assert_bool(pool._world[0].playing).is_false()
	_next_frame(pool)
	assert_object(pool._world[0].stream).is_same(other)
	assert_bool(pool._world[0].playing).is_true()


## A cue at `max_voices` 2 never sounds three times: the slot a held voice stole is silent even
## when a later steal moves that slot behind a newer voice of the cue in the queue.
func test_a_cue_never_sounds_past_its_max_voices_while_voices_wait() -> void:
	var pool: RecordingPool = _pool(1, 3)
	var other: AudioStream = PlaceholderTone.make(660, 200, 0)
	pool.play_world(_stream, Vector2.ZERO, &"a", 0, 2)  # Slot 0.
	_next_frame(pool)
	pool.play_world(_stream, Vector2.ZERO, &"a", 9, 2)  # Slot 1.
	_next_frame(pool)
	pool.play_world(other, Vector2.ZERO, &"c", 0)  # Slot 2; the frame's start is spent.
	assert_bool(pool.play_world(other, Vector2.ZERO, &"b", 5)).is_true()  # Steals slot 0, waits.
	pool._world[2].finished.emit()  # "c" ends: slot 2 is free.
	assert_bool(pool.play_world(_stream, Vector2.ZERO, &"a", 0, 2)).is_true()  # Slot 2, waits.
	assert_bool(pool.play_world(other, Vector2.ZERO, &"d", 9)).is_true()  # Takes slot 0 again.
	assert_int(pool.held_world()).is_equal(2)
	for _frame_after: int in 3:
		assert_int(_sounding(pool, _stream)).is_less_equal(2)
		# A waiting voice is counted and silent: never more sound than count.
		assert_int(_sounding(pool, _stream)).is_less_equal(pool.active_of(&"a"))
		_next_frame(pool)
	assert_int(pool.held_world()).is_equal(0)
	assert_int(_sounding(pool, _stream)).is_equal(2)


## A long fight at `frames_per_tick` frames to a tick (60, 30 and 15 fps at the 15 Hz tick): every
## tick asks for its full budget, one voice of each of `voices_per_tick` cues (each cue replaces
## its own voice). The pool pumps first in a frame, as its node comes before the runner's.
## Returns, per request, how many frames it waited; `starts` keeps the order.
func _fight(pool: RecordingPool, frames_per_tick: int, ticks: int) -> Array[int]:
	var asked_at: Array[int] = []
	for tick: int in ticks:
		for step: int in frames_per_tick:
			_frame = tick * frames_per_tick + step
			pool.pump()
			if step == 0:
				pool.begin_tick()
				for cue: int in _settings.voices_per_tick:
					var n: int = asked_at.size()
					(
						assert_bool(
							pool.play_world(_stream, Vector2(n, 0), StringName("c%d" % cue), 0, 1)
						)
						. is_true()
					)
					asked_at.append(_frame)
	_frame += 1
	pool.pump()
	pool.begin_tick()
	var waited: Array[int] = []
	waited.resize(asked_at.size())
	for start: Array in pool.starts:
		var n: int = int((start[AT_POINT] as Vector2).x)
		waited[n] = int(start[AT_FRAME]) - asked_at[n]
	assert_int(pool.starts.size()).is_equal(asked_at.size())  # None dropped, none cut.
	var order: Array[int] = []
	for n: int in asked_at.size():
		order.append(n)
	assert_array(_numbers(pool)).is_equal(order)
	return waited


func test_no_voice_waits_past_one_tick_at_60_30_and_15_fps() -> void:
	for frames_per_tick: int in [4, 2, 1]:
		_frame = 0
		var pool: RecordingPool = _pool(_settings.voices_started_per_frame)
		var waited: Array[int] = _fight(pool, frames_per_tick, 12)
		for n: int in waited.size():
			(
				assert_int(waited[n])
				. override_failure_message(
					"%d frames a tick: request %d waited %d" % [frames_per_tick, n, waited[n]]
				)
				. is_less_equal(frames_per_tick)
			)


func test_at_60_fps_a_full_tick_starts_two_a_frame_and_nothing_waits_for_the_next_tick() -> void:
	var per_frame: int = _settings.voices_started_per_frame
	var per_tick: int = _settings.voices_per_tick
	var frames_per_tick: int = 4
	assert_int(ceili(float(per_tick) / per_frame)).is_less(frames_per_tick)
	var pool: RecordingPool = _pool(per_frame)
	_fight(pool, frames_per_tick, 6)
	for frame: int in 6 * frames_per_tick:
		var want: int = per_frame if frame % frames_per_tick < per_tick / per_frame else 0
		assert_int(_started_in(pool, frame)).override_failure_message("frame %d" % frame).is_equal(
			want
		)
