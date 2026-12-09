class_name MissionsScreen
extends MenuScreen
## The Missions screen (ADR 0056 section 14, plan rows P708 and NS14, ADR 0066): the title MISSIONS
## and two side tabs (IRONWARD, FACET), each at least 48 dp with the side's mark, its word and its
## progress ("2/6"), the open one marked by its fill and pressed state as well as its word, so never
## colour alone. Where the measured width holds the title and both tabs (`HEAD_DP`) they share one
## row and each tab reads on one line; else the tabs stand under the title, two lines each. It
## opens on the side played last (`MissionBook.last_side`) and saves the side a tab picks. Under
## them: the chapter's title on one line (the hook is the briefing's, NS15), then one row per
## mission, `ROW_DP` tall, the whole row the button, on a `PagedList` filled down each column (the
## mockup: done and next on the left, locked on the right): two columns where the width holds two
## of `ROW_MIN_DP`, one otherwise, and the footer pager when a chapter outgrows a page. Each row
## shows its number, its title, a word (NEXT or DONE, or why it is locked: "Win mission 2 first")
## and, at the right end, the stars for a won row (an empty one differs in fill and outline, not
## only tint), "PLAY ›" for the NEXT row, or the lock glyph. A tap on a locked row starts nothing.
## A tap on an open row opens its briefing (`open_mission`, P709), whose START starts the mission.
## No ad method is called and no banner is hosted. No Command, no sim.

const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")
const LOCK_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_lock.svg")
const STAR_PATH: String = "res://assets/art/svg/icons/glyph_star.svg"
const EMBLEMS: Dictionary[StringName, Texture2D] = {
	&"fossil": preload("res://assets/art/svg/icons/emblem_fossil.svg"),
	&"renew": preload("res://assets/art/svg/icons/emblem_renew.svg"),
}
const SIDE_WORDS: Dictionary[StringName, StringName] = {
	&"fossil": MainMenuText.SIDE_FOSSIL,
	&"renew": MainMenuText.SIDE_RENEW,
}
const TITLE: String = "MISSIONS"
const NEXT_WORD: String = "NEXT"
const DONE_WORD: String = "DONE"
const PLAY_TAG: String = "PLAY ›"
const LOCKED_NOTE: String = "Win mission %d first"
const COUNT: String = "%d/%d"
const TAB_DP: Vector2 = Vector2(0.0, 48.0)
const ROW_DP: Vector2 = Vector2(0.0, 56.0)
const ROW_GAP_DP: float = 8.0
const ROW_MIN_DP: float = 264.0  ## The narrowest a column of rows may be.
## The title and both tabs on one row from this measured width (title about 130, tabs 2 x 200).
const HEAD_DP: float = 542.0
const HEAD_GAP_DP: float = 4.0  ## Upright, between the title and the tabs.
const EMBLEM_DP: float = 24.0
const GLYPH_DP: float = 18.0
const NUMBER_DP: float = 28.0
const TOKENS: StringName = &"HudTokens"

## Tests inject these two before the screen is pushed; null means the autoloads.
var progression: ProgressionScript = null
var flow: Node = null

var _progression: ProgressionScript
var _side: StringName = &""
var _tabs: Dictionary[StringName, Button] = {}
var _head: BoxContainer
var _chapter_title: Label
var _list: PagedList
var _buttons: Dictionary[StringName, Button] = {}
var _wide: bool = false


func _ready() -> void:
	top_left = true  # The title and the tabs stand at the top left, as a `MenuLevel`'s do.
	super()
	MainMenuText.register()
	MissionText.register()
	_progression = progression if progression != null else (Progression as ProgressionScript)
	_head = BoxContainer.new()
	_head.name = &"Head"
	_head.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	column.add_child(_head)
	_label(_head, tr(TITLE), &"CapsTitle", false).name = &"Title"
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.name = &"Tabs"
	tabs.set_meta(&"menu_tabs", true)  # A tab bar: the fit guard walks both chapters.
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	_head.add_child(tabs)
	for side: StringName in MissionDef.SIDES:
		var tab: Button = Button.new()
		tab.name = String(side)
		tab.toggle_mode = true
		tab.icon = EMBLEMS[side]
		tab.expand_icon = false
		tab.add_theme_constant_override("icon_max_width", roundi(UiScale.dp(EMBLEM_DP)))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var floor_dp: DpMinSize = DpMinSize.new()
		floor_dp.min_dp = TAB_DP
		tab.add_child(floor_dp)
		tab.pressed.connect(pick_side.bind(side))
		tabs.add_child(tab)
		_tabs[side] = tab
	_chapter_title = _label(column, "", &"MenuStepTitle", false)
	_chapter_title.clip_text = true  # One line: a long title ends in an ellipsis.
	_chapter_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_list = PagedList.new()
	_list.name = &"Rows"
	_list.row_dp = ROW_DP.y
	_list.gap_dp = ROW_GAP_DP
	_list.min_column_dp = ROW_MIN_DP
	_list.max_columns = 2
	_list.column_major = true  # The mockup: done and next down the left, locked on the right.
	column.add_child(_list)
	use_footer()
	var saved: StringName = _progression.missions.last_side()
	_side = saved if MissionDef.SIDES.has(saved) else MissionDef.SIDES[0]
	_apply()
	bind_pager(_list, _reserved_px())
	_list.page_changed.connect(_on_page_changed)
	for part: Control in [_head, _chapter_title]:
		part.minimum_size_changed.connect(_on_head_changed)  # Text and turns settle a frame late.
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and _list != null:
		refresh()  # Back from a mission: stars and locks may have changed.


