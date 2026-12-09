extends GdUnitTestSuite
## The window guard session hook (row 122): a suite that ends with the window at another size is
## named in one line and the window is put back; a clean suite, and events that do not end a suite,
## print nothing. The runner config registers the hook, so every run, CI shards included, uses it.

const WindowGuardHook: GDScript = preload("res://tests/support/window_guard_hook.gd")
const HOOK_PATH: String = "res://tests/support/window_guard_hook.gd"
const LEAKER: String = "res://tests/fake/test_turns_the_window.gd"
const PORTRAIT: Vector2i = Vector2i(720, 1280)

var _before := Vector2i.ZERO


func before_test() -> void:
	_before = get_window().size


func after_test() -> void:
	get_window().size = _before


func test_a_suite_that_leaves_the_window_upright_is_named_and_the_window_restored() -> void:
	var hook: GdUnitTestSessionHook = _quiet_hook()
	get_window().size = PORTRAIT
	hook.call("_on_test_event", GdUnitEvent.new().suite_after(LEAKER, "test_turns_the_window"))
	var lines: PackedStringArray = hook.get("lines")
	assert_int(lines.size()).is_equal(1)
	assert_str(lines[0]).starts_with(WindowGuardHook.PREFIX + ": " + LEAKER)
	assert_str(lines[0]).contains("left the window at 720x1280")
	assert_str(lines[0]).contains("restored to %dx%d" % [_before.x, _before.y])
	assert_that(get_window().size).is_equal(_before)


func test_a_clean_suite_prints_nothing() -> void:
	var hook: GdUnitTestSessionHook = _quiet_hook()
	assert_str(hook.call("check", LEAKER)).is_empty()
	assert_int((hook.get("lines") as PackedStringArray).size()).is_equal(0)


func test_only_the_end_of_a_suite_is_checked() -> void:
	var hook: GdUnitTestSessionHook = _quiet_hook()
	get_window().size = PORTRAIT
	hook.call("_on_test_event", GdUnitEvent.new().suite_before(LEAKER, "test_turns_the_window", 1))
	assert_int((hook.get("lines") as PackedStringArray).size()).is_equal(0)
	assert_that(get_window().size).is_equal(PORTRAIT)


func test_the_runner_config_registers_and_enables_the_hook() -> void:
	var hooks: Dictionary[String, bool] = GdUnitSettings.get_session_hooks()
	assert_bool(hooks.get(HOOK_PATH, false)).is_true()
	var loaded := GdUnitTestSessionHookService.instance().load_hook(HOOK_PATH)
	assert_bool(loaded.is_success()).override_failure_message(loaded.error_message()).is_true()
	var registered := GdUnitTestSessionHookService.instance().enigne_hooks.filter(
		func(hook: GdUnitTestSessionHook) -> bool:
			return hook.get_script().resource_path == HOOK_PATH
	)
	assert_int(registered.size()).is_equal(1)
	assert_bool(GdUnitTestSessionHookService.is_enabled(registered[0])).is_true()


func _quiet_hook() -> GdUnitTestSessionHook:
	var hook: GdUnitTestSessionHook = WindowGuardHook.new()
	hook.set("echo", false)
	hook.call("capture")
	return hook
