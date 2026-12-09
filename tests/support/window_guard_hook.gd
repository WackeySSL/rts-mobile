## Test infra only (row 122): a gdUnit4 session hook that names each test suite which ends with the
## root window at another size or the screen at another orientation than at session start, then puts
## both back so the next suite starts clean. The line stays in the console log (CI shards included),
## so the suite that leaks can be fixed at its source; restoring only keeps the others honest.
## Registered in project.godot under [gdunit4] hooks/session_hooks; gdUnit4 loads it by path,
## and its loader needs this script to extend GdUnitTestSessionHook directly.
extends GdUnitTestSessionHook

const PREFIX := "WINDOW LEAK"

## Every leak line, oldest first (tests read it).
var lines: PackedStringArray = []
## False keeps a test's own staged leak out of the console log, where CI readers grep for PREFIX.
var echo := true

var _size := Vector2i.ZERO
var _orientation := 0


func _init() -> void:
	super(
		"Window guard",
		"Names each suite that leaves the window resized or turned, then restores it (row 122)."
	)


func startup(session: GdUnitTestSession) -> GdUnitResult:
	capture()
	session.test_event.connect(_on_test_event)
	return GdUnitResult.success()


func shutdown(session: GdUnitTestSession) -> GdUnitResult:
	if session.test_event.is_connected(_on_test_event):
		session.test_event.disconnect(_on_test_event)
	return GdUnitResult.success()


## Takes the current window size and screen orientation as the clean state.
func capture() -> void:
	_size = _window().size
	_orientation = DisplayServer.screen_get_orientation()


## Compares the window with the clean state after `suite_path` ended. On a difference it returns
## (and, with `echo`, prints) one line naming the suite and both states, then restores the clean
## state; otherwise it returns "".
func check(suite_path: String) -> String:
	var window := _window()
	var size := window.size
	var orientation := DisplayServer.screen_get_orientation()
	if size == _size and orientation == _orientation:
		return ""
	var line := (
		"%s: %s left the window at %dx%d (orientation %d); restored to %dx%d (orientation %d)"
		% [
			PREFIX,
			suite_path,
			size.x,
			size.y,
			orientation,
			_size.x,
			_size.y,
			_orientation,
		]
	)
	if echo:
		print(line)
	lines.append(line)
	if orientation != _orientation:
		DisplayServer.screen_set_orientation(_orientation as DisplayServer.ScreenOrientation)
	if size != _size:
		window.size = _size
	return line


func _on_test_event(event: GdUnitEvent) -> void:
	if event.type() == GdUnitEvent.TESTSUITE_AFTER:
		check(event.resource_path())


func _window() -> Window:
	return (Engine.get_main_loop() as SceneTree).root
