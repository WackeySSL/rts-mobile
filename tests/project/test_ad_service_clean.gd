extends GdUnitTestSuite
## Isolation guard (row 113 follow-up): the `/root/AdService` autoload is shared by every suite. A
## suite that builds a menu without injecting `retry_consent`, or opens a banner band on the
## autoload and never releases it, leaves consent answered or a banner request open. A later
## suite's ad band (the pause menu's, a menu's) then finds a banner where the case expects none.
## The suites run in path order, so this one (tests/project) fails in the shard that holds the
## leaking suite, with the names of what was left. The same check is in `UiStateGuard.leaks`.
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")


func test_no_suite_left_a_banner_or_a_consent_answer_on_the_ad_service() -> void:
	(
		assert_array(UiStateGuard.ad_service_leaks(get_tree()))
		. override_failure_message(
			(
				"an earlier suite left the AdService autoload dirty: %s"
				% [UiStateGuard.ad_service_leaks(get_tree())]
			)
		)
		. is_empty()
	)


## The detector sees each kind of leftover (a guard that cannot fail guards nothing).
func test_the_detector_names_a_banner_request_and_a_consent_answer() -> void:
	var ads: Node = get_tree().root.get_node("AdService")
	ads.call("show_banner")
	var open_request: Array[String] = UiStateGuard.ad_service_leaks(get_tree())
	ads.call("hide_banner")
	await await_idle_frame()  # The release takes effect at idle.
	assert_array(open_request).is_not_empty()
	assert_array(UiStateGuard.ad_service_leaks(get_tree())).is_empty()
	ads.set("_consent_known", true)
	var answered: Array[String] = UiStateGuard.ad_service_leaks(get_tree())
	ads.set("_consent_known", false)
	assert_array(answered).has_size(1)
	assert_array(UiStateGuard.ad_service_leaks(get_tree())).is_empty()
