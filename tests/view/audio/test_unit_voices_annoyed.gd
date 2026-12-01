extends GdUnitTestSuite
## UV1, annoyed taps (UnitVoices, ADR 0057 select acknowledgements): the same own unit tapped again
## and again, each tap within the window, answers from the 4th tap with the side's annoyed lines,
## the any list and the unit's class list (vehicle or infantry) in one turn; a pause, another unit,
## a tap elsewhere or a new selection starts again; a building or an enemy never; one line at a
## time, and none under the commander; empty lists keep repeated taps silent; no growth over many
## taps. The service, the queue, the clock and the streams are the test's own.

const SERVICE_SCRIPT: String = "res://game/view/audio/audio_service.gd"
const QUEUE_SCRIPT: String = "res://game/core/command_queue_service.gd"
const AUDIO_SETTINGS: String = "res://data/audio_settings.tres"
const VOICE_SETTINGS: String = "res://data/audio_voice_settings.tres"
const LOCAL: int = 1
const ENEMY: int = 2
## Units: 1 an own tank (type 0, tracked), 2 an own rifleman (type 1, foot), 3 an own building
## (type 2), 10 an enemy tank. All fossil.
const TANK: int = 1
const RIFLE: int = 2
const BUILDING: int = 3
const ENEMY_TANK: int = 10


## A stand-in commander: speaks while `speaking`.
class FakeCommander:
	extends Node
	signal line_started(priority: int)
	var speaking: bool = false

	func is_speaking() -> bool:
		return speaking


var _service: Node
var _queue: Node
var _controller: PlayerController
var _voices: UnitVoices
var _commander: FakeCommander
var _now: Array[int] = [100000]
var _any: Array[AudioStream] = []
var _vehicle: Array[AudioStream] = []
var _infantry: Array[AudioStream] = []


func _clip(seconds: float) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 1000
	var data: PackedByteArray = PackedByteArray()
	data.resize(roundi(seconds * 1000.0))
	wav.data = data
	return wav


func _snapshot() -> MatchSnapshot:
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.unit_id = PackedInt32Array([TANK, RIFLE, BUILDING, ENEMY_TANK])
	snap.owner = PackedInt32Array([LOCAL, LOCAL, LOCAL, ENEMY])
	snap.type_index = PackedInt32Array([0, 1, 2, 0])
	snap.type_foot_w = PackedInt32Array([0, 0, 2])
	snap.type_faction = PackedInt32Array([0, 0, 0])
	snap.type_move_class = PackedInt32Array(
		[World.MoveClass.TRACKED, World.MoveClass.FOOT, World.MoveClass.FOOT]
	)
	snap.faction_ids = [&"fossil", &"renew"]
	return snap


func _settings(filled: bool) -> UnitVoiceSettings:
	var settings: UnitVoiceSettings = (load(VOICE_SETTINGS) as UnitVoiceSettings).duplicate()
	var lines: VoiceSetDef = VoiceSetDef.new()
	lines.select_streams = [_clip(0.3)]
	if filled:
		lines.annoyed_streams = _any
		lines.annoyed_vehicle_streams = _vehicle
		lines.annoyed_infantry_streams = _infantry
	settings.sets = {&"fossil": lines, &"renew": lines}
	return settings


func before_test() -> void:
	_now[0] = 100000
	_any = [_clip(0.3), _clip(0.3)]
	_vehicle = [_clip(0.3)]
	_infantry = [_clip(0.3)]
	var audio_settings: AudioSettings = (load(AUDIO_SETTINGS) as AudioSettings).duplicate()
	audio_settings.fade_ms = 0
	_service = (load(SERVICE_SCRIPT) as GDScript).new()
	_service.set("settings", audio_settings)
	add_child(_service)
	_queue = auto_free((load(QUEUE_SCRIPT) as GDScript).new())
	_controller = auto_free(PlayerController.new())
	_commander = auto_free(FakeCommander.new())
	_make(true)


func _make(filled: bool) -> void:
	_voices = UnitVoices.new()
	_voices.settings = _settings(filled)
	_voices.audio = _service
	_voices.queue = _queue
	_voices.controller = _controller
	_voices.snapshot = _snapshot()
	_voices.local_player = LOCAL
	_voices.clock = func() -> int: return _now[0]
	add_child(_voices)
	_voices.commander = _commander


func after_test() -> void:
	_voices.free()
	_service.free()


## A tap on `id` (-1 elsewhere) `ms` after the last, as PlayerController reports it: the first tap
## on a unit also selects it.
func _tap(id: int, ms: int = 500) -> void:
	_now[0] += ms
	if id >= 0 and (_voices._prev.size() != 1 or _voices._prev[0] != id):
		_controller.selection_changed.emit(PackedInt32Array([id]))
	_controller.unit_tapped.emit(id)


