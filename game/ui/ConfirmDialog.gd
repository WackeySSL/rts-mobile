class_name ConfirmDialog
extends ModalFrame
## A question with two answers over the HUD (ADR 0019 section 6; P124 builds the pause menu's
## confirms from it). Hidden until `open()`; the no button stands on the left.
## With `dismiss_outside` a touch outside the panel answers no (the sale of the last producer,
## P272); the pause menu's confirms keep the plain rule.
## The card is at most `MAX_DP` wide and never wider than the safe rect's room, and the question and
## the detail wrap inside it (plan row NS20b, ADR 0066): "SELLING IT LOSES THE MATCH" is one line
## sideways and two on a 360 dp phone upright, so no dialog scrolls at the floor.
## Its plate is the theme's `ConfirmPanel` (NS22's look pass, Michael 2026-12-16): opaque, so a
## dialog over the pause menu shows nothing of it, with a wider inner margin than the menus' plate.

signal confirmed
signal cancelled
## A tap outside answered no (UiSounds plays the back cue; a button answer has its own meta).
signal back_requested

## The card's widest, dp (two 136 dp answers and the gap fit well inside it).
const MAX_DP: float = 440.0
const PANEL_VARIATION: StringName = &"ConfirmPanel"

@export var question: String = ""
@export var detail: String = ""
@export var yes_text: String = ""
@export var no_text: String = ""
@export var dismiss_outside: bool = false

var _no: Button
var _yes: Button
var _question: Label
var _detail: Label


func _ready() -> void:
	super()
	panel.theme_type_variation = PANEL_VARIATION
	_question = add_label(column, question, &"CapsTitle")
	_detail = add_label(column, detail, &"Label")
	for label: Label in [_question, _detail]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row: HBoxContainer = HBoxContainer.new()
	column.add_child(row)
	row.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	_no = add_button(row, no_text, _answer.bind(false))
	_no.name = &"NoButton"
	_no.set_meta(&"ui_cue", &"ui_back")
	_yes = add_button(row, yes_text, _answer.bind(true))
	_yes.name = &"YesButton"
	_yes.set_meta(&"ui_cue", &"ui_confirm")
	_apply_dp()


## The column's width: `MAX_DP`, or the safe rect's room less its margins and the plate's padding
## where that is narrower. A wrapped label has no width of its own, so the column sets it.
func _apply_dp() -> void:
	super()
	if panel == null:
		return
	var room: float = UiScale.safe_rect_base().size.x
	room -= 2.0 * UiScale.dp(SafeAreaMargin.DEFAULT_MARGIN_DP)
	room -= panel.get_theme_stylebox(&"panel").get_minimum_size().x
	column.custom_minimum_size.x = minf(UiScale.dp(MAX_DP), floorf(room))


## Sets the question, the detail and the yes button's word after `_ready` too (the pause menu's
## Exit reads its own words in a lesson and in a mission).
func set_words(new_question: String, new_detail: String, new_yes: String) -> void:
	question = new_question
	detail = new_detail
	yes_text = new_yes
	if _question != null:
		_question.text = question
		_detail.text = detail
		_detail.visible = detail != ""
		_yes.text = yes_text


func open() -> void:
	show_over(_no)


## A press outside the panel answers no and goes no further (nothing under the card sees it).
func _input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if not dismiss_outside or not visible or touch == null or not touch.pressed:
		return
	if not panel.get_global_rect().has_point(touch.position):
		get_viewport().set_input_as_handled()
		back_requested.emit()
		_answer(false)


## Hides the dialog without an answer (the match ended under it).
func close() -> void:
	visible = false


func _answer(yes: bool) -> void:
	visible = false
	if yes:
		confirmed.emit()
	else:
		cancelled.emit()
