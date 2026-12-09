class_name LicencesScreen
extends MenuScreen
## The CREDITS & LICENCES level (plan P529, ADR 0043 section 7, ADR 0066, plan row NS18). Two tabs
## (`MenuTabs`): CREDITS holds the entries flagged `credit` (the game's art and audio, the CC BY
## lines, the AI notes), LICENCES the rest. Each tab is a `PagedList` of entry buttons, in one or
## two columns by the measured room; the footer pager shows only above one page. An entry opens its
## text: the title top left, the text in an outlined box, and the back link naming the tab it came
## from. A credits entry is a text screen like a licence's (its text may be long).
## The text is the one scroll of any menu (Michael's exception 5b): a `TouchScroll` (one finger
## drags it) with its vertical bar always shown and `BAR_DP` wide. The title, the link and the
## footer stay outside it and fit. A text is shown whole, its hard line breaks inside paragraphs
## joined for the phone (`LicenceReflow`, display only), in chunks of labels. No banner.
## Open it with `stack.push(LicencesScreen.new())`; it reads the build's rows itself unless
## `catalog` is set first.

const HEADING_VARIATION: StringName = &"CapsTitle"
const BOX_VARIATION: StringName = &"LicenceBox"
const BAR_VARIATION: StringName = &"LicenceBar"
const TITLE: String = "LICENCES"
const TAB_WORDS: PackedStringArray = ["CREDITS", "LICENCES"]
const CHUNK_CHARS: int = 2000
const BAR_DP: float = 10.0  ## The text's scroll bar: at least the guard's 8 dp.
const BAR_AIR_DP: float = 8.0  ## Clear space between the text and its bar.
## The grabber never shrinks below this, however long the text: theme.tres gives the `LicenceBar`
## grabber 80 base px of margin (40 dp on the 640 x 360 dp floor).
const GRAB_MIN_DP: float = 40.0
const READING_DP: float = 640.0  ## The widest the lists and the text get.

var catalog: LicenceCatalog
## The entry on show, or null while a list shows.
var open_entry: LicenceEntry = null
## The text's scroll while an entry shows (the one allowed scroll), else null.
var text_scroll: TouchScroll = null
var tabs: MenuTabs
## The tab on show: 0 CREDITS, 1 LICENCES.
var tab: int = 0

var _by_tab: Array[Array] = [[], []]  # Array of Array[LicenceEntry]
var _title: Label
var _text_title: Label
var _header: BoxContainer
var _list: PagedList
var _box: PanelContainer
var _head_px: float = 0.0  # What the title (and the tabs) take above the body, with its gap.
var _open_index: int = 0  # The open entry's place in its tab, so Back returns to its page.


func _ready() -> void:
	top_left = true
	super()
	if catalog == null:
		catalog = LicenceCatalog.from_build()
	for entry: LicenceEntry in catalog.build():
		_by_tab[0 if entry.credit else 1].append(entry)
	scroll.resized.connect(_fit_text)
	use_footer()
	_build_header()
	_show_list()


func screen_name() -> String:
	return tr(TITLE)


## Back from a text goes to the tab it came from; from a list it pops the stack.
func on_back() -> bool:
	if open_entry == null:
		return false
	_show_list(_open_index)  # The tab it came from, on the page that holds the entry.
	return true


## The entries of tab `index`, in order.
func entries_of(index: int) -> Array[LicenceEntry]:
	var out: Array[LicenceEntry] = []
	for entry: Variant in _by_tab[index]:
		out.append(entry as LicenceEntry)
	return out


## The body's room: the reading width and the height under the title and tabs.
func page_room_px() -> Vector2:
	var gap: float = float(roundi(UiScale.dp(GAP_DP)))
	var high: float = floorf(scroll.size.y - 2.0 * gap - _head_px)
	return Vector2(minf(column_room_px(), UiScale.dp(READING_DP)), maxf(high, 0.0))


func _apply() -> void:
	super()
	if column == null or not is_inside_tree():
		return
	column.custom_minimum_size.x = minf(column_room_px(), UiScale.dp(READING_DP))
	_place_header()
	_fit_columns()
	_fit_text()


func _build_header() -> void:
	_title = _heading(tr(TITLE))
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_header = BoxContainer.new()
	_header.name = &"Header"
	_header.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	_header.add_child(_title)
	tabs = MenuTabs.new()
	tabs.name = &"Tabs"
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(tabs)
	column.add_child(_header)
	var words: PackedStringArray = []
	for word: String in TAB_WORDS:  # Word-only tabs: no icon art exists yet (NS8).
		words.append(tr(word))
	tabs.set_tabs(words)
	tabs.tab_changed.connect(_on_tab)


func _on_tab(index: int) -> void:
	tab = index
	_show_list()


## The open tab's entries on a `PagedList`; `first` is the entry whose page to open.
func _show_list(first: int = 0) -> void:
	open_entry = null
	text_scroll = null
	_clear_body()
	_header.visible = true
	tabs.select(tab, false)
	_list = PagedList.new()
	_list.max_columns = 2
	var rows: Array[Control] = []
	var shown: Array[LicenceEntry] = entries_of(tab)
	for index: int in shown.size():
		rows.append(_row(shown[index], index))
	column.add_child(_list)
	_list.set_items(rows)  # The rows are in the tree now: they measure with the scaled theme.
	_fit_columns()
	_list.page_changed.connect(_on_pages)
	_place_header()
	bind_pager(_list)
	if first > 0:
		_list.go(_list.page_of(first))
	_on_pages(_list.page(), _list.pages())
	set_back_name("")
	column.custom_minimum_size.x = minf(column_room_px(), UiScale.dp(READING_DP))


