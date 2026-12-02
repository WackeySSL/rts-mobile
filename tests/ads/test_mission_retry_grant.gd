extends GdUnitTestSuite
## P733: the rewarded retry's grant in the ads layer. AdLedger keeps one grant (mission id and
## credits) in the `ads` section; a start of that mission takes it once and a start of another drops
## it; AdService saves a grant at once and caps it; no interstitial while one is pending (AdCaps);
## the data holds 500, inside both caps.

const MISSION: StringName = &"c1m3"
const OTHER: StringName = &"c1m4"

var _h: AdServiceHarness


func before_test() -> void:
	_h = AdServiceHarness.new()


func after_test() -> void:
	_h.dispose()


func _service() -> Node:
	return auto_free(_h.make(true))


## What the file holds, read by a second SaveService on the same path.
func _section_in_file() -> Dictionary:
	var other: Node = AdServiceHarness.SaveServiceScript.new()
	other.set_path_override(_h.save_path())
	var values: Dictionary = other.get_section(&"ads")
	other.free()
	return values


func test_the_grant_is_taken_once_by_its_own_mission() -> void:
	var ledger: AdLedger = AdLedger.new()
	assert_bool(ledger.grant_mission_retry(MISSION, 500, 500)).is_true()
	assert_int(ledger.take_mission_retry(MISSION, 500)).is_equal(500)
	assert_int(ledger.take_mission_retry(MISSION, 500)).is_equal(0)
	assert_str(String(ledger.retry_mission)).is_empty()


func test_another_missions_start_drops_the_grant() -> void:
	var ledger: AdLedger = AdLedger.new()
	ledger.grant_mission_retry(MISSION, 500, 500)
	assert_int(ledger.take_mission_retry(OTHER, 500)).is_equal(0)
	assert_int(ledger.take_mission_retry(MISSION, 500)).is_equal(0)


func test_a_new_grant_replaces_and_never_adds() -> void:
	var ledger: AdLedger = AdLedger.new()
	ledger.grant_mission_retry(MISSION, 500, 500)
	assert_bool(ledger.grant_mission_retry(OTHER, 500, 500)).is_true()
	assert_str(String(ledger.retry_mission)).is_equal(String(OTHER))
	assert_int(ledger.retry_credits).is_equal(500)


func test_a_grant_is_capped_and_needs_an_id_and_credits() -> void:
	var ledger: AdLedger = AdLedger.new()
	assert_bool(ledger.grant_mission_retry(&"", 500, 500)).is_false()
	assert_bool(ledger.grant_mission_retry(MISSION, 0, 500)).is_false()
	assert_bool(ledger.grant_mission_retry(MISSION, 500, 0)).is_false()
	assert_str(String(ledger.retry_mission)).is_empty()
	assert_bool(ledger.grant_mission_retry(MISSION, 9000, 500)).is_true()
	assert_int(ledger.take_mission_retry(MISSION, 300)).is_equal(300)  # Capped on take too.


func test_the_grant_round_trips_and_a_broken_one_loads_as_none() -> void:
	var ledger: AdLedger = AdLedger.new()
	ledger.grant_mission_retry(MISSION, 500, 500)
	var back: AdLedger = AdLedger.from_dict(ledger.to_dict())
	assert_str(String(back.retry_mission)).is_equal(String(MISSION))
	assert_int(back.retry_credits).is_equal(500)
	var broken: Array[Dictionary] = [
		{"retry_mission": "c1m3", "retry_credits": 0},
		{"retry_mission": "", "retry_credits": 500},
		{"retry_mission": 7, "retry_credits": 500},
		{"retry_mission": "c1m3", "retry_credits": -5},
		{"retry_mission": "c1m3", "retry_credits": "500"},
	]
	for data: Dictionary in broken:
		var loaded: AdLedger = AdLedger.from_dict(data)
		var msg: String = str(data)
		assert_str(String(loaded.retry_mission)).override_failure_message(msg).is_empty()
		assert_int(loaded.retry_credits).override_failure_message(msg).is_equal(0)


func test_no_interstitial_while_a_grant_is_pending() -> void:
	var settings: AdsSettingsDef = AdsSettingsDef.load_default()
	var ledger: AdLedger = AdLedger.new()
	ledger.completed_matches = settings.interstitial_free_matches + 5
	ledger.play_s_since_interstitial = settings.interstitial_min_play_s + 60
	assert_bool(AdCaps.may_show_interstitial(settings, ledger, &"post_match", true)).is_true()
	ledger.grant_mission_retry(MISSION, 500, 500)
	var why: StringName = AdCaps.denial_reason(settings, ledger, &"post_match", true)
	assert_str(String(why)).is_equal("retry_pending")
	ledger.take_mission_retry(MISSION, 500)
	assert_bool(AdCaps.may_show_interstitial(settings, ledger, &"post_match", true)).is_true()


func test_the_service_saves_a_grant_at_once_and_a_take() -> void:
	var service: Node = _service()
	assert_bool(service.grant_mission_retry(MISSION)).is_true()
	assert_dict(_section_in_file()).contains_key_value("retry_mission", "c1m3")
	assert_dict(_section_in_file()).contains_key_value("retry_credits", 500)
	assert_int(service.take_mission_retry(OTHER)).is_equal(0)
	assert_dict(_section_in_file()).contains_key_value("retry_mission", "")
	assert_bool(service.grant_mission_retry(&"")).is_false()


func test_a_grant_survives_a_restart_of_the_app() -> void:
	_service().grant_mission_retry(MISSION)
	var again: Node = _service()
	assert_int(again.take_mission_retry(MISSION)).is_equal(500)


func test_the_data_holds_500_inside_both_caps() -> void:
	var settings: AdsSettingsDef = load(AdsSettingsDef.PATH) as AdsSettingsDef
	var rules: RulesDef = load("res://data/rules.tres") as RulesDef
	assert_int(settings.reward_retry_credits).is_equal(500)
	assert_int(settings.reward_retry_credits).is_less_equal(settings.start_credits_bonus_max)
	assert_int(settings.reward_retry_credits).is_less_equal(rules.bonus_credits_max)
	assert_str(settings.reward_retry_text % settings.reward_retry_credits).is_equal(
		"Retry with +500 credits"
	)
	assert_str(settings.reward_retry_mark).is_equal("AD")
	assert_str(settings.reward_retry_note).is_equal("No third star on this try")
	assert_array(Array(settings.validate())).is_empty()
	var bad: AdsSettingsDef = settings.duplicate() as AdsSettingsDef
	bad.reward_retry_credits = settings.start_credits_bonus_max + 1
	assert_str("\n".join(bad.validate())).contains("reward_retry_credits")
	bad = settings.duplicate() as AdsSettingsDef
	bad.reward_retry_note = "50% off"
	assert_str("\n".join(bad.validate())).contains("retry mark and note")
