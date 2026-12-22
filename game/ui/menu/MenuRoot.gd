class_name MenuRoot
extends Node
## Puts the main menu on the stack of `main_menu.tscn` (menu.tscn itself stays an empty stack, which
## the stack tests rely on). It registers the routes that exist (`MenuRoutesDefaults`) before the
## menu is pushed, so each button is live at the first show, then opens the screen `MenuFlow` was
## asked for (a lesson's end returns to the tutorial screen), if its route is registered; a route
## nobody registered, or one whose factory gives nothing, is dropped with a warning.
## The app always opens this menu, on a new installation too: no lesson starts by itself (Michael,
## 2026-12-22, row 275; ADR 0044 section 1).

@export var stack_path: NodePath = ^"../MenuStack"

## Tests replace these before the node enters the tree.
## Asks for consent once more when the first try failed (`AdService.ensure_consent(true)`): once per
## menu entry (each costs at most one consent timeout; there is no per-session cap), never on the
## battle screen. Invalid means there is no ad service.
var retry_consent: Callable = Callable()
var routes: MenuRoutes = MenuRoutes.shared
var register_defaults: bool = true
var take_pending: Callable = func() -> StringName: return MenuFlow.take_pending_screen()
## The service that plays the menu music: the `AudioService` autoload unless a test sets another
## node with `play_music`.
var audio: Node = null


func _ready() -> void:
	audio = audio if audio != null else get_node_or_null("/root/AudioService")
	if not retry_consent.is_valid():
		var ads: Node = get_node_or_null("/root/AdService")
		if ads != null:
			retry_consent = Callable(ads, "ensure_consent").bind(true)
	if audio != null:
		audio.call(&"play_music", &"menu")  # ADR 0041 section 5: the menu music starts with the menu.
	var stack: MenuStack = get_node_or_null(stack_path) as MenuStack
	if stack == null:
		push_error("MenuRoot: no MenuStack at %s (from %s)" % [stack_path, get_path()])
		return
	MenuBackdrop.attach(stack)
	if register_defaults:
		MenuRoutesDefaults.register(routes)
	var main: MainMenu = MainMenu.new()
	main.routes = routes
	stack.push(main)
	var pending: StringName = take_pending.call()
	if retry_consent.is_valid():
		retry_consent.call()  # Fire and forget.
	if pending == &"":
		return
	var screen: MenuScreen = routes.make(pending)
	if screen == null:
		push_warning("MenuRoot: no screen for the pending route %s, dropped" % pending)
		return
	stack.push(screen)
