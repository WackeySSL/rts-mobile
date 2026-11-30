extends GdUnitTestSuite
## ADS1a: the consent retry at the main menu. A first try that ended without UMP's answer (offline,
## an error, the timeout) or that never ran is asked once more; a success and an explicit refusal
## are not. Fail closed: no ad request while consent is unknown or failed. No loop: nothing but
## the menu's entry asks again (the menu side is tests/ui/menu/test_menu_root_consent_retry.gd).

var _h: AdServiceHarness


func before_test() -> void:
	_h = AdServiceHarness.new()


func after_test() -> void:
	_h.dispose()


func _make() -> Node:
	return auto_free(_h.make(false))


## A service whose first try ended offline.
func _failed_first_try() -> Node:
	var service: Node = _make()
	AdServiceHarness.ump(service).offline = true
	assert_bool(await service.ensure_consent()).is_false()
	return service


func test_an_offline_first_try_is_retried_once_and_the_ad_can_then_load() -> void:
	var service: Node = await _failed_first_try()
	var ump: FakeUmp = AdServiceHarness.ump(service)
	var fake: FakeAdBackend = AdServiceHarness.fake(service)
	assert_bool(service._consent_retry_due()).is_true()
	assert_int(fake.initializations).is_equal(0)
	ump.offline = false
	assert_bool(await service.retry_consent_if_failed()).is_true()
	assert_int(ump.info_updates).is_equal(2)
	assert_int(service.consent_state()).is_equal(service.ConsentState.YES)
	assert_int(fake.initializations).is_equal(1)
	service.show_banner()
	assert_int(service.banner_height_dp()).is_equal(FakeAdBackend.DEFAULT_BANNER_HEIGHT_DP)
	assert_bool(service._consent_retry_due()).is_false()


func test_a_timed_out_first_try_is_retried() -> void:
	var service: Node = _make()
	var ump: FakeUmp = AdServiceHarness.ump(service)
	ump.info_never_answers = true
	var out: Array = AdServiceHarness.start(service.ensure_consent)
	_h.clock_ms = AdServiceHarness.consent_timeout_ms(service)
	await AdServiceHarness.frames(2)
	assert_array(out).contains_exactly([false])
	assert_bool(service._consent_retry_due()).is_true()
	ump.info_never_answers = false
	assert_bool(await service.retry_consent_if_failed()).is_true()
	assert_int(ump.info_updates).is_equal(2)


func test_a_form_that_failed_to_load_is_retried() -> void:
	var service: Node = _make()
	var ump: FakeUmp = AdServiceHarness.ump(service)
	ump.consent_required = true
	ump.form_load_fails = true
	assert_bool(await service.ensure_consent()).is_false()
	assert_bool(service._consent_retry_due()).is_true()
	ump.form_load_fails = false
	assert_bool(await service.retry_consent_if_failed()).is_true()
	assert_int(ump.forms_shown).is_equal(1)


func test_a_first_try_that_never_ran_is_retried() -> void:
	var service: Node = _make()
	service._consent_known = false  # The intro never asked (skipped or not started).
	assert_int(service.consent_state()).is_equal(service.ConsentState.UNKNOWN)
	assert_bool(service._consent_retry_due()).is_true()
	assert_bool(await service.retry_consent_if_failed()).is_true()
	assert_int(AdServiceHarness.ump(service).info_updates).is_equal(1)


func test_a_success_is_not_retried() -> void:
	var service: Node = _make()
	assert_bool(await service.ensure_consent()).is_true()
	assert_bool(service._consent_retry_due()).is_false()
	assert_bool(await service.retry_consent_if_failed()).is_true()
	assert_int(AdServiceHarness.ump(service).info_updates).is_equal(1)


func test_an_explicit_refusal_is_not_retried() -> void:
	var service: Node = _make()
	var ump: FakeUmp = AdServiceHarness.ump(service)
	ump.consent_required = true
	ump.obtained = false
	ump.decline_limits_ads = false  # UMP answered: no ads.
	assert_bool(await service.ensure_consent()).is_false()
	assert_int(service.consent_state()).is_equal(service.ConsentState.NO)
	assert_bool(service._consent_retry_due()).is_false()
	assert_bool(await service.retry_consent_if_failed()).is_false()
	assert_int(ump.info_updates).is_equal(1)
	assert_int(ump.forms_shown).is_equal(1)


func test_fail_closed_while_consent_failed_or_unknown() -> void:
	var service: Node = await _failed_first_try()
	var fake: FakeAdBackend = AdServiceHarness.fake(service)
	AdServiceHarness.play_three_matches(service)
	service.show_banner()
	assert_bool(await service.retry_consent_if_failed()).is_false()  # Still offline.
	assert_bool(service.rewarded_ready(&"x")).is_false()
	assert_bool(await service.maybe_show_interstitial(&"post_match")).is_false()
	assert_int(service.banner_height_dp()).is_equal(0)
	assert_array(fake.calls).override_failure_message("ad calls without consent").is_empty()


func test_a_failed_retry_does_not_loop() -> void:
	var service: Node = await _failed_first_try()
	var ump: FakeUmp = AdServiceHarness.ump(service)
	var seen: Array[bool] = []
	service.consent_finished.connect(func(allowed: bool) -> void: seen.append(allowed))
	assert_bool(await service.retry_consent_if_failed()).is_false()
	await AdServiceHarness.frames(5)
	service._notification(Node.NOTIFICATION_APPLICATION_RESUMED)  # A resume asks nothing here.
	await AdServiceHarness.frames(5)
	assert_int(ump.info_updates).is_equal(2)  # The first try and one retry, nothing else.
	assert_array(seen).contains_exactly([false])
	assert_bool(service._consent_retry_due()).is_true()  # The next menu entry may try once more.


func test_a_retry_while_a_run_is_in_flight_starts_no_second_run() -> void:
	var service: Node = _make()
	var ump: FakeUmp = AdServiceHarness.ump(service)
	service._consent_known = false
	ump.info_never_answers = true
	var first: Array = AdServiceHarness.start(service.ensure_consent)
	var retry: Array = AdServiceHarness.start(service.retry_consent_if_failed)
	await AdServiceHarness.frames(2)
	assert_int(ump.info_updates).is_equal(1)
	_h.clock_ms = AdServiceHarness.consent_timeout_ms(service)
	await AdServiceHarness.frames(3)
	assert_array(first).contains_exactly([false])
	assert_array(retry).contains_exactly([false])
	assert_int(ump.info_updates).is_equal(1)
