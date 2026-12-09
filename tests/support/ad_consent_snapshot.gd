extends RefCounted
## What a suite leaves of the AdService autoload's consent answer, put back (UiStateGuard names a
## leftover answer as "AdService has a consent answer"). A suite that puts a real MenuRoot in the
## tree (the main scene, the intro's hand-over) asks the autoload for consent: it keeps `take()` in
## `before_test` and hands it to `restore` in `after_test`, so the next suite starts with consent
## unknown. Test-only: it reads and writes the autoload's private consent fields, as the ad suites
## do.

## The fields that make `AdService.consent_state()` and the SDK start: all three are put back.
const FIELDS: Array[StringName] = [&"_consent_known", &"_can_request_ads", &"_initialised"]


## The autoload's consent fields as they stand now.
static func take() -> Dictionary[StringName, Variant]:
	var saved: Dictionary[StringName, Variant] = {}
	for field: StringName in FIELDS:
		saved[field] = AdService.get(field)
	return saved


## Puts the fields of `saved` (a `take()`) back and empties it, so a second call changes nothing.
static func restore(saved: Dictionary[StringName, Variant]) -> void:
	for field: StringName in saved:
		AdService.set(field, saved[field])
	saved.clear()
