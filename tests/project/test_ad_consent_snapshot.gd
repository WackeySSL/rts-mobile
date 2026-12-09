extends GdUnitTestSuite
## `AdConsentSnapshot`: a suite that lets the AdService autoload answer consent and puts the
## snapshot back leaves nothing for UiStateGuard; one that does not is named by it.

const AdConsentSnapshot: GDScript = preload("res://tests/support/ad_consent_snapshot.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const LEAK: String = "AdService has a consent answer (a suite asked the autoload for consent)"

var _outer: Dictionary[StringName, Variant] = {}


func before_test() -> void:
	_outer = AdConsentSnapshot.take()  # Whatever happens below, the next suite finds it as it was.


func after_test() -> void:
	AdConsentSnapshot.restore(_outer)


func test_a_restored_snapshot_leaves_no_consent_answer() -> void:
	assert_array(UiStateGuard.ad_service_leaks(get_tree())).is_empty()
	var saved: Dictionary[StringName, Variant] = AdConsentSnapshot.take()
	assert_array(saved.keys()).contains_exactly(AdConsentSnapshot.FIELDS)
	_answer()
	assert_array(UiStateGuard.ad_service_leaks(get_tree())).contains([LEAK])
	AdConsentSnapshot.restore(saved)
	assert_array(UiStateGuard.ad_service_leaks(get_tree())).is_empty()
	for field: StringName in AdConsentSnapshot.FIELDS:
		assert_that(AdService.get(field)).override_failure_message(String(field)).is_equal(
			_outer[field]
		)
	assert_bool(saved.is_empty()).is_true()


func test_a_snapshot_is_put_back_once() -> void:
	var saved: Dictionary[StringName, Variant] = AdConsentSnapshot.take()
	AdConsentSnapshot.restore(saved)
	_answer()
	AdConsentSnapshot.restore(saved)  # Used up: the answer given since stays.
	assert_array(UiStateGuard.ad_service_leaks(get_tree())).contains([LEAK])


## What a real MenuRoot's consent retry leaves: an answer, ads allowed, the SDK started.
func _answer() -> void:
	for field: StringName in AdConsentSnapshot.FIELDS:
		AdService.set(field, true)
