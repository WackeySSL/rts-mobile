class_name MenuStepper
extends HBoxContainer
## One row of a stepper screen (ADR 0066, plan row NS13): its word, then `‹ value ›`. The two
## arrows (48 x 48 dp) step; the value, an outlined box, is a target of its own (`value_pressed`:
## NS13b opens a picker from it). A locked value is shown dim with the lock glyph and "RANK n" under
## its word, so the lock explains itself. The owner decides what stepping means; this row holds no
## state and takes no side.

signal stepped(delta: int)  ## An arrow: -1 for ‹, +1 for ›.
signal value_pressed

const LOCK_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_lock.svg")
const ARROW_DP: Vector2 = Vector2(48.0, 48.0)
const ICON_DP: float = 24.0
const LOCK_DP: float = 14.0
const PAD_DP: Vector2 = Vector2(4.0, 2.0)
const GAP_DP: float = 6.0

var caption: Label
var prev: Button
var value: Button
var next: Button
var name_label: Label
var note: HBoxContainer  ## The lock glyph and the rank word, shown while the value is locked.
var note_label: Label
var count: int = 0  ## How many values the arrows step through.

var _icon: TextureRect
var _pad: MarginContainer


static func make(caption_text: String) -> MenuStepper:
	var row: MenuStepper = MenuStepper.new()
	row.caption.text = caption_text
	return row


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption = Label.new()
	caption.theme_type_variation = &"MenuEyebrow"
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(caption)
	prev = _arrow("‹", -1)
	value = Button.new()
	value.theme_type_variation = &"MenuItem"
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.pressed.connect(value_pressed.emit)
	value.add_child(_floor(Vector2(0.0, ARROW_DP.y)))
	add_child(value)
	next = _arrow("›", 1)
	_build_face()
	fit()


## The sizes in dp; the owner calls it again when the scale changes.
func fit() -> void:
	add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	var pad: Vector2 = UiScale.dp(1.0) * PAD_DP
	for side: String in ["left", "right"]:
		_pad.add_theme_constant_override("margin_" + side, roundi(pad.x))
	for side: String in ["top", "bottom"]:
		_pad.add_theme_constant_override("margin_" + side, roundi(pad.y))
	_icon.custom_minimum_size = Vector2.ONE * UiScale.dp(ICON_DP)
	(note.get_child(0) as Control).custom_minimum_size = Vector2.ONE * UiScale.dp(LOCK_DP)


## The value's word with the emblem `art` (or none); a non-empty `lock_note` marks it locked.
func show_value(word: String, lock_note: String = "", art: Texture2D = null) -> void:
	name_label.text = word
	name_label.theme_type_variation = (
		&"MenuOptionNameLocked" if lock_note != "" else &"MenuOptionName"
	)
	note_label.text = lock_note
	note.visible = lock_note != ""
	_icon.texture = art
	_icon.visible = art != null


func is_locked() -> bool:
	return note.visible


## Arrows work while there is more than one value to step to.
func set_count(values: int) -> void:
	count = values
	prev.disabled = values < 2
	next.disabled = values < 2


func _arrow(glyph: String, step: int) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"MenuItem"
	button.text = glyph
	button.add_child(_floor(ARROW_DP))
	button.pressed.connect(stepped.emit.bind(step))
	add_child(button)
	return button


func _floor(size_dp: Vector2) -> DpMinSize:
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = size_dp
	return floor_dp


## The value's face lies over its button and takes no touch: the emblem, the word and, locked, the
## lock row under it.
func _build_face() -> void:
	_pad = MarginContainer.new()
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.add_child(_pad)
	_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var face: HBoxContainer = HBoxContainer.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.alignment = BoxContainer.ALIGNMENT_CENTER
	_pad.add_child(face)
	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.add_child(_icon)
	var words: VBoxContainer = VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	face.add_child(words)
	name_label = Label.new()
	name_label.theme_type_variation = &"MenuOptionName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	words.add_child(name_label)
	note = HBoxContainer.new()
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	note.visible = false
	words.add_child(note)
	var glyph: TextureRect = TextureRect.new()
	glyph.texture = LOCK_ART
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	note.add_child(glyph)
	note_label = Label.new()
	note_label.theme_type_variation = &"MenuLockNote"
	note_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(note_label)
