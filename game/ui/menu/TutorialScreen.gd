class_name TutorialScreen
extends MenuScreen
## The Tutorial screen (plan row P544, ADR 0044 sections 1 and 2): the lessons in teaching order,
## one big row each (the thumb reaches them in portrait and in landscape alike) in the mission
## rows' look (NS14): the number, the title and under it DONE for a finished one (the word,
## never colour alone) or NEXT for the next unfinished one, whose row is the amber plate. A
## lesson not paid yet shows its reward as a small amber "+40 XP" tag at the row's right end
## (P674b; the value is `ProgressionDef.lesson_xp`); a paid one shows none. A tap starts the
## lesson through `MenuFlow` (a finished one is a replay); a lesson's end, Skip and Leave tutorial
## return here (`TutorialStart.RETURN_SCREEN`). The main menu and Settings open it through
## `MenuRoutes.TUTORIAL`. It hosts no banner: its foot slot stays empty. No Command, no sim.
## It never scrolls (plan row NS19, ADR 0066): the title stands at the top left, the hint line is
## the footer's, and the rows are a `PagedList` of `ROW_DP` rows (a title wraps to two lines at
## most), filled down each column as the missions are: two columns where the measured width holds
## two of `COLUMN_DP`, one otherwise, and the footer pager where they do not all fit.

const TITLE: String = "TUTORIAL"
const DONE_MARK: String = "DONE"
const NEXT_MARK: String = "NEXT"
## The reward tag of a lesson not paid yet (P674b); `%d` is `ProgressionDef.lesson_xp`.
const XP_TAG: String = "+%d XP"
const TAG_VARIATION: StringName = &"MenuTag"  ## 14 sp in the money amber.
const TAG_DP: float = 56.0  ## The tag's room at each row's right end ("+40 XP").
const NUMBER_DP: float = 28.0  ## As the mission rows': every title starts at the same x.
const HINT: String = "Each lesson is a short match. Finished ones can be played again."
const HEADING_VARIATION: StringName = &"CapsTitle"
const ROW_DP: float = 72.0  ## A title of two lines and its mark, with the row's margins.
const COLUMN_DP: float = 264.0

## Tests inject the flow before the screen is pushed; null means the MenuFlow autoload.
var flow: Node = null

var _buttons: Dictionary[StringName, Button] = {}
var _tags: Dictionary[StringName, Label] = {}
var _starting: bool = false
var _heading: Label
var _list: PagedList


func _ready() -> void:
	top_left = true  # The title and the rows stand at the top left, as a `MenuLevel`'s do.
	super()
	TutorialText.register()
	_heading = Label.new()
	_heading.text = tr(TITLE)
	_heading.theme_type_variation = HEADING_VARIATION
	column.add_child(_heading)
	_list = PagedList.new()
	_list.name = &"Lessons"
	_list.row_dp = ROW_DP
	_list.min_column_dp = COLUMN_DP
	_list.column_major = true  # As the missions: in order down the left column, then the right.
	column.add_child(_list)
	var rows: Array[Control] = []
	for id: StringName in TutorialStart.ORDER:
		var def: TutorialLessonDef = TutorialStart.lesson(id)
		if def == null:
			push_warning("TutorialScreen: no lesson file for %s" % id)
			continue
		rows.append(_row(id, rows.size() + 1))
	_list.set_items(rows)
	use_footer(tr(HINT))
	bind_pager(_list, _reserved_px())
	_list.page_changed.connect(_on_page_changed)
	_heading.minimum_size_changed.connect(_on_heading_changed)
	refresh()


## The column takes the safe width; the list's room is under the title.
func _apply() -> void:
	super()
	if _list != null:
		column.custom_minimum_size.x = column_room_px()
		_list.reserved_px = _reserved_px()


func _reserved_px() -> float:
	return _heading.get_combined_minimum_size().y + float(column.get_theme_constant(&"separation"))


func _on_heading_changed() -> void:
	_list.reserved_px = _reserved_px()


