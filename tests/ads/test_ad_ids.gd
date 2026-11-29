extends GdUnitTestSuite
## P405: AdIds. Google's test units, the cfg reader and its fallbacks (ADR 0039 section 9). The
## fake IDs here are built at run time, so no ID literal enters the repository.

const RunDir: GDScript = preload("res://tests/support/run_dir.gd")
const TEST_PUBLISHER: String = "ca-app-pub-3940256099942544/"

var _path: String
var _device_path: String
var _dir: String


func before_test() -> void:
	_dir = RunDir.make("test_ad_ids")
	_path = _dir + "/test_ad_ids.cfg"
	_device_path = _dir + "/test_consent_device.cfg"


func after_test() -> void:
	RunDir.remove(_dir)


func _fake(digit: String) -> String:
	return "ca-app-pub-%s/%s" % [digit.repeat(16), digit.repeat(10)]


func _write(values: Dictionary) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	for key: String in values:
		cfg.set_value("units", key, values[key])
	assert_int(cfg.save(_path)).is_equal(OK)


func test_the_constants_are_googles_test_units() -> void:
	for unit: String in [AdIds.TEST_BANNER, AdIds.TEST_INTERSTITIAL, AdIds.TEST_REWARDED]:
		assert_bool(unit.begins_with(TEST_PUBLISHER)).is_true()
	var ids: AdIds = AdIds.new()
	assert_str(ids.unit(AdIds.KIND_BANNER)).is_equal(AdIds.TEST_BANNER)
	assert_str(ids.unit(AdBackend.KIND_INTERSTITIAL)).is_equal(AdIds.TEST_INTERSTITIAL)
	assert_str(ids.unit(AdBackend.KIND_REWARDED)).is_equal(AdIds.TEST_REWARDED)
	assert_str(ids.unit(&"other")).is_empty()


func test_a_debug_build_uses_test_units_even_with_a_file() -> void:
	_write({"banner": _fake("1"), "interstitial": _fake("2"), "rewarded": _fake("3")})
	var ids: AdIds = AdIds.load_units(true, _path)
	assert_str(ids.banner).is_equal(AdIds.TEST_BANNER)
	assert_str(ids.interstitial).is_equal(AdIds.TEST_INTERSTITIAL)
	assert_str(ids.rewarded).is_equal(AdIds.TEST_REWARDED)
	assert_bool(ids.uses_test_units).is_true()


func test_a_release_build_reads_the_file() -> void:
	_write({"banner": _fake("1"), "interstitial": _fake("2"), "rewarded": _fake("3")})
	var ids: AdIds = AdIds.load_units(false, _path)
	assert_str(ids.banner).is_equal(_fake("1"))
	assert_str(ids.interstitial).is_equal(_fake("2"))
	assert_str(ids.rewarded).is_equal(_fake("3"))
	assert_bool(ids.uses_test_units).is_false()


func test_a_missing_file_falls_back_to_test_units() -> void:
	var ids: AdIds = AdIds.load_units(false, "user://no_such_ad_ids.cfg")
	assert_str(ids.banner).is_equal(AdIds.TEST_BANNER)
	assert_bool(ids.uses_test_units).is_true()


func test_a_missing_or_malformed_key_falls_back_for_that_key_only() -> void:
	_write({"banner": _fake("1"), "interstitial": "not an id", "rewarded": ""})
	var ids: AdIds = AdIds.load_units(false, _path)
	assert_str(ids.banner).is_equal(_fake("1"))
	assert_str(ids.interstitial).is_equal(AdIds.TEST_INTERSTITIAL)
	assert_str(ids.rewarded).is_equal(AdIds.TEST_REWARDED)
	assert_bool(ids.uses_test_units).is_false()


func test_the_test_device_hash_is_read_from_its_file_or_empty() -> void:
	assert_str(AdIds.test_device_hash("user://no_such_device.cfg")).is_empty()
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("consent", "test_device_hash", " abc123 ")
	assert_int(cfg.save(_device_path)).is_equal(OK)
	assert_str(AdIds.test_device_hash(_device_path)).is_equal("abc123")
