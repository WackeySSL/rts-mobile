class_name FakeConsentForm
extends CanvasLayer
## The test version's consent form, which FakeUmp draws in the editor, on the web preview and in
## every build without the real UMP plugin (ADR 0039 section 3); the Play build shows Google's own
## form and never this one. A menu stack of its own over everything, in the menus' look:
## `ConsentFormScreen` holds the words and the buttons, and the privacy policy opens on top of it.
## Ignores the pause.

const LAYER: int = 130
const GROUP: StringName = &"consent_form"  ## Settings leaves Back to a form on screen.
const THEME_PATH: String = "res://game/ui/theme.tres"  ## Loaded when shown, not with the autoload.
## The look when the menu's picture cannot be drawn (`HudTokens`' ground).
const GROUND: Color = Color8(28, 33, 39)

var stack: MenuStack
var form: ConsentFormScreen


## Accept and Decline always; Close (the form dismissed, nothing changed) only for `with_close`.
static func build(
	with_close: bool, on_accept: Callable, on_decline: Callable, on_close: Callable
) -> FakeConsentForm:
	var out: FakeConsentForm = FakeConsentForm.new()
	out.name = "FakeConsentForm"
	out.layer = LAYER
	out.process_mode = Node.PROCESS_MODE_ALWAYS
	out.form = ConsentFormScreen.new()
	out.form.with_close = with_close
	out.form.on_accept = on_accept
	out.form.on_decline = on_decline
	out.form.on_close = on_close
	return out


func _ready() -> void:
	add_to_group(GROUP)
	add_child(HudTheme.new())  # First: it scales the theme of the roots added after it.
	stack = MenuStack.new()
	stack.name = &"FormStack"
	stack.theme = load(THEME_PATH) as Theme
	stack.backdrop_color = GROUND
	stack.reduced = MenuPrefs.reduced_effects()
	stack.back_enabled = false  # The form needs an answer; only a page over it goes back.
	stack.screen_changed.connect(_on_screen)
	add_child(stack)
	MenuBackdrop.attach(stack)
	stack.push(form)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(form) and stack == null:
		form.free()  # Built and never shown.


func _on_screen(_screen: MenuScreen) -> void:
	stack.back_enabled = stack.depth() > 1
