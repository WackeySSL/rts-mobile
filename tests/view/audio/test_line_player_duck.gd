extends GdUnitTestSuite
## LinePlayer's ducks (ADR 0057 section 9 and Amendment 1): a line holds the Sfx and the Music duck
## it was given for its length, then lets both back over the release; a player lifts only the duck
## it set, so stopping the idle unit player never lifts the commander's. Driven by `_process` with
## fixed steps, so no clock is read.

const SERVICE_SCRIPT: String = "res://game/view/audio/audio_service.gd"
const SETTINGS_PATH: String = "res://data/audio_settings.tres"

var _service: Node
var _settings: AudioSettings


func before_test() -> void:
	_settings = (load(SETTINGS_PATH) as AudioSettings).duplicate()
	_settings.fade_ms = 0
	_service = (load(SERVICE_SCRIPT) as GDScript).new()
	_service.set("settings", _settings)
	add_child(_service)


func after_test() -> void:
	_service.set(&"sfx_duck_db", 0.0)
	_service.set(&"music_duck_db", 0.0)
	_service.call(&"set_step", &"Music", _settings.default_music_step)
	_service.call(&"set_sound_step", _settings.default_sfx_step)
	_service.free()


func _line(seconds: float) -> AudioStreamWAV:
	var line: AudioStreamWAV = AudioStreamWAV.new()
	line.format = AudioStreamWAV.FORMAT_8_BITS
	line.mix_rate = 1000
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(int(seconds * 1000))
	line.data = bytes
	return line


func _commander() -> LinePlayer:
	return _service.get(&"commander_lines") as LinePlayer


func _ducks() -> Array[float]:
	return [float(_service.get(&"sfx_duck_db")), float(_service.get(&"music_duck_db"))]


func test_a_commander_line_holds_both_ducks_then_releases_them() -> void:
	var lines: LinePlayer = _commander()
	assert_bool(lines.play_line(_line(0.3), 0.0, 1.0, 6.0, 250, 8.0)).is_true()
	assert_array(_ducks()).is_equal([6.0, 8.0])
	lines._process(0.2)
	assert_array(_ducks()).is_equal([6.0, 8.0])  # Inside the 0.3 s line.
	lines._process(0.2)  # The hold ends; the release starts on the next step.
	lines._process(0.125)
	var half: Array[float] = _ducks()
	assert_float(half[0]).is_equal_approx(3.0, 0.01)
	assert_float(half[1]).is_equal_approx(4.0, 0.01)
	lines._process(0.2)
	assert_array(_ducks()).is_equal([0.0, 0.0])
	assert_bool(lines.is_processing()).is_false()


func test_a_unit_line_ducks_the_effects_only() -> void:
	var lines: LinePlayer = _service.get(&"lines") as LinePlayer
	assert_bool(lines.play_line(_line(0.3), 0.0, 1.0, 4.0, 120)).is_true()
	assert_array(_ducks()).is_equal([4.0, 0.0])
	lines.stop_line()
	assert_array(_ducks()).is_equal([0.0, 0.0])


func test_a_player_lifts_only_the_duck_it_set() -> void:
	assert_bool(_commander().play_line(_line(0.3), 0.0, 1.0, 6.0, 250, 8.0)).is_true()
	(_service.get(&"lines") as LinePlayer).stop_line()  # Idle: it holds no duck.
	assert_array(_ducks()).is_equal([6.0, 8.0])
	_commander().stop_line()
	assert_array(_ducks()).is_equal([0.0, 0.0])
	_commander().stop_line()  # Twice: nothing to lift.
	assert_array(_ducks()).is_equal([0.0, 0.0])


func test_a_line_without_a_duck_touches_neither_bus() -> void:
	_service.set(&"music_duck_db", 2.0)  # Someone else's offset stays.
	assert_bool(_commander().play_line(_line(0.3))).is_true()
	assert_bool(_commander().is_processing()).is_false()
	_commander().stop_line()
	assert_float(float(_service.get(&"music_duck_db"))).is_equal(2.0)
