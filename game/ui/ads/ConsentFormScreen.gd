class_name ConsentFormScreen
extends MenuScreen
## The words and buttons of `FakeConsentForm`, the test version's stand-in for Google's consent
## form (row 285): what the ads pay for, what a yes and a no mean, where to change the answer, and
## a small line saying whose form this is. Yes and no have the same size, look and place in the tab
## order, so neither is pushed (EU rules for consent). It does not imitate Google's form. The whole
## text stands on one screen: the buttons beside it where the screen is wide, under it upright.

const TITLE: String = "YOUR PRIVACY"
const PAY: String = "Treadline is free to play. Ads pay for making it."
const MEANING: String = (
	"If you agree, Google and its ad partners may use data from this device, such as its advertising"
	+ " ID, to pick and measure ads. If you do not agree, ads can still show, but they are not"
	+ " picked from your personal data."
)
const CHANGE: String = "You can change your answer later: Settings, Account, Privacy options."
const NOTE: String = (
	"Test version: the ads are placeholders and this form sends nothing. The version on Google Play"
	+ " shows Google's own form."
)
const AGREE: String = "I AGREE"
const REFUSE: String = "I DO NOT AGREE"
const POLICY: String = "PRIVACY POLICY"
## A link, so it is no third answer.
const LINK_VARIATION: StringName = &"MenuFooterLink"
const CLOSE: String = "KEEP MY ANSWER"
const TEXT_GAP_DP: float = 8.0
const MAX_DP: float = 720.0  ## The widest the form grows (a tablet).
const TEXT_SHARE: float = 2.0  ## The text's share of a wide form, to the buttons' 1.

var on_accept: Callable
var on_decline: Callable
## Closes with nothing changed; only the privacy options form offers it (`with_close`).
var on_close: Callable
var with_close: bool = false

var _body: BoxContainer


func _ready() -> void:
	top_left = true
	super()
	_body = BoxContainer.new()
	_body.name = &"Body"
	var plate: PanelContainer = PanelContainer.new()
	plate.theme_type_variation = &"MenuSectionPlate"  # The words stay readable over the picture.
	column.add_child(plate)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	plate.add_child(page)
	page.add_child(_body)
	page.add_child(_label(NOTE, &"MenuFooterHint"))  # The whole width: the smallest phone needs it.
	var words: VBoxContainer = _pane(TEXT_SHARE)
	var title: Label = _label(TITLE, &"CapsTitle")
	words.add_child(title)
	for text: String in [PAY, MEANING]:
		words.add_child(_label(text))
	if not with_close:  # Opened from Privacy options, the player knows the way.
		words.add_child(_label(CHANGE))
	var buttons: VBoxContainer = _pane(1.0)
	_button(buttons, &"Accept", AGREE, on_accept)
	_button(buttons, &"Decline", REFUSE, on_decline)
	if with_close:
		_button(buttons, &"Close", CLOSE, on_close)
	var link: Button = _button(buttons, &"Policy", tr(POLICY) + " \u203a", _open_policy)
	link.theme_type_variation = LINK_VARIATION
	_apply()


func screen_name() -> String:
	return tr(TITLE)


## The text and the buttons side by side in a wide room, one over the other in a tall one.
func _apply() -> void:
	super()
	if _body == null or not is_inside_tree():
		return
	var room: Vector2 = get_viewport().get_visible_rect().size
	_body.vertical = UiScale.is_portrait_size(Vector2i(room))
	column.custom_minimum_size.x = minf(column_room_px(), UiScale.dp(MAX_DP))
	_body.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP * 2.0)))
	for pane: Node in _body.get_children():
		var gap_dp: float = GAP_DP if pane.get_index() == 1 else TEXT_GAP_DP
		(pane as Control).add_theme_constant_override("separation", roundi(UiScale.dp(gap_dp)))


func _open_policy() -> void:
	var stack: MenuStack = get_parent() as MenuStack
	if stack != null:
		stack.push(PrivacyPolicyScreen.new())


func _pane(share: float) -> VBoxContainer:
	var pane: VBoxContainer = VBoxContainer.new()
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.size_flags_stretch_ratio = share
	_body.add_child(pane)
	return pane


func _button(pane: VBoxContainer, id: StringName, text: String, action: Callable) -> Button:
	var button: Button = add_button(tr(text), action)
	button.name = id
	button.reparent(pane, false)
	return button


func _label(text: String, variation: StringName = &"") -> Label:
	var label: Label = Label.new()
	label.text = tr(text)
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label
