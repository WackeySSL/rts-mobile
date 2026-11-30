extends GdUnitTestSuite
## UnitVoices (ADR 0057 section 9, row V1): one line per group order, the select and order
## cooldowns, the rotation without a repeat, one line at a time (dropped, never cut in, except an
## order over a fresh select line), an alert wins, the local player's own units only, silence on a
## deselect or a shrink, the order chirp while a set is empty and none once it has lines, the Sfx
## duck, Voices step 0, and no object growth over many orders. The service, the queue and the
## streams are the test's own (short AudioStreamWAVs made here: fixtures, not shipped assets), and
## `clock` is the test's, so a line's length and the cooldowns do not depend on the audio driver.

const SERVICE_SCRIPT: String = "res://game/view/audio/audio_service.gd"
const QUEUE_SCRIPT: String = "res://game/core/command_queue_service.gd"
const AUDIO_SETTINGS: String = "res://data/audio_settings.tres"
const VOICE_SETTINGS: String = "res://data/audio_voice_settings.tres"
const LOCAL: int = 1
const SpyLines: GDScript = preload("res://tests/support/spy_lines.gd")
const ENEMY: int = 2
## Units: 1 and 2 are own type 0 (fossil), 3 is own type 1 (renew), 4 is an own building (type 2),
## 10 is the enemy's type 0.
const OWN_FOSSIL: PackedInt32Array = [1, 2]
const OWN_MIXED: PackedInt32Array = [1, 2, 3]


class SpyAudio:
	extends Node
	var lines: LinePlayer = SpyLines.new()

	func _init() -> void:
		add_child(lines)


var _service: Node
var _queue: Node
var _controller: PlayerController
var _ui: UiSounds
var _voices: UnitVoices
var _now: Array[int] = [100000]
var _select: Array[AudioStream] = []
var _order: Array[AudioStream] = []
var _attack: Array[AudioStream] = []
var _renew_select: Array[AudioStream] = []


## A mono 8-bit clip of `seconds` at 1000 Hz (its length is exact); `looped` for the chirps, so a
## started chirp stays active for the pool's count.
func _clip(seconds: float, looped: bool = false) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 1000
	var data: PackedByteArray = PackedByteArray()
	data.resize(roundi(seconds * 1000.0))
	wav.data = data
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = data.size()
	return wav


func _line_set(
	select: Array[AudioStream], order: Array[AudioStream], attack: Array[AudioStream]
) -> VoiceSetDef:
	var lines: VoiceSetDef = VoiceSetDef.new()
	lines.select_streams = select
	lines.order_streams = order
	lines.attack_streams = attack
	return lines


func _snapshot() -> MatchSnapshot:
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.unit_id = PackedInt32Array([1, 2, 3, 4, 10])
	snap.owner = PackedInt32Array([LOCAL, LOCAL, LOCAL, LOCAL, ENEMY])
	snap.type_index = PackedInt32Array([0, 0, 1, 2, 0])
	snap.type_foot_w = PackedInt32Array([0, 0, 2])
	snap.type_faction = PackedInt32Array([0, 1, 0])
	snap.faction_ids = [&"fossil", &"renew"]
	return snap


func _voice_settings(filled: bool) -> UnitVoiceSettings:
	var settings: UnitVoiceSettings = (load(VOICE_SETTINGS) as UnitVoiceSettings).duplicate()
	if filled:
		settings.sets = {
			&"fossil": _line_set(_select, _order, _attack),
			&"renew": _line_set(_renew_select, [] as Array[AudioStream], [] as Array[AudioStream]),
		}
	else:
		var none: Array[AudioStream] = []
		settings.sets = {
			&"fossil": _line_set(none, none, none), &"renew": _line_set(none, none, none)
		}
	return settings


func before_test() -> void:
	_now[0] = 100000
	_select = [_clip(0.3), _clip(0.3)]
	_order = [_clip(0.3), _clip(0.3), _clip(0.3)]
	_attack = [_clip(0.3), _clip(0.3)]
	_renew_select = [_clip(0.3)]
	var audio_settings: AudioSettings = (load(AUDIO_SETTINGS) as AudioSettings).duplicate()
	audio_settings.fade_ms = 0
	_service = (load(SERVICE_SCRIPT) as GDScript).new()
	_service.set("settings", audio_settings)
	add_child(_service)
	_queue = auto_free((load(QUEUE_SCRIPT) as GDScript).new())
	_controller = auto_free(PlayerController.new())
	_make(true)


func _make(filled: bool) -> void:
	var def: UiSoundsDef = (load("res://data/audio_ui_sounds.tres") as UiSoundsDef).duplicate()
	def.order_streams = [_clip(0.2, true)]
	def.power_stream = _clip(0.2, true)
	_ui = UiSounds.new()
	_ui.def = def
	_ui.audio = _service
	_ui.queue = _queue
	_ui.local_player = LOCAL
	_voices = UnitVoices.new()
	_voices.settings = _voice_settings(filled)
	_voices.audio = _service
	_voices.queue = _queue
	_voices.controller = _controller
	_voices.ui_sounds = _ui
	_voices.snapshot = _snapshot()
	_voices.local_player = LOCAL
	_voices.clock = func() -> int: return _now[0]
	_ui.unit_voices = _voices
	add_child(_ui)
	add_child(_voices)


