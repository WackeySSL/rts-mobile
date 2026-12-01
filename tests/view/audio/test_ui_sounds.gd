extends GdUnitTestSuite
## UiSounds (ADR 0041 section 4): the click of a button added after it or already in the tree, the
## opt-out meta, the click dropped only for the local player's order that has a sound of its own
## (`silent_commands`; ADR 0057 Amendment 1, A8: no order or alert chirp is left), and silence
## outside the tree. The service and the queue are the test's own instances, so the real autoloads
## stay untouched. The test streams loop, so a started voice stays active for `active_of`.

const SERVICE_SCRIPT: String = "res://game/view/audio/audio_service.gd"
const QUEUE_SCRIPT: String = "res://game/core/command_queue_service.gd"
const SETTINGS_PATH: String = "res://data/audio_settings.tres"


## Records the cue ids it is asked to play (the real service's `play_ui` signature).
class FakeAudio:
	extends Node
	var cues: Array[StringName] = []

	func play_ui(
		_stream: AudioStream,
		cue: StringName,
		_priority: int = 0,
		_max_voices: int = 0,
		_volume_db: float = 0.0
	) -> bool:
		cues.append(cue)
		return true


var _service: Node
var _queue: Node
var _sounds: UiSounds


func _stream() -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.data = PackedByteArray([0, 0, 0, 0])
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = 4
	return wav


func _make_sounds() -> UiSounds:
	var def: UiSoundsDef = UiSoundsDef.new()
	def.click_stream = _stream()
	def.back_stream = _stream()
	def.confirm_stream = _stream()
	def.refuse_stream = _stream()
	def.silent_commands = PackedInt32Array([Command.Type.SURRENDER])
	var sounds: UiSounds = UiSounds.new()
	sounds.def = def
	sounds.audio = _service
	sounds.queue = _queue
	sounds.local_player = 1
	return sounds


func before_test() -> void:
	var settings: AudioSettings = (load(SETTINGS_PATH) as AudioSettings).duplicate()
	settings.fade_ms = 0
	_service = (load(SERVICE_SCRIPT) as GDScript).new()
	_service.set("settings", settings)
	add_child(_service)
	_queue = auto_free((load(QUEUE_SCRIPT) as GDScript).new())
	_sounds = _make_sounds()
	add_child(_sounds)


func after_test() -> void:
	_sounds.free()
	_service.free()


func _active(cue: StringName) -> int:
	return (_service.call(&"get_pool_for_tests") as VoicePool).active_of(cue)


## The click is deferred to the end of the frame.
func _frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _button() -> Button:
	var button: Button = auto_free(Button.new())
	return button


func test_a_button_added_after_the_node_clicks() -> void:
	var button: Button = _button()
	add_child(button)
	button.pressed.emit()
	await _frames()
	assert_int(_active(&"ui_click")).is_equal(1)


func test_a_button_in_the_tree_before_the_node_is_hooked_by_the_sweep() -> void:
	remove_child(_sounds)
	var early: Button = _button()
	add_child(early)
	add_child(_sounds)
	early.pressed.emit()
	await _frames()
	assert_int(_active(&"ui_click")).is_equal(1)


func test_a_button_with_no_click_meta_is_silent_also_when_set_after_entering() -> void:
	var button: Button = _button()
	add_child(button)
	button.set_meta(UiSounds.META_NO_CLICK, true)
	button.pressed.emit()
	await _frames()
	assert_int(_active(&"ui_click")).is_equal(0)


func test_re_entering_the_tree_does_not_double_the_hook() -> void:
	var button: Button = _button()
	add_child(button)
	remove_child(button)
	add_child(button)
	assert_int(button.pressed.get_connections().size()).is_equal(1)


## A button that sends `command`, pressed; the cues that sound by the end of the frame.
func _press_sending(command: Command, logged: bool = false) -> Array[StringName]:
	var fake: FakeAudio = auto_free(FakeAudio.new())
	_sounds.audio = fake
	var button: Button = _button()
	add_child(button)
	if logged:
		button.pressed.connect(func() -> void: _queue.submit_logged(command))
	else:
		button.pressed.connect(func() -> void: _queue.submit(command))
	button.pressed.emit()
	await _frames()
	return fake.cues


func test_an_order_with_a_sound_of_its_own_drops_its_buttons_click() -> void:
	assert_array(await _press_sending(Command.surrender(1))).is_empty()


## ADR 0057 A8: the commander's line does not answer every QUEUE (cooldown, Commander voice off),
## so a build card keeps its tap with the shipped data, and no chirp comes with it.
func test_a_local_queue_keeps_its_cards_click_with_the_shipped_data() -> void:
	_sounds.def = load(UiSounds.DEF_PATH) as UiSoundsDef
	assert_bool(_sounds.def.silent_commands.has(Command.Type.QUEUE)).is_false()
	assert_array(await _press_sending(Command.queue(1, 0))).is_equal([UiSounds.CUE_CLICK])


func test_an_order_without_a_sound_of_its_own_keeps_its_buttons_click_and_no_chirp() -> void:
	var cues: Array[StringName] = await _press_sending(Command.stop(1, PackedInt32Array([1])))
	assert_array(cues).is_equal([UiSounds.CUE_CLICK])


func test_only_the_local_players_order_drops_the_click() -> void:
	assert_array(await _press_sending(Command.surrender(2))).is_equal([UiSounds.CUE_CLICK])
	_sounds.local_player = 2
	assert_array(await _press_sending(Command.surrender(2))).is_empty()


func test_an_unset_local_player_warns_once_and_keeps_the_click() -> void:
	_sounds.local_player = -1
	(
		assert_error(func() -> void: _queue.submit(Command.surrender(1)))
		. is_push_warning("UiSounds: local_player is not set; orders keep their clicks")
	)
	assert_array(await _press_sending(Command.surrender(1))).is_equal([UiSounds.CUE_CLICK])


func test_a_logged_command_drops_no_click() -> void:
	assert_array(await _press_sending(Command.surrender(1), true)).is_equal([UiSounds.CUE_CLICK])


func test_nothing_plays_while_the_service_is_muted() -> void:
	_service.call(&"add_mute_reason", &"ad")
	var button: Button = _button()
	add_child(button)
	button.pressed.emit()
	await _frames()
	assert_int(_active(&"ui_click")).is_equal(0)
	_service.call(&"clear_mute_reason", &"ad")


func test_a_node_outside_the_tree_plays_nothing() -> void:
	remove_child(_sounds)
	var button: Button = _button()
	add_child(button)
	button.pressed.emit()
	_queue.submit(Command.stop(1, PackedInt32Array([1])))
	await _frames()
	assert_int(_active(&"ui_click")).is_equal(0)


func test_a_node_without_data_is_silent() -> void:
	_sounds.def = null
	var button: Button = _button()
	add_child(button)
	button.pressed.emit()
	_queue.submit(Command.stop(1, PackedInt32Array([1])))
	await _frames()
	assert_int(_active(&"ui_click")).is_equal(0)


func test_the_shipped_data_loads() -> void:
	var def: UiSoundsDef = load(UiSounds.DEF_PATH) as UiSoundsDef
	assert_object(def).is_not_null()
	assert_int(def.max_voices).is_greater(0)
