extends GdUnitTestSuite
## The game cues of plan row P505a (ADR 0041 section 4), as CV9 left them (ADR 0057 Amendment 1,
## A8): each cue id resolves to its generated file and no cue is left to the placeholder tone, an
## own building's SPAWNED row sounds "building placed" while an own unit's and an enemy's are
## silent (the commander says "unit ready"), no Command type chirps, and switching a repair on
## keeps its own sound.

const Fog: GDScript = preload("res://tests/view/support/fog_rig.gd")
const AudioSpy: GDScript = preload("res://tests/view/audio/support/audio_spy.gd")
const TABLE: AudioCueTable = preload("res://data/audio_cues.tres")
const UI: UiSoundsDef = preload("res://data/audio_ui_sounds.tres")
const SFX: String = "res://assets/audio/sfx/"
const EVERYWHERE: Rect2 = Rect2(-100000, -100000, 200000, 200000)
const DARK: Vector2i = Vector2i(40500, 40500)
## World cue id -> the file of its one stream.
const WORLD_FILES: Dictionary[StringName, String] = {
	&"building_placed": "building/placed_1.wav",
	&"board": "unit/board_1.wav",
	&"unloaded": "unit/unload_1.wav",
	&"sold": "building/sold_1.wav",
	&"repaired": "building/repair_1.wav",
}


## Records the stream and cue of each Ui play.
class FakeAudio:
	extends Node
	var cues: Array[StringName] = []
	var streams: Array[AudioStream] = []

	func play_ui(
		stream: AudioStream,
		cue: StringName,
		_priority: int = 0,
		_max_voices: int = 0,
		_volume_db: float = 0.0
	) -> bool:
		cues.append(cue)
		streams.append(stream)
		return true


var _runner: MatchRunner
var _spy: AudioSpy
var _sounds: BattleSounds
var _tick: int = 0
var _now_ms: int = 0


func before_test() -> void:
	_tick = 0
	_now_ms = 1000
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Fog.scenario(1)
	_runner.start()
	_spy = auto_free(AudioSpy.new())
	_spy.settings = (load("res://data/audio_settings.tres") as AudioSettings).duplicate()
	_sounds = auto_free(BattleSounds.new())
	_sounds.runner = _runner
	_sounds.audio = _spy
	_sounds.clock = func() -> int: return _now_ms
	_sounds.view_rect = func() -> Rect2: return EVERYWHERE
	add_child(_sounds)


func _deliver(events: PackedInt32Array) -> void:
	_tick += 1
	_now_ms += 1000
	_runner.snapshot.events = events
	_runner.ticked.emit(_tick)


func _spawned(type: int, owner_id: int, at: Vector2i = Vector2i(8500, 18500)) -> PackedInt32Array:
	return PackedInt32Array([World.Event.SPAWNED, 7, at.x, at.y, type, owner_id, 0, 0])


## A mobile type (index 0 of the roster) and, for a building, the same row marked as one.
func _first_of(armour_is_building: bool) -> int:
	_runner.snapshot.type_armour[0] = (
		World.Armour.BUILDING if armour_is_building else World.Armour.LIGHT
	)
	return 0


func test_every_world_cue_resolves_to_its_generated_file() -> void:
	for cue_id: StringName in WORLD_FILES:
		var def: AudioCueDef = TABLE.cues[TABLE.index_of(cue_id)]
		assert_int(def.streams.size()).override_failure_message(str(cue_id)).is_equal(1)
		assert_str(def.streams[0].resource_path).override_failure_message(str(cue_id)).is_equal(
			SFX + WORLD_FILES[cue_id]
		)
		assert_bool(FileAccess.file_exists(SFX + WORLD_FILES[cue_id])).is_true()
	assert_int(TABLE.index_of(&"unit_ready")).is_equal(-1)
	assert_str(TABLE.building_placed).is_equal(&"building_placed")
	assert_str(TABLE.board).is_equal(&"board")


func test_no_cue_is_left_to_the_placeholder_tone() -> void:
	assert_int(TABLE.cues.size()).is_greater(0)
	for def: AudioCueDef in TABLE.cues:
		var cue_id: StringName = def.id
		assert_bool(def.streams.is_empty()).override_failure_message(str(cue_id)).is_false()
		var made: BattleSounds.Built = BattleSounds._make_built(TABLE)
		var at: int = made.first[TABLE.index_of(cue_id)]
		for stream: AudioStream in made.streams.slice(at, at + def.streams.size()):
			assert_str(stream.resource_path).starts_with(SFX)


func test_the_ui_cues_resolve_to_their_files_and_the_chirps_are_gone() -> void:
	assert_str(UI.mend_stream.resource_path).is_equal(SFX + "building/mend_1.wav")
	for field: StringName in [&"order_streams", &"alert_stream", &"ready_stream", &"power_stream"]:
		assert_bool(field in UI).override_failure_message(str(field)).is_false()
	for gone: String in [
		"radio/order_1.wav",
		"radio/order_2.wav",
		"radio/order_3.wav",
		"radio/alert_1.wav",
		"radio/low_power_1.wav",
		"building/complete_1.wav",
		"unit/ready_1.wav",
	]:
		assert_bool(FileAccess.file_exists(SFX + gone)).override_failure_message(gone).is_false()


func test_an_own_unit_spawn_is_silent() -> void:
	_deliver(_spawned(_first_of(false), 1))
	assert_int(_spy.plays).is_equal(0)


func test_an_own_building_spawn_sounds_placed_and_an_enemy_spawn_is_silent() -> void:
	_deliver(_spawned(_first_of(true), 1))
	assert_array(_spy.cues).is_equal([&"building_placed"])
	_deliver(_spawned(_first_of(true), 2))
	_deliver(_spawned(_first_of(false), 2))
	assert_int(_spy.plays).is_equal(1)


func _queue() -> Node:
	return auto_free((load("res://game/core/command_queue_service.gd") as GDScript).new())


func _ui_sounds(audio: Node, queue: Node) -> UiSounds:
	var sounds: UiSounds = auto_free(UiSounds.new())
	sounds.def = UI
	sounds.audio = audio
	sounds.queue = queue
	sounds.local_player = 1
	add_child(sounds)
	return sounds


func test_no_command_type_chirps_and_a_repair_switch_keeps_its_own_sound() -> void:
	var audio: FakeAudio = auto_free(FakeAudio.new())
	var queue: Node = _queue()
	_ui_sounds(audio, queue)
	for type: int in Command.Type.values():
		var command: Command = Command.new()
		command.type = type
		command.player_id = 1
		command.unit_ids = PackedInt32Array([1])
		queue.submit(command)
	assert_array(audio.cues).is_empty()
	queue.submit(Command.mend(1, 5, true))
	assert_array(audio.cues).is_equal([&"ui_mend"])
	queue.submit(Command.mend(1, 5, false))
	assert_int(audio.cues.size()).is_equal(1)
