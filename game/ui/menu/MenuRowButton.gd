class_name MenuRowButton
extends Button
## A numbered menu row (ADR 0052 section 3, ADR 0066): a `MenuRow` of at least 48 dp holding its
## word, the number on the left and the arrow on the right, both over it and taking no touch. The
## first row shown is filled amber (`MenuRowOn`). With a `hint` the row is `HINT_DP` tall and shows
## the word with one muted line under it (the PLAY level, so each item says what it is); then the
## word is `word`, not `text`. The main menu and every `MenuLevel` build their items with it.

const TOKENS: StringName = &"HudTokens"
const ARROW: Texture2D = preload("res://assets/art/svg/ui/menu_arrow.svg")
const HINT_DP: float = 64.0
const PAD_DP: float = 14.0  ## The number's and the arrow's distance from the row's edge.
const NUMBER_DP: float = 28.0
const ARROW_DP: float = 18.0
const WORDS_LEFT_DP: float = 52.0  ## Where the word starts (the theme's `MenuRow` margin).

## Where the row leads (a `MenuRoutes` id).
var route: StringName = &""
var word: String = ""
var hint: String = ""
var number: Label
var arrow: TextureRect

var _words: VBoxContainer
var _word_label: Label
var _hint_label: Label
var _first: bool = false
var _index: int = 1  # Kept like `_first`: a row readied after `show_as` keeps its number.
var _floor: DpMinSize


static func make(word_text: String, to: StringName, hint_text: String = "") -> MenuRowButton:
	var row: MenuRowButton = MenuRowButton.new()
	row.word = word_text
	row.route = to
	row.hint = hint_text
	return row


func _ready() -> void:
	theme_type_variation = &"MenuRow"
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_floor = DpMinSize.new()
	_floor.min_dp = Vector2(0.0, HINT_DP if hint != "" else 48.0)
	add_child(_floor)
	number = Label.new()
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(number)
	number.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	arrow = TextureRect.new()
	arrow.texture = ARROW
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(arrow)
	if hint == "":
		text = word
	else:
		_build_words()
	show_as(_index, _first, not disabled)
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and arrow != null:
		_layout()


## Numbers the row ("01"), colours it for `first` (amber) and shows its arrow only while `enabled`
## (a row whose route nobody registered stays, disabled and without its arrow).
func show_as(index: int, first: bool, enabled: bool) -> void:
	_index = index
	_first = first
	disabled = not enabled
	if number == null:
		return
	arrow.visible = enabled
	number.text = "%02d" % index
	theme_type_variation = &"MenuRowOn" if first else &"MenuRow"
	number.theme_type_variation = &"MenuNumberOn" if first else &"MenuNumber"
	var ink: StringName = &"ground_deep" if first else &"text"
	arrow.modulate = arrow.get_theme_color(ink, TOKENS)
	if _words != null:
		_word_label.theme_type_variation = &"MenuOptionNameOn" if first else &"MenuOptionName"
		_hint_label.theme_type_variation = &"MenuLockNoteOn" if first else &"MenuLockNote"


## A new hint line (the count of missions done); the row keeps its height.
func set_hint(text_now: String) -> void:
	hint = text_now
	if _hint_label != null:
		_hint_label.text = text_now


func _build_words() -> void:
	_words = VBoxContainer.new()
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_words)
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_word_label = _line(word, &"MenuOptionName")
	_hint_label = _line(hint, &"MenuLockNote")


func _line(line_text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = line_text
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_child(label)
	return label


func _layout() -> void:
	var pad: float = UiScale.dp(PAD_DP)
	number.offset_left = pad
	number.offset_right = pad + UiScale.dp(NUMBER_DP)
	arrow.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	arrow.offset_left = -(pad + UiScale.dp(ARROW_DP))
	arrow.offset_right = -pad
	arrow.offset_top = -UiScale.dp(ARROW_DP) * 0.5
	arrow.offset_bottom = UiScale.dp(ARROW_DP) * 0.5
	if _words != null:
		_words.offset_left = UiScale.dp(WORDS_LEFT_DP)
		_words.offset_right = -(pad + UiScale.dp(ARROW_DP) + pad)