## The column takes the safe width; the title and the tabs share a row where it holds them.
func _apply() -> void:
	super()
	if _head == null:
		return
	var room: float = column_room_px()
	column.custom_minimum_size.x = room
	var wide: bool = room >= UiScale.dp(HEAD_DP)
	_head.vertical = not wide
	# Upright the tabs stand close under the title, so a chapter of six fits one page on the cut
	# upright floor (NS14); sideways the title and the tabs keep the column's gap.
	_head.add_theme_constant_override(
		"separation", roundi(UiScale.dp(GAP_DP if wide else HEAD_GAP_DP))
	)
	_wide = wide
	_tab_words()  # One line or two: the head's height follows, so before it is measured.
	_list.reserved_px = _reserved_px()


## The height over the rows inside the room: the head and the chapter title, each with the
## column's separation under it.
func _reserved_px() -> float:
	var sep: float = float(column.get_theme_constant(&"separation"))
	return (
		_head.get_combined_minimum_size().y
		+ _chapter_title.get_combined_minimum_size().y
		+ 2.0 * sep
	)


## The head or the chapter title changed height: the rows' room follows (the list replans).
func _on_head_changed() -> void:
	_list.reserved_px = _reserved_px()


func _on_page_changed(_page: int, pages: int) -> void:
	pager.visible = pages > 1


## The side whose chapter shows.
func side() -> StringName:
	return _side


## Shows `side`'s chapter and saves it as the side to open on next time.
func pick_side(picked: StringName) -> void:
	if not MissionDef.SIDES.has(picked):
		return
	if picked != _side:
		_side = picked
		_progression.missions.set_last_side(picked)
	refresh()


## The row of mission `id`, or null when it is not shown.
func row(id: StringName) -> Button:
	return _buttons.get(id) as Button


## The tabs' words and the rows of the shown chapter, built again.
func refresh() -> void:
	var book: MissionBook = _progression.missions
	_tab_words()
	for tab_side: StringName in _tabs:
		var tab: Button = _tabs[tab_side]
		tab.set_pressed_no_signal(tab_side == _side)
		tab.theme_type_variation = &"MenuTabOn" if tab_side == _side else &"MenuTab"
	_buttons.clear()
	var shown: MissionChapterDef = _chapter(_side)
	var number: int = shown.number if shown != null else 0
	_chapter_title.text = tr(MissionText.chapter_key(number, "title")).to_upper()
	var cards: Array[Control] = []
	if shown != null:
		var next: StringName = next_mission_id(shown, book)
		for def: MissionDef in shown.missions:
			cards.append(_row_card(def, book, def.id == next))
	_list.set_items(cards)


## The tabs' words: the side and its progress ("IRONWARD  2/6"), on one line where the head is one
## row, else on two, so the word never loses its progress to an ellipsis on a narrow phone.
func _tab_words() -> void:
	var book: MissionBook = _progression.missions
	for tab_side: StringName in _tabs:
		var chapter: MissionChapterDef = _chapter(tab_side)
		var count: int = chapter.missions.size() if chapter != null else 0
		var won: int = 0
		if chapter != null:
			for def: MissionDef in chapter.missions:
				won += 1 if book.is_won(def.id) else 0
		var parts: Array[String] = [tr(SIDE_WORDS[tab_side]), tr(COUNT) % [won, count]]
		_tabs[tab_side].text = ("  " if _wide else "\n").join(parts)