func _played() -> AudioStream:
	return (_service.get(&"lines") as LinePlayer).stream


func test_the_fourth_tap_in_a_row_plays_an_annoyed_line_and_each_after_the_next() -> void:
	_tap(TANK)  # Selects: the select line.
	assert_int(_voices.lines_played).is_equal(1)
	_tap(TANK)
	_tap(TANK)
	assert_int(_voices.lines_played).is_equal(1)
	_tap(TANK)
	assert_int(_voices.lines_played).is_equal(2)
	assert_object(_played()).is_same(_any[0])
	_tap(TANK)
	assert_object(_played()).is_same(_any[1])
	_tap(TANK)
	assert_object(_played()).is_same(_vehicle[0])  # A tank: the any list, then the vehicle list.
	_tap(TANK)
	assert_object(_played()).is_same(_any[0])
	assert_int(_voices.lines_played).is_equal(5)


func test_infantry_takes_the_any_and_infantry_lines() -> void:
	for _i: int in 6:
		_tap(RIFLE)
	assert_object(_played()).is_same(_infantry[0])  # Taps 4, 5, 6: any, any, infantry.


func test_a_pause_another_unit_a_tap_elsewhere_or_a_new_selection_starts_again() -> void:
	for _i: int in 3:
		_tap(TANK)
	_tap(TANK, 3001)  # Past the window: tap 1 again.
	_tap(TANK)
	_tap(TANK)
	assert_int(_voices.lines_played).is_equal(1)
	_tap(TANK)
	assert_int(_voices.lines_played).is_equal(2)
	for case: int in [RIFLE, -1]:
		_tap(case)
		_tap(TANK)
		_tap(TANK)
		_tap(TANK)
		var before: int = _voices.lines_played
		_tap(TANK, 400)
		assert_int(_voices.lines_played).override_failure_message(str(case)).is_equal(before + 1)
	_controller.selection_changed.emit(PackedInt32Array([TANK, RIFLE]))  # A box: a new choice.
	_controller.selection_changed.emit(PackedInt32Array([TANK]))
	var played: int = _voices.lines_played
	_tap(TANK)
	_tap(TANK)
	_tap(TANK)
	assert_int(_voices.lines_played).is_equal(played)
	_tap(TANK)
	assert_int(_voices.lines_played).is_equal(played + 1)


## Taps faster than the double-tap window are double-taps: on a lone unit (the selection stays the
## unit) they still count; a type selection of more units starts again.
func test_double_taps_count_unless_they_select_more_units() -> void:
	_tap(TANK)
	for _i: int in 3:
		_tap(TANK, 200)  # The controller's double-tap: selection unchanged, the tap told.
	assert_int(_voices.lines_played).is_equal(2)  # The select line, then an annoyed one.
	_controller.selection_changed.emit(PackedInt32Array([TANK, ENEMY_TANK]))  # The type, wider.
	_controller.unit_tapped.emit(TANK)
	_now[0] += 1000
	assert_int(_voices._taps).is_equal(1)


func test_a_building_or_an_enemy_never_grumbles() -> void:
	for _i: int in 6:
		_tap(BUILDING)
	for _i: int in 6:
		_controller.unit_tapped.emit(ENEMY_TANK)
		_now[0] += 500
	for line: AudioStream in _any + _vehicle + _infantry:
		assert_object(_played()).is_not_same(line)


func test_one_line_at_a_time_and_none_under_the_commander() -> void:
	for _i: int in 4:
		_tap(TANK)
	var played: int = _voices.lines_played
	_tap(TANK, 100)  # The 0.3 s line still plays: dropped (and counted).
	assert_int(_voices.lines_played).is_equal(played)
	_commander.speaking = true
	_tap(TANK)
	assert_int(_voices.lines_played).is_equal(played)
	_commander.speaking = false
	_tap(TANK)
	assert_int(_voices.lines_played).is_equal(played + 1)


func test_empty_annoyed_lists_keep_repeated_taps_silent() -> void:
	_voices.free()
	_make(false)
	for _i: int in 8:
		_tap(TANK)
	assert_int(_voices.lines_played).is_equal(1)  # The first tap's select line only.


func test_a_thousand_taps_make_one_turn_per_class() -> void:
	for i: int in 1000:
		_tap(TANK if i % 7 else RIFLE, 400)
	assert_int(_voices._annoyed.size()).is_less_equal(2)
	assert_int(_voices._turn.size()).is_less_equal(3)
