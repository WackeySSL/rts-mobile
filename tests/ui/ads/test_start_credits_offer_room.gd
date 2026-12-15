extends GdUnitTestSuite
## P698c: the StartCreditsOffer's `no_room` (the screen has no room for it), on the fake ad backend
## and a temp-file ledger as test_start_credits_offer.gd. The screen's part is
## tests/ui/menu/test_map_select_generated.gd.

var _h: AdServiceHarness
var _service: Node
var _screen: Control
var _clock: int = 0


func before_test() -> void:
	_h = AdServiceHarness.new()
	_service = auto_free(_h.make(true))
	add_child(_service)
	_screen = auto_free(Control.new())
	add_child(_screen)
	_clock = 0


func after_test() -> void:
	_h.dispose()


func _settings() -> AdsSettingsDef:
	return AdsSettingsDef.load_default()


func _offer() -> StartCreditsOffer:
	var offer: StartCreditsOffer = StartCreditsOffer.new()
	offer.use_service(_service)
	offer.now_ms = func() -> int: return _clock
	_screen.add_child(offer)
	return offer


func _button(offer: StartCreditsOffer) -> Button:
	return offer.get_node("OfferButton") as Button


func _fake() -> FakeAdBackend:
	return AdServiceHarness.fake(_service)


func _tap(offer: StartCreditsOffer) -> void:
	_clock += _settings().reward_arm_ms
	_button(offer).pressed.emit()
	await AdServiceHarness.frames(3)


## P698c: with `no_room` the offer takes no space and offers nothing, and a tap grants nothing;
## room again brings it back as it was. Its held height counts the button and the gap either way.
func test_no_room_hides_the_offer_and_room_brings_it_back() -> void:
	var offer: StartCreditsOffer = _offer()
	assert_bool(offer.is_offered()).is_true()
	var held: float = offer.held_px()
	assert_float(held).is_greater(_button(offer).get_combined_minimum_size().y)
	offer.no_room = true
	assert_bool(offer.visible).is_false()
	assert_bool(offer.is_offered()).is_false()
	assert_float(offer.held_px()).is_equal(held)  # The same height while it gives way.
	await _tap(offer)
	assert_int(_service.pending_start_credits()).is_equal(0)
	offer.no_room = false
	assert_bool(offer.visible).is_true()
	assert_bool(offer.is_offered()).is_true()