func _on_page_changed(_page: int, pages: int) -> void:
	pager.visible = pages > 1


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and not _buttons.is_empty():
		refresh()  # Back from a lesson or another screen: the marks may have changed.


## Each lesson's row reads its title, its mark (NEXT, DONE or none), its plate (amber for NEXT) and
## its reward tag; called again when the screen returns.
func refresh() -> void:
	var next: StringName = TutorialStart.next_lesson()
	for id: StringName in _buttons:
		var def: TutorialLessonDef = TutorialStart.lesson(id)
		var row: Control = _buttons[id].get_parent() as Control
		var is_next: bool = id == next and not TutorialDirector.is_done(id)
		(row.find_child("Title", true, false) as Label).text = tr(def.title_key).to_upper()
		var mark: String = ""
		if TutorialDirector.is_done(id):
			mark = tr(DONE_MARK)
		elif is_next:
			mark = tr(NEXT_MARK)
		(row.find_child("State", true, false) as Label).text = mark
		(row.find_child("Card", true, false) as Control).theme_type_variation = (
			&"MissionRowOn" if is_next else &"MissionRow"
		)
		(row.find_child("Number", true, false) as Label).theme_type_variation = (
			&"MenuNumberOn" if is_next else &"MenuNumber"
		)
		var unpaid: bool = not Progression.is_lesson_paid(id)
		_tags[id].visible = unpaid
		_tags[id].text = tr(XP_TAG) % Progression.lesson_xp()
		_buttons[id].disabled = _starting


## Back does nothing while a lesson starts: a pop would leave the flow starting it from the menu.
func on_back() -> bool:
	return _starting


## One lesson's row, `ROW_DP` tall (the list sizes it), as a mission row (NS14): a card
## (`MissionRow`, `MissionRowOn` for NEXT) holding the number, the title (two lines at most) over
## its mark, and the reward tag at the right end, all taking no touch, under a flat button over the
## whole row, which takes it. The words stop `GAP_DP` before the tag; the tag's room is kept while
## it hides, so the title does not jump when a lesson is paid.
func _row(id: StringName, place: int) -> Control:
	var root: Control = Control.new()
	root.name = String(id)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(root)  # In the tree before it is filled: the labels read the theme.
	var card: PanelContainer = PanelContainer.new()
	card.name = &"Card"
	card.theme_type_variation = &"MissionRow"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content: HBoxContainer = HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	card.add_child(content)
	var number: Label = _line(content, "%02d" % place, &"MenuNumber", &"Number")
	number.custom_minimum_size.x = UiScale.dp(NUMBER_DP)
	var words: VBoxContainer = VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	content.add_child(words)
	var title: Label = _line(words, "", &"MenuOptionName", &"Title")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.max_lines_visible = 2
	_line(words, "", &"MenuLockNote", &"State")
	var tag: Label = _line(content, "", TAG_VARIATION, &"XpTag")
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag.custom_minimum_size.x = UiScale.dp(TAG_DP)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tags[id] = tag
	var button: Button = Button.new()
	button.name = &"Button"
	button.flat = true
	button.theme_type_variation = &"CapsButton"
	button.pressed.connect(_on_lesson.bind(id))
	root.add_child(button)  # Last: over the card, so the whole row takes the touch.
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_buttons[id] = button
	return root


func _line(parent: Control, text: String, look: StringName, line_name: StringName) -> Label:
	var label: Label = Label.new()
	label.name = line_name
	label.text = text
	label.theme_type_variation = look
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _on_lesson(id: StringName) -> void:
	if _starting:
		return
	_starting = true
	refresh()
	var error: Error = await TutorialStart.start(_flow(), id)
	if error != OK:
		push_warning("TutorialScreen: lesson %s did not start (%s)" % [id, error_string(error)])
		_starting = false
		if is_inside_tree():
			refresh()


func screen_name() -> String:
	return tr(TITLE)


func _flow() -> Node:
	return flow if flow != null else MenuFlow