## Two columns only where the widest row fits whole: no column is narrower than its own minimum
## width (read in dp, in the tree, with the scaled theme), so no title is cut or meets a neighbour.
func _fit_columns() -> void:
	if not is_instance_valid(_list) or not _list.is_inside_tree():
		return
	var widest: float = 0.0
	for row: Control in _list.get_children():
		widest = maxf(widest, row.get_minimum_size().x)
	var needed: float = ceilf(widest / maxf(UiScale.dp(1.0), 0.01))
	_list.set_min_column_dp(maxf(PagedList.DEFAULT_MIN_COLUMN_DP, needed))


func _show_text(entry: LicenceEntry, index: int) -> void:
	open_entry = entry
	_open_index = index
	_clear_body()
	_header.visible = false
	set_back_name(tr(TAB_WORDS[tab]))
	pager.visible = false
	_text_title = _heading(entry.title)
	_text_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # A long name wraps, never cut.
	_text_title.size_flags_horizontal = Control.SIZE_FILL
	column.add_child(_text_title)
	_box = PanelContainer.new()
	_box.name = &"TextBox"
	_box.theme_type_variation = BOX_VARIATION
	column.add_child(_box)
	text_scroll = TouchScroll.new()
	text_scroll.name = &"Text"
	text_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	text_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_box.add_child(text_scroll)
	var bar: VScrollBar = text_scroll.get_v_scroll_bar()
	bar.theme_type_variation = BAR_VARIATION
	bar.custom_minimum_size.x = UiScale.dp(BAR_DP)
	var air: MarginContainer = MarginContainer.new()
	air.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	air.add_theme_constant_override("margin_right", roundi(UiScale.dp(BAR_AIR_DP)))
	text_scroll.add_child(air)
	var body: VBoxContainer = VBoxContainer.new()
	body.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	air.add_child(body)
	var shown: String = LicenceReflow.for_display(entry.text) if entry.reflow else entry.text
	for chunk: String in _chunks(shown):
		body.add_child(_label(chunk))
	_fit_text()


## A list shows the pager only while it has more than one page.
func _on_pages(_page: int, pages: int) -> void:
	pager.visible = pages > 1 and open_entry == null


## The title and the tabs side by side where the measured room holds both, else one over the other.
func _place_header() -> void:
	if not is_instance_valid(_header) or not is_instance_valid(tabs):
		return
	var room: float = minf(column_room_px(), UiScale.dp(READING_DP))
	var gap: float = float(roundi(UiScale.dp(GAP_DP)))
	var title_px: Vector2 = _title.get_combined_minimum_size()
	tabs.room_px = room
	tabs.select(tabs.selected, false)  # Refit at the full room to measure the words.
	var side: bool = title_px.x + gap + tabs.get_combined_minimum_size().x <= room
	_header.vertical = not side
	tabs.room_px = room - title_px.x - gap if side else room
	tabs.select(tabs.selected, false)
	var tab_px: float = UiScale.dp(MenuTabs.TAB_DP)
	_head_px = (maxf(title_px.y, tab_px) if side else title_px.y + gap + tab_px) + gap


## The box under the title takes the rest of the room: its text scrolls inside it.
func _fit_text() -> void:
	if open_entry == null or not is_instance_valid(_box):
		return
	var width: float = minf(column_room_px(), UiScale.dp(READING_DP))
	var high: float = _wrapped_px(_text_title, width)
	_text_title.custom_minimum_size = Vector2(width, high)
	_head_px = high + float(roundi(UiScale.dp(GAP_DP)))
	_box.custom_minimum_size = page_room_px()


## The height of `label`'s text wrapped as the label wraps it at `width` (it is measured, because a
## wrapping label learns its height only after it has been laid out).
func _wrapped_px(label: Label, width: float) -> float:
	var font: Font = label.get_theme_font(&"font")
	var size: int = label.get_theme_font_size(&"font_size")
	var flags: int = (
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	)
	var wrapped: Vector2 = font.get_multiline_string_size(
		label.text, HORIZONTAL_ALIGNMENT_LEFT, width, size, -1, flags
	)
	var lines: int = maxi(roundi(wrapped.y / maxf(font.get_height(size), 1.0)), 1)
	return wrapped.y + float(lines - 1) * float(label.get_theme_constant(&"line_spacing"))


func _row(entry: LicenceEntry, index: int) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"MenuItem"
	button.text = entry.title.to_upper()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = BUTTON_DP
	button.add_child(floor_dp)
	button.pressed.connect(_show_text.bind(entry, index))
	return button


## Paragraphs (split at blank lines) joined up to about CHUNK_CHARS, a longer one on its own.
func _chunks(text: String) -> PackedStringArray:
	var chunks: PackedStringArray = []
	var current: String = ""
	for paragraph: String in text.replace("\r\n", "\n").split("\n\n"):
		if not current.is_empty() and current.length() + 2 + paragraph.length() > CHUNK_CHARS:
			chunks.append(current)
			current = ""
		current = paragraph if current.is_empty() else current + "\n\n" + paragraph
	if not current.is_empty():
		chunks.append(current)
	return chunks


## Frees the list or the text, keeping the title and the tabs.
func _clear_body() -> void:
	for child: Node in column.get_children():
		if child != _header:
			column.remove_child(child)
			child.queue_free()
	_list = null
	_box = null
	_text_title = null


func _heading(text: String) -> Label:
	var label: Label = _label(text.to_upper())
	label.theme_type_variation = HEADING_VARIATION
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return label


func _label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label