## The first open, unwon mission of `chapter`, or &"" when every open one is won.
static func next_mission_id(chapter: MissionChapterDef, book: MissionBook) -> StringName:
	for def: MissionDef in chapter.missions:
		if book.is_unlocked(def.id) and not book.is_won(def.id):
			return def.id
	return &""


func screen_name() -> String:
	return tr(TITLE)


## Opens the briefing of mission `def` when it is open (P709; its START starts the mission); a
## locked one opens nothing (its row explains why), and nor does a tap while one is on top.
func open_mission(def: MissionDef) -> void:
	var stack: MenuStack = get_parent() as MenuStack
	if not _progression.missions.is_unlocked(def.id) or stack == null or stack.current() != self:
		return
	var briefing: MissionBriefing = MissionBriefing.new()
	briefing.def = def
	briefing.flow = flow
	briefing.progression = progression
	stack.push(briefing)


func _chapter(chapter_side: StringName) -> MissionChapterDef:
	var catalog: MissionCatalog = _progression.missions.catalog
	return catalog.chapter_for_side(chapter_side) if catalog != null else null


## One row, `ROW_DP` tall (the list sizes it): a card (`MissionRow`, `MissionRowOn` for NEXT,
## `MissionRowLocked`: the map cards with 6 dp margins above and below, the mockup's 12 at the
## sides) holding the row's words and glyphs, which
## take no touch, under a flat button over the whole row, which takes it. The row is in the list
## before it is filled, so the stars read their tints from the theme.
func _row_card(def: MissionDef, book: MissionBook, is_next: bool) -> Control:
	var won: bool = book.is_won(def.id)
	var open: bool = book.is_unlocked(def.id)
	var root: Control = Control.new()
	root.name = String(def.id)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(root)
	var card: PanelContainer = PanelContainer.new()
	card.name = &"Card"
	card.theme_type_variation = (
		&"MissionRowOn" if is_next else (&"MissionRow" if open else &"MissionRowLocked")
	)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content: HBoxContainer = HBoxContainer.new()
	content.name = &"Content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	card.add_child(content)
	var button: Button = Button.new()
	button.name = &"Button"
	button.flat = true
	button.theme_type_variation = &"CapsButton"
	button.disabled = not open
	button.pressed.connect(open_mission.bind(def))
	root.add_child(button)  # Last: over the card, so the whole row takes the touch.
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_buttons[def.id] = button
	var number: Label = _label(
		content, "%02d" % def.place, &"MenuNumberOn" if is_next else &"MenuNumber", false
	)
	number.name = &"Number"
	number.custom_minimum_size.x = UiScale.dp(NUMBER_DP)  # Every title starts at the same x.
	var words: VBoxContainer = VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(words)
	var title_look: StringName = &"MenuOptionName" if open else &"MenuOptionNameLocked"
	_one_line(_label(words, tr(def.text_key("title")).to_upper(), title_look, false), &"Title")
	var state: String = tr(NEXT_WORD) if is_next else (tr(DONE_WORD) if won else "")
	if not open:
		state = tr(LOCKED_NOTE) % (def.place - 1)  # The lock glyph says locked; this says why.
	_one_line(_label(words, state, &"MenuLockNote", false), &"State")
	var end: HBoxContainer = HBoxContainer.new()
	end.name = &"End"
	end.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(end)
	if won:
		var stars: int = book.stars(def.id)
		var star_art: Texture2D = (
			load(STAR_PATH) as Texture2D if ResourceLoader.exists(STAR_PATH) else null
		)
		for index: int in MissionDef.MAX_STARS:
			var star: TextureRect = _glyph(end, star_art)
			star.modulate = star.get_theme_color(
				&"money" if index < stars else &"text_mute", TOKENS
			)
	elif is_next:
		_label(end, tr(PLAY_TAG), &"MenuTag", false).name = &"Play"
	elif not open:
		_glyph(end, LOCK_ART).name = &"Lock"
	return root


## A row's words keep one line in 56 dp: a long one ends in an ellipsis.
static func _one_line(label: Label, label_name: StringName) -> void:
	label.name = label_name
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _glyph(parent: Control, art: Texture2D) -> TextureRect:
	var glyph: TextureRect = TextureRect.new()
	glyph.texture = art
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.custom_minimum_size = Vector2.ONE * UiScale.dp(GLYPH_DP)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(glyph)
	return glyph


## A label that takes no touch; `wrap` labels break by word (titles, notes), the others keep one
## line (numbers, counts, tags) so a narrow row never stacks them a letter per line.
func _label(parent: Control, text: String, look: StringName, wrap: bool = true) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = look
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label
