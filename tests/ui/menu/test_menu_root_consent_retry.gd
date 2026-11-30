extends GdUnitTestSuite
## ADS1a: the menu root asks for consent once per entry (AdService.retry_consent_if_failed), and
## only the menu root does (the call-site scan is tests/project/test_consent_call_sites.gd).

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")

var _menu: Control
var _root: MenuRoot
var _calls: int = 0
var _h: AdServiceHarness
var _window_size_before: Vector2i
var _profile: UiMetrics


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_calls = 0
	_h = AdServiceHarness.new()
	_profile = UiProfiles.all()[&"desktop"]


func after_test() -> void:
	UiScale.clear_override()
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
	_h.dispose()


func _count() -> void:
	_calls += 1


func _open(retry: Callable, pending: StringName = &"") -> void:
	await _prepare_window(_profile)
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	(_menu.get_node("MenuStack") as MenuStack).slide_ms = 0
	var root: MenuRoot = MenuRoot.new()
	root.routes = MenuRoutes.new()
	root.take_pending = func() -> StringName: return pending
	root.retry_consent = retry
	_root = root
	_menu.add_child(root)
	add_child(_menu)
	await await_idle_frame()
	await await_idle_frame()


func test_opening_the_menu_asks_once() -> void:
	await _open(_count)
	assert_int(_calls).is_equal(1)
	await await_idle_frame()
	assert_int(_calls).is_equal(1)  # Nothing asks again while the menu stays open.


func test_a_menu_that_opens_a_pending_screen_asks_once() -> void:
	var routes: MenuRoutes = MenuRoutes.new()
	routes.register(&"fake", MenuScreen.new)
	await _prepare_window(_profile)
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	(_menu.get_node("MenuStack") as MenuStack).slide_ms = 0
	var root: MenuRoot = MenuRoot.new()
	root.routes = routes
	root.take_pending = func() -> StringName: return &"fake"
	root.retry_consent = _count
	_menu.add_child(root)
	add_child(_menu)
	await await_idle_frame()
	assert_int(_calls).is_equal(1)


func test_each_menu_entry_asks_once() -> void:
	await _open(_count)
	remove_child(_menu)
	_menu.free()
	_menu = null
	await _open(_count)
	assert_int(_calls).is_equal(2)


func test_a_failed_first_try_is_retried_when_the_menu_opens() -> void:
	var service: Node = auto_free(_h.make(false))
	var ump: FakeUmp = AdServiceHarness.ump(service)
	ump.offline = true
	assert_bool(await service.ensure_consent()).is_false()
	ump.offline = false
	await _open(Callable(service, "ensure_consent").bind(true))
	await AdServiceHarness.frames(2)
	assert_int(service.consent_state()).is_equal(service.ConsentState.YES)
	assert_int(ump.info_updates).is_equal(2)


## The core case upright: the retry does not depend on the menu's orientation.
func test_a_failed_first_try_is_retried_when_the_menu_opens_upright() -> void:
	_profile = UiProfiles.portrait()[&"desktop_portrait"]
	await test_a_failed_first_try_is_retried_when_the_menu_opens()


func test_a_success_is_not_asked_again_when_the_menu_opens() -> void:
	var service: Node = auto_free(_h.make(false))
	assert_bool(await service.ensure_consent()).is_true()
	await _open(Callable(service, "ensure_consent").bind(true))
	await AdServiceHarness.frames(2)
	assert_int(AdServiceHarness.ump(service).info_updates).is_equal(1)


## The menu is freed while its retry still waits: the run goes on in the service and nothing
## touches the freed menu.
func test_a_menu_freed_during_the_retry_leaves_no_error() -> void:
	var service: Node = auto_free(_h.make(false))
	var ump: FakeUmp = AdServiceHarness.ump(service)
	ump.info_never_answers = true
	service._consent_known = false
	await _open(Callable(service, "ensure_consent").bind(true))
	remove_child(_menu)
	_menu.free()
	_menu = null
	_h.clock_ms = AdServiceHarness.consent_timeout_ms(service)
	await AdServiceHarness.frames(4)
	assert_int(ump.info_updates).is_equal(1)
	assert_int(service.consent_state()).is_equal(service.ConsentState.NO)


## With no AdService in the tree `_ready` skips the retry quietly.
func test_no_ad_service_means_no_retry_and_no_error() -> void:
	var ads: Node = get_tree().root.get_node_or_null("AdService")
	assert_object(ads).is_not_null()
	get_tree().root.remove_child(ads)
	await _open(Callable())
	get_tree().root.add_child(ads)
	assert_bool(_root.retry_consent.is_valid()).is_false()
	assert_int(_calls).is_equal(0)


## Back from a match: the battle and the result ask nothing; the menu entry asks once.
func test_back_from_a_match_asks_once_on_the_menu_entry() -> void:
	var service: Node = auto_free(_h.make(false))
	var ump: FakeUmp = AdServiceHarness.ump(service)
	ump.offline = true
	assert_bool(await service.ensure_consent()).is_false()
	AdServiceHarness.play_three_matches(service)  # The match, its result and its interstitial try.
	assert_bool(await service.maybe_show_interstitial(&"post_match")).is_false()
	service._notification(Node.NOTIFICATION_APPLICATION_RESUMED)  # The pause menu's round trip.
	service._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await AdServiceHarness.frames(3)
	assert_int(ump.info_updates).is_equal(1)
	ump.offline = false
	await _open(Callable(service, "ensure_consent").bind(true))
	await AdServiceHarness.frames(2)
	assert_int(ump.info_updates).is_equal(2)
	assert_int(service.consent_state()).is_equal(service.ConsentState.YES)


## The banner's slot needs a known screen, as every menu suite sets it.
func _prepare_window(profile: UiMetrics) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
