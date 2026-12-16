extends GdUnitTestSuite
## `VoicePool.play_world` leaves out the writes a world player already has (row 211): the stream,
## the point, the reach, the volume and the pitch are written only when they differ from what the
## slot gave it last, and `stop()` only while it plays. What the player holds after every play must
## be exactly what the call asked for, in every order of repeats and changes, and a voice that
## replaces a playing one must stop it first.

const SPACE_TONE: int = 440

var _pool: VoicePool
var _settings: AudioSettings
var _a: AudioStream
var _b: AudioStream
var _frame: int = 0


func before_test() -> void:
	_settings = load("res://data/audio_settings.tres") as AudioSettings
	_pool = auto_free(VoicePool.new())
	add_child(_pool)
	_pool.setup(_settings)
	_frame = 0
	_pool.frame_clock = func() -> int: return _frame
	_a = PlaceholderTone.make(SPACE_TONE, 200, 0)
	_b = PlaceholderTone.make(SPACE_TONE * 2, 200, 0)


func _player_of(cue: StringName) -> AudioStreamPlayer2D:
	for player: AudioStreamPlayer2D in _pool._world:
		if player.get_index() >= 0 and _pool._world_slots[_pool._world.find(player)].cue == cue:
			return player
	return null


func test_the_player_holds_what_each_call_asked_for_whatever_repeats_and_changes() -> void:
	var calls: Array = [
		[_a, Vector2(10, 20), -6.0, 1.0],
		[_a, Vector2(10, 20), -6.0, 1.0],  # All the same: nothing to write.
		[_a, Vector2(30, 40), -6.0, 1.0],  # Only the point.
		[_b, Vector2(30, 40), -6.0, 1.0],  # Only the stream.
		[_b, Vector2(30, 40), -3.0, 1.0],  # Only the volume.
		[_b, Vector2(30, 40), -3.0, 1.03],  # Only the pitch.
		[_a, Vector2(0, 0), 0.0, 0.97],  # Everything again.
	]
	for call: Array in calls:
		_frame += 1  # One voice a frame: each starts at once (row 211's limit is not the subject).
		assert_bool(_pool.play_world(call[0], call[1], &"shot", 1, 1, call[2], call[3])).is_true()
		var player: AudioStreamPlayer2D = _player_of(&"shot")
		assert_object(player).is_not_null()
		assert_object(player.stream).is_same(call[0])
		assert_vector(player.global_position).is_equal_approx(call[1], Vector2(0.001, 0.001))
		assert_float(player.volume_db).is_equal_approx(call[2], 0.0001)
		assert_float(player.pitch_scale).is_equal_approx(call[3], 0.0001)
		assert_float(player.max_distance).is_equal_approx(_settings.max_distance, 0.0001)
		assert_bool(player.playing).is_true()  # A repeat starts it again.


func test_a_distance_scale_that_changes_reaches_the_next_voice() -> void:
	assert_bool(_pool.play_world(_a, Vector2.ZERO, &"shot", 1, 1)).is_true()
	assert_float(_player_of(&"shot").max_distance).is_equal_approx(_settings.max_distance, 0.001)
	_pool.distance_scale = 0.5
	assert_bool(_pool.play_world(_a, Vector2.ZERO, &"shot", 1, 1)).is_true()
	assert_float(_player_of(&"shot").max_distance).is_equal_approx(
		_settings.max_distance * 0.5, 0.001
	)


func test_a_voice_that_takes_a_playing_slot_replaces_its_stream() -> void:
	# `max_voices` 1: the second shot of the cue takes the first one's slot while it plays.
	assert_bool(_pool.play_world(_a, Vector2(1, 1), &"shot", 1, 1)).is_true()
	var first: AudioStreamPlayer2D = _player_of(&"shot")
	assert_bool(_pool.play_world(_b, Vector2(2, 2), &"shot", 1, 1)).is_true()
	assert_object(_player_of(&"shot")).is_same(first)  # The same slot, taken over.
	assert_object(first.stream).is_same(_b)
	assert_vector(first.global_position).is_equal_approx(Vector2(2, 2), Vector2(0.001, 0.001))
	assert_int(_pool.active_world()).is_equal(1)


func test_a_busy_slot_is_stopped_even_when_its_sound_has_already_ended() -> void:
	# A sound that ended in the audio thread reads `playing` false before `finished` reaches the
	# slot; skipping `stop()` there would let that late `finished` free the new voice's slot.
	assert_bool(VoicePool.must_stop(true, false)).is_true()
	assert_bool(VoicePool.must_stop(true, true)).is_true()
	assert_bool(VoicePool.must_stop(false, true)).is_true()
	assert_bool(VoicePool.must_stop(false, false)).is_false()  # Free: its `finished` has run.


func test_a_cue_that_steals_its_own_ended_voice_keeps_one_busy_slot() -> void:
	assert_bool(_pool.play_world(_a, Vector2(1, 1), &"shot", 1, 1)).is_true()
	var first: AudioStreamPlayer2D = _player_of(&"shot")
	first.stop()  # Ended, but the slot has had no `finished`: still busy.
	assert_bool(first.playing).is_false()
	assert_int(_pool.active_world()).is_equal(1)
	assert_bool(_pool.play_world(_a, Vector2(1, 1), &"shot", 1, 1)).is_true()  # The same stream.
	assert_object(_player_of(&"shot")).is_same(first)
	assert_bool(first.playing).is_true()
	assert_int(_pool.active_world()).is_equal(1)
	assert_bool(_pool._world_slots[_pool._world.find(first)].busy).is_true()