func _remake(filled: bool) -> void:
	_voices.free()
	_ui.free()
	_make(filled)


func after_test() -> void:
	_voices.free()
	_ui.free()
	_service.free()


func _lines() -> LinePlayer:
	return _service.get(&"lines") as LinePlayer


func _playing() -> AudioStream:
	return _lines().stream if _lines().playing else null


func _chirps() -> int:
	return (_service.call(&"get_pool_for_tests") as VoicePool).active_of(UiSounds.CUE_ORDER)


## A new frame `ms` later: each tap is its own frame.
func _later(ms: int) -> void:
	_now[0] += ms
	await get_tree().process_frame


func _move(player: int = LOCAL, ids: PackedInt32Array = OWN_FOSSIL) -> void:
	_queue.call(&"submit", Command.move(player, ids, 5000, 5000))


func _select_ids(ids: PackedInt32Array) -> void:
	_controller.selection_changed.emit(ids)


func test_a_group_order_speaks_one_line_whatever_the_commands_in_its_frame() -> void:
	_queue.call(&"submit", Command.attack(LOCAL, OWN_MIXED, 10))
	_queue.call(&"submit", Command.attack_move(LOCAL, PackedInt32Array([2]), 6000, 6000))
	_move()
	assert_int(_voices.lines_played).is_equal(1)
	assert_object(_playing()).is_same(_attack[0])  # The first order of the frame speaks.
	assert_bool(_voices.is_speaking()).is_true()


func test_the_lead_unit_type_picks_the_side() -> void:
	_select_ids(OWN_MIXED)  # Two fossil units, one renew: fossil speaks.
	assert_object(_playing()).is_same(_select[0])
	await _later(2000)
	_select_ids(PackedInt32Array([3]))  # One unit of the group tapped: a new choice.
	assert_object(_playing()).is_same(_renew_select[0])


func test_the_order_cooldown_holds() -> void:
	_move()
	assert_int(_voices.lines_played).is_equal(1)
	await _later(400)  # The line is over, the cooldown is not.
	assert_bool(_voices.is_speaking()).is_false()
	_move()
	assert_int(_voices.lines_played).is_equal(1)
	assert_int(_chirps()).is_equal(0)  # A voiced order never chirps, inside the cooldown too.
	await _later(450)
	_move()
	assert_int(_voices.lines_played).is_equal(2)


func test_the_select_cooldown_holds_and_a_retap_inside_it_is_silent() -> void:
	_select_ids(OWN_FOSSIL)
	await _later(500)
	_select_ids(PackedInt32Array([3]))
	_select_ids(OWN_FOSSIL)
	assert_int(_voices.lines_played).is_equal(1)
	await _later(800)
	_select_ids(OWN_MIXED)
	assert_int(_voices.lines_played).is_equal(2)


func test_the_lines_take_turns_and_never_repeat_back_to_back() -> void:
	var heard: Array[AudioStream] = []
	for _i: int in 7:
		_move()
		heard.append(_playing())
		await _later(1000)
	assert_array(heard).is_equal(
		[_order[0], _order[1], _order[2], _order[0], _order[1], _order[2], _order[0]]
	)
	for at: int in range(1, heard.size()):
		assert_object(heard[at]).is_not_same(heard[at - 1])


func test_a_new_line_is_dropped_while_one_plays() -> void:
	_order = [_clip(2.0)]
	_remake(true)
	_move()
	await _later(900)  # Past the cooldown, the line still plays.
	_move()
	assert_int(_voices.lines_played).is_equal(1)
	_select_ids(OWN_MIXED)
	assert_int(_voices.lines_played).is_equal(1)
	assert_object(_playing()).is_same(_order[0])


func test_an_order_replaces_only_a_fresh_select_line() -> void:
	_select = [_clip(2.0)]
	_remake(true)
	_select_ids(OWN_FOSSIL)
	await _later(100)
	_move()
	assert_int(_voices.lines_played).is_equal(2)
	assert_object(_playing()).is_same(_order[0])
	await _later(3000)
	_select_ids(OWN_MIXED)
	await _later(200)  # Past the 150 ms window: the select line keeps playing.
	_move()
	assert_int(_voices.lines_played).is_equal(3)
	assert_object(_playing()).is_same(_select[0])


func test_an_alert_stops_the_line_and_keeps_a_new_one_out_while_it_plays() -> void:
	_move()
	assert_bool(_voices.is_speaking()).is_true()
	_ui.call(&"_on_low_power")  # The low-power warning: an alert.
	assert_bool(_voices.is_speaking()).is_false()
	assert_bool(_lines().playing).is_false()
	await _later(100)
	_select_ids(OWN_MIXED)
	assert_int(_voices.lines_played).is_equal(1)
	await _later(1300)
	_select_ids(PackedInt32Array([3]))
	assert_int(_voices.lines_played).is_equal(2)


