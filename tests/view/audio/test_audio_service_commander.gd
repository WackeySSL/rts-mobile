extends GdUnitTestSuite
## AudioService's Commander bus (ADR 0057 Amendment 1, plan row CV5a): its own player and step,
## the "Commander voice" switch (off mutes the bus and keeps the step), a mute reason stops the
## commander line and lifts its ducks, and the Music duck is a bus offset under the step. A fresh
## service per test; the shared buses go back to the defaults afterwards.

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
	_service.call(&"clear_mute_reason", &"ad")
	_service.set(&"commander_enabled", true)
	_service.set(&"music_duck_db", 0.0)
	_service.call(&"set_step", &"Music", _settings.default_music_step)
	_service.call(&"set_step", &"Commander", _settings.default_commander_step)
	_service.free()


func _bus_muted(bus: StringName) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))


func _line_stream() -> AudioStreamWAV:
	var line: AudioStreamWAV = AudioStreamWAV.new()
	line.format = AudioStreamWAV.FORMAT_8_BITS
	line.mix_rate = 1000
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(300)  # 0.3 s.
	line.data = bytes
	return line


func test_the_commander_bus_has_its_step_and_its_own_player() -> void:
	var lines: LinePlayer = _service.get(&"commander_lines")
	assert_object(lines).is_not_null()
	assert_str(String(lines.bus)).is_equal("Commander")
	assert_str(String((_service.get(&"lines") as LinePlayer).bus)).is_equal("Voice")
	assert_int(_service.call(&"get_step", &"Commander")).is_equal(_settings.default_commander_step)
	assert_bool(_service.call(&"can_play", &"Commander")).is_true()
	_service.call(&"set_step", &"Commander", 0)
	assert_bool(_bus_muted(&"Commander")).is_true()
	assert_bool(_bus_muted(&"Voice")).is_false()
	assert_bool(_service.call(&"can_play", &"Commander")).is_false()
	assert_bool(lines.play_line(_line_stream())).is_false()


func test_the_commander_switch_mutes_the_bus_and_keeps_the_step() -> void:
	var lines: LinePlayer = _service.get(&"commander_lines")
	_service.call(&"set_step", &"Commander", 6)
	assert_bool(lines.play_line(_line_stream(), 0.0, 1.0, 6.0, 250, 8.0)).is_true()
	_service.set(&"commander_enabled", false)
	assert_bool(lines.playing).is_false()
	assert_float(float(_service.get(&"music_duck_db"))).is_equal(0.0)
	assert_bool(_bus_muted(&"Commander")).is_true()
	assert_bool(_service.call(&"can_play", &"Commander")).is_false()
	assert_int(_service.call(&"get_step", &"Commander")).is_equal(6)
	_service.call(&"set_step", &"Commander", 7)  # The slider moves while off: still muted.
	assert_bool(_bus_muted(&"Commander")).is_true()
	_service.set(&"commander_enabled", true)
	assert_bool(_bus_muted(&"Commander")).is_false()
	var db: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Commander"))
	assert_float(db).is_equal_approx(linear_to_db(0.7), 0.001)
	assert_bool(_service.call(&"can_play", &"Commander")).is_true()


func test_a_mute_reason_stops_the_commander_line_and_its_ducks() -> void:
	var lines: LinePlayer = _service.get(&"commander_lines")
	assert_bool(lines.play_line(_line_stream(), 0.0, 1.0, 6.0, 250, 8.0)).is_true()
	assert_float(float(_service.get(&"music_duck_db"))).is_equal(8.0)
	assert_float(float(_service.get(&"sfx_duck_db"))).is_equal(6.0)
	_service.call(&"add_mute_reason", &"ad")
	assert_bool(lines.playing).is_false()
	assert_float(float(_service.get(&"music_duck_db"))).is_equal(0.0)
	assert_float(float(_service.get(&"sfx_duck_db"))).is_equal(0.0)
	assert_bool(lines.play_line(_line_stream())).is_false()


func test_the_music_duck_lowers_the_music_bus_under_its_step() -> void:
	_service.call(&"set_step", &"Music", 10)
	var music: int = AudioServer.get_bus_index(&"Music")
	_service.set(&"music_duck_db", 8.0)
	assert_float(AudioServer.get_bus_volume_db(music)).is_equal_approx(-8.0, 0.001)
	assert_float(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Ui"))).is_equal(0.0)
	_service.set(&"music_duck_db", 0.0)
	assert_float(AudioServer.get_bus_volume_db(music)).is_equal_approx(0.0, 0.001)
