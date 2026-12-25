class_name MenuRoutes
extends RefCounted
## Where the main menu's buttons lead (plan P524). A row that builds a screen registers a factory
## under its route; the main menu reads this table every time it shows, so a later row plugs in
## without an edit of the menu. A route nobody registered leaves its button present but disabled.

## A route was registered or the table was cleared: a shown menu looks again.
signal changed

const MISSIONS: StringName = &"missions"  # P708 (MissionsScreen)
const SKIRMISH: StringName = &"skirmish"  # P525 (map select)
const TUTORIAL: StringName = &"tutorial"  # P544 (TutorialScreen)
const TUTORIAL_NEXT: StringName = &"tutorial_next"  # TUT1 (TutorialNext, after Basics)
const HOW_TO_PLAY: StringName = &"how_to_play"  # P527
const SETTINGS: StringName = &"settings"  # P526
const RANK: StringName = &"rank"  # P664 (RankScreen)
const CONTINUE: StringName = &"continue"  # P515 (resume)
const LICENCES: StringName = &"licences"  # P529 (LicencesScreen)
const PRIVACY_POLICY: StringName = &"privacy_policy"  # Row 285 (PrivacyPolicyScreen)
const PLAY: StringName = &"play"  # NS10 (PlayLevel: Missions, Skirmish, Tutorial)
## NS10 (MoreLevel: Rank, How to play, Credits); Settings is on the main menu since P897.
const MORE: StringName = &"more"

## The table the app uses; tests make their own with `MenuRoutes.new()`.
static var shared: MenuRoutes = MenuRoutes.new()

var _factories: Dictionary[StringName, Callable] = {}


## `factory` takes no argument and returns a new `MenuScreen`; register `X.new`, never a lambda (a
## lambda in the static table breaks the teardown order at exit), or it is refused with a warning.
func register(route: StringName, factory: Callable) -> void:
	if not factory.is_standard():
		# A lambda or a bound Callable in the static `shared` table outlives its script at exit.
		push_warning("MenuRoutes: route %s needs a standard Callable (X.new), not a lambda" % route)
		return
	_factories[route] = factory
	changed.emit()


## Empties the table (tests, so routes do not leak between suites).
func clear() -> void:
	_factories.clear()
	changed.emit()


func has(route: StringName) -> bool:
	return _factories.has(route) and _factories[route].is_valid()


## A new screen for `route`, or null when none is registered.
func make(route: StringName) -> MenuScreen:
	return (_factories[route].call() as MenuScreen) if has(route) else null


## Pushes the screen of `route` on the stack `from` stands in (a menu button's action); nothing
## happens for a route nobody registered or a `from` outside a stack. A level gets this table, so
## its own rows lead through the same routes as the menu that opened it.
func open_from(from: Node, route: StringName) -> void:
	var stack: MenuStack = from.get_parent() as MenuStack
	if stack != null and has(route):
		var screen: MenuScreen = make(route)
		if screen is MenuLevel:
			(screen as MenuLevel).routes = self
		stack.push(screen)