func test_only_the_local_players_own_units_speak() -> void:
	_move(ENEMY, PackedInt32Array([10]))
	_select_ids(PackedInt32Array([10]))  # An enemy (for its info): not ours.
	_select_ids(PackedInt32Array([4]))  # An own building: not a unit.
	assert_int(_voices.lines_played).is_equal(0)
	assert_int(_chirps()).is_equal(0)


func test_a_deselect_or_a_shrink_is_silent() -> void:
	_select_ids(OWN_MIXED)
	await _later(2000)
	var snap: MatchSnapshot = _voices.snapshot
	snap.unit_id = PackedInt32Array([1, 2, 4, 10])  # Unit 3 died (or boarded): its row is gone.
	snap.owner = PackedInt32Array([LOCAL, LOCAL, LOCAL, ENEMY])
	snap.type_index = PackedInt32Array([0, 0, 2, 0])
	_select_ids(OWN_FOSSIL)
	_select_ids(PackedInt32Array())
	assert_int(_voices.lines_played).is_equal(1)


func test_rally_and_other_orders_keep_their_sound_and_speak_no_line() -> void:
	_queue.call(&"submit", Command.rally(LOCAL, 4, 1000, 1000))
	assert_int(_voices.lines_played).is_equal(0)
	assert_int(_chirps()).is_equal(1)


func test_an_empty_set_keeps_the_order_chirp_and_speaks_nothing() -> void:
	_remake(false)  # Both sets empty, as before a faction's lines exist.
	_select_ids(OWN_FOSSIL)
	_move()
	assert_int(_voices.lines_played).is_equal(0)
	assert_bool(_voices.speaks(Command.move(LOCAL, OWN_FOSSIL, 0, 0))).is_false()
	assert_int(_chirps()).is_equal(1)


## Plan row V2b: the shipped sets hold each side's 3 select, 4 order and 1 attack lines.
func test_the_shipped_sets_hold_the_generated_lines() -> void:
	var settings: UnitVoiceSettings = load(VOICE_SETTINGS) as UnitVoiceSettings
	for faction: StringName in [&"fossil", &"renew"]:
		var lines: VoiceSetDef = settings.sets[faction]
		assert_int(lines.select_streams.size()).is_equal(3)
		assert_int(lines.order_streams.size()).is_equal(4)
		assert_int(lines.attack_streams.size()).is_equal(1)
		for stream: AudioStream in (
			lines.select_streams + lines.order_streams + lines.attack_streams
		):
			assert_str(stream.resource_path).starts_with("res://assets/audio/voice/%s/" % faction)


func test_a_filled_set_replaces_the_chirp() -> void:
	_move()
	assert_int(_voices.lines_played).is_equal(1)
	assert_int(_chirps()).is_equal(0)


func test_a_line_ducks_the_effects_and_lets_them_back() -> void:
	var sfx: int = AudioServer.get_bus_index(&"Sfx")
	var full: float = AudioServer.get_bus_volume_db(sfx)
	_move()
	assert_float(float(_service.get(&"sfx_duck_db"))).is_equal(4.0)
	assert_float(AudioServer.get_bus_volume_db(sfx)).is_equal_approx(full - 4.0, 0.01)
	await get_tree().create_timer(0.6).timeout  # 0.3 s line + 0.12 s release.
	assert_float(float(_service.get(&"sfx_duck_db"))).is_equal_approx(0.0, 0.01)
	assert_float(AudioServer.get_bus_volume_db(sfx)).is_equal_approx(full, 0.01)


func test_voices_step_0_mutes_the_bus_and_plays_no_line() -> void:
	_service.call(&"set_voice_step", 0)
	assert_bool(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Voice"))).is_true()
	_move()
	assert_int(_voices.lines_played).is_equal(0)
	assert_int(_chirps()).is_equal(0)  # The set has lines: the player turned them down.
	_service.call(&"set_voice_step", 5)
	await _later(1000)
	_move()
	assert_int(_voices.lines_played).is_equal(1)
	assert_str(String(_lines().bus)).is_equal("Voice")


func test_many_orders_grow_no_objects() -> void:
	var spy: SpyAudio = auto_free(SpyAudio.new())
	_voices.audio = spy
	var command: Command = Command.move(LOCAL, OWN_MIXED, 5000, 5000)
	for _i: int in 5:
		_queue.call(&"submit", command)
		_select_ids(OWN_MIXED if _i % 2 == 0 else PackedInt32Array([3]))
		await _later(1300)
	var before: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for _i: int in 200:
		_queue.call(&"submit", command)
		_select_ids(OWN_MIXED if _i % 2 == 0 else PackedInt32Array([3]))
		_now[0] += 1300
	await get_tree().process_frame  # A replaced duck's tween is freed at the frame's end.
	await get_tree().process_frame
	assert_float(Performance.get_monitor(Performance.OBJECT_COUNT)).is_less_equal(before)
	assert_int(spy.lines.get(&"plays") as int).is_greater(100)
