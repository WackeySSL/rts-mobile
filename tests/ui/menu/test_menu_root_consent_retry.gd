extends GdUnitTestSuite
## ADS1a: the menu root asks for consent once per entry (AdService.retry_consent_if_failed), and
## only the menu root does: the battle screen and everything else never name the retry.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"

var _menu: Control
var _calls: int = 0
var _h: AdServiceHarness


func before_test() -> void:
	_calls = 0
	_h = AdServiceHarness.new()


func after_test() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
	_h.dispose()


func _count() -> void:
	_calls += 1


func _open(retry: Callable, pending: StringName = &"") -> void:
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	(_menu.get_node("MenuStack") as MenuStack).slide_ms = 0
	var root: MenuRoot = MenuRoot.new()
	root.routes = MenuRoutes.new()
	root.take_pending = func() -> StringName: return pending
	root.retry_consent = retry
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
	await _open(Callable(service, "retry_consent_if_failed"))
	await AdServiceHarness.frames(2)
	assert_int(service.consent_state()).is_equal(service.ConsentState.YES)
	assert_int(ump.info_updates).is_equal(2)


func test_a_success_is_not_asked_again_when_the_menu_opens() -> void:
	var service: Node = auto_free(_h.make(false))
	assert_bool(await service.ensure_consent()).is_true()
	await _open(Callable(service, "retry_consent_if_failed"))
	await AdServiceHarness.frames(2)
	assert_int(AdServiceHarness.ump(service).info_updates).is_equal(1)


## Only the menu root may ask: the battle screen, the view, the sim and the HUD never name it.
func test_only_the_menu_root_and_the_service_name_the_retry() -> void:
	var allowed: Array[String] = ["res://game/ads/AdService.gd", "res://game/ui/menu/MenuRoot.gd"]
	var found: Array[String] = []
	for path: String in _gd_files("res://game"):
		if FileAccess.get_file_as_string(path).contains("retry_consent_if_failed"):
			found.append(path)
	found.sort()
	assert_array(found).is_equal(allowed)


func _gd_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_gd_files(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir.path_join(file))
	return out
