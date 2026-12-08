class_name SkirmishPicker
extends MenuScreen
## The picker level of a Skirmish stepper (plan row NS13b, ADR 0066): the stepper's title (SIDE, MAP
## or LEVEL) at the top left over one card per value on a `PagedList` (the footer pager shows only
## above one page, so it never scrolls), the back link reading "‹ SKIRMISH". A card is at least
## 48 dp: its word and, for a side, its emblem. The current value is marked by the word "✓" and an
## outlined card (`MenuItemOn`), never by colour alone. A value above the player's rank is a
## disabled card, dim, with the lock and "RANK n" like the stepper's value: it cannot be tapped (the
## arrows still step to it to look at it). A tap on an open card emits `picked` and nothing else;
## the owner (`MapSelect`) sets the stepper and pops. Map thumbnails are left out: a card is one
## 48 dp row and the picture already shows the current map. No Command, no sim.

signal picked(id: StringName)

const CHECK: String = "✓"
const CHECK_DP: float = 20.0
const ICON_DP: float = 24.0
const LOCK_DP: float = 14.0
const COLUMN_DP: float = 264.0
const PAD_DP: float = 12.0  ## The face's distance from the card's left and right edge.


## One value: its id, word, emblem (or null) and the "RANK n" note of a locked one ("" when open).
class Option:
	extends RefCounted
	var id: StringName
	var word: String
	var note: String
	var art: Texture2D

	static func make(
		id_in: StringName, word_in: String, note_in: String = "", art_in: Texture2D = null
	) -> Option:
		var made: Option = Option.new()
		made.id = id_in
		made.word = word_in
		made.note = note_in
		made.art = art_in
		return made


var heading: String = ""  ## The title: the stepper's caption.
var options: Array[Option] = []
var current: StringName = &""
var list: PagedList
var cards: Dictionary[StringName, Button] = {}
## Each card's padded face, measured for the column width.
var faces: Dictionary[StringName, Control] = {}

var _title: Label


func _ready() -> void:
	top_left = true
	super()
	_title = Label.new()
	_title.text = heading
	_title.theme_type_variation = &"CapsTitle"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(_title)
	list = PagedList.new()
	list.min_column_dp = COLUMN_DP
	column.add_child(list)
	var rows: Array[Control] = []
	for option: Option in options:
		cards[option.id] = _card(option)
		rows.append(cards[option.id])
	list.set_items(rows)
	_fit_columns()
	use_footer()
	bind_pager(list, _reserved_px())
	list.page_changed.connect(_on_page_changed)
	_on_page_changed(list.page(), list.pages())


func screen_name() -> String:
	return heading


func _reserved_px() -> float:
	return _title.get_combined_minimum_size().y + UiScale.dp(GAP_DP)


func _apply() -> void:
	super()
	if list != null:
		list.reserved_px = _reserved_px()
		_fit_columns()


## A column is at least as wide as the widest card's face, so a word is never cut (Michael): with
## less room the list takes one column and more pages.
func _fit_columns() -> void:
	var widest: float = 0.0
	for face: Control in faces.values():
		widest = maxf(widest, face.get_combined_minimum_size().x)
	list.min_column_dp = maxf(COLUMN_DP, ceilf(widest / UiScale.dp(1.0)))


func _on_page_changed(_page: int, pages: int) -> void:
	pager.visible = pages > 1


## The card: a flat 48 dp button with its face (check, emblem, word, lock row) laid over it.
func _card(option: Option) -> Button:
	var card: Button = Button.new()
	card.name = StringName("Card_" + String(option.id))
	card.theme_type_variation = &"MenuItemOn" if option.id == current else &"MenuItem"
	card.disabled = option.note != ""
	if not card.disabled:
		card.pressed.connect(picked.emit.bind(option.id))
	_floor(card, BUTTON_DP)
	var pad: MarginContainer = MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	faces[option.id] = pad
	for edge: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + edge, roundi(UiScale.dp(PAD_DP)))
	var face: HBoxContainer = HBoxContainer.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	pad.add_child(face)
	var check: Label = _label(face, CHECK if option.id == current else "", &"MenuOptionName")
	check.name = &"Check"
	_floor(check, Vector2(CHECK_DP, 0.0))
	if option.art != null:
		var icon: TextureRect = _art(face, option.art)
		_floor(icon, Vector2.ONE * ICON_DP)
	var word: Label = _label(
		face, option.word, &"MenuOptionNameLocked" if card.disabled else &"MenuOptionName"
	)
	word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if card.disabled:
		_floor(_art(face, MenuStepper.LOCK_ART), Vector2.ONE * LOCK_DP)
		_label(face, option.note, &"MenuLockNote").name = &"Note"
	return card


func _label(parent: Control, text: String, look: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = look
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _art(parent: Control, texture: Texture2D) -> TextureRect:
	var art: TextureRect = TextureRect.new()
	art.texture = texture
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(art)
	return art


func _floor(control: Control, min_dp: Vector2) -> void:
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = min_dp
	control.add_child(floor_dp)
