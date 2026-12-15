class_name HowToPlayScreen
extends MenuScreen
## The How to play screen (ADR 0044 section 3, ADR 0066, plan row NS17): three levels on one
## screen, none of them scrolls. GROUPS lists the four groups of `HelpDef.GROUPS`; SECTIONS lists
## the sections of one group on a `PagedList` (two columns where the measured room holds them, else
## one); TEXT flows the entries of one section onto pages (`PagedText`) under the section's name.
## Back (the link at the top and the Android button) goes up one level; the link names where it
## goes. The pause menu opens the same screen over the battle. It hosts no banner. Open it with
## `stack.push(HowToPlayScreen.new())`; it loads `DEF_PATH` itself unless `help` is set first.

const DEF_PATH: String = "res://data/help/how_to_play.tres"
## The screen's own words are English source strings: `tr()` returns one as it is until a
## translation table (ADR 0043 question 12) has an entry for it.
const TITLE: String = "HOW TO PLAY"
const GROUP_TITLES: Dictionary[StringName, String] = {
	&"controls": "CONTROLS",
	&"battle": "BATTLE",
	&"base": "BASE",
	&"match-menus": "MATCH & MENUS",
}
const GROUPS_DP: float = 400.0  ## The widest the group list gets (the NS5 mockups' list width).
const READING_DP: float = 640.0  ## The widest the section list and the text get.

var help: HelpDef
## The group on show (&"" on the group level) and the section on show (null above the text).
var open_group: StringName = &""
var open_section: HelpSectionDef = null

var _title: Label
var _list: PagedList
var _text: PagedText


func _ready() -> void:
	top_left = true
	super()
	if help == null:
		help = load(DEF_PATH) as HelpDef
	if help == null:
		push_error("HowToPlayScreen: cannot load %s" % DEF_PATH)
		help = HelpDef.new()  # An empty list, so the screen still opens and Back works.
	use_footer()
	_show_groups()


func on_back() -> bool:
	if open_section != null:
		_show_sections(open_group)
		return true
	if open_group != &"":
		_show_groups()
		return true
	return false


func screen_name() -> String:
	return tr(TITLE)


## One column of at most `GROUPS_DP` on the group level, `READING_DP` below it.
func page_room_px() -> Vector2:
	var room: Vector2 = super()
	return Vector2(minf(room.x, UiScale.dp(GROUPS_DP if open_group == &"" else READING_DP)), room.y)


func _apply() -> void:
	super()
	if _list != null:
		_list.reserved_px = _reserved_px()


func _show_groups() -> void:
	open_group = &""
	open_section = null
	var rows: Array[MenuRowButton] = []
	for group: StringName in HelpDef.GROUPS:
		if not help.sections_of(group).is_empty():
			rows.append(_row(tr(GROUP_TITLES[group]), _show_sections.bind(group)))
	_show_list(tr(TITLE), rows, 1)
	set_back_name("")


func _show_sections(group: StringName) -> void:
	open_group = group
	open_section = null
	var rows: Array[MenuRowButton] = []
	for section: HelpSectionDef in help.sections_of(group):
		rows.append(_row(tr(section.title), _show_text.bind(section)))
	_show_list(tr(GROUP_TITLES[group]), rows, 2)
	set_back_name(tr(TITLE))


func _show_text(section: HelpSectionDef) -> void:
	open_section = section
	_clear()
	_text = PagedText.new()
	_text.heading = tr(section.title)
	var blocks: Array[PagedText.Block] = []
	for item: HelpEntryDef in section.entries:
		blocks.append(PagedText.Block.new(tr(item.title), tr(item.body)))
	column.add_child(_text)
	_text.set_blocks(blocks)
	_text.page_changed.connect(_on_pages)
	bind_pager(_text)
	_on_pages(_text.page(), _text.pages())
	set_back_name(tr(GROUP_TITLES[open_group]))


func _show_list(title: String, rows: Array[MenuRowButton], columns: int) -> void:
	_clear()
	_title = Label.new()
	_title.text = title.to_upper()
	_title.theme_type_variation = &"CapsTitle"
	column.add_child(_title)
	_list = PagedList.new()
	_list.max_columns = columns
	var controls: Array[Control] = []
	for index: int in rows.size():
		rows[index].show_as(index + 1, index == 0, true)
		controls.append(rows[index])
	column.add_child(_list)
	_list.set_items(controls)
	_list.min_column_dp = maxf(_list.min_column_dp, _widest_dp(rows))  # Two columns only if whole.
	_list.page_changed.connect(_on_pages)
	bind_pager(_list, _reserved_px())
	_on_pages(_list.page(), _list.pages())


func _row(word: String, action: Callable) -> MenuRowButton:
	var row: MenuRowButton = MenuRowButton.make(word.to_upper(), &"")
	row.pressed.connect(action)
	return row


## The widest row's own minimum width, in dp: a column is never narrower, so no word is cut.
func _widest_dp(rows: Array[MenuRowButton]) -> float:
	var widest: float = 0.0
	for row: MenuRowButton in rows:
		widest = maxf(widest, row.get_minimum_size().x)
	return ceilf(widest / maxf(UiScale.dp(1.0), 0.01))


## A list shows the pager only while it has more than one page; the text always shows it.
func _on_pages(_page: int, pages: int) -> void:
	pager.visible = pages > 1 or open_section != null


## The room under the title, inside the column: what the list may not use.
func _reserved_px() -> float:
	return _title.get_combined_minimum_size().y + UiScale.dp(GAP_DP)


func _clear() -> void:
	_list = null
	_text = null
	for child: Node in column.get_children():
		column.remove_child(child)
		child.queue_free()
