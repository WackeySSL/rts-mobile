class_name RankScreen
extends MenuScreen
## The commander's Rank screen (ADR 0052 section 3, plan P664; tabs from plan row NS16, ADR 0066
## sections 5 and 6), opened by MORE's RANK row: the title COMMANDER over a `MenuTabs` row of three
## tabs, one pane each, so the screen never scrolls:
## - RANK: every rank on one ladder with the XP bar on the stretch to the next (`RankLadder`, row
##   273) over "HOW YOU EARN XP" (`EarnXpBox`);
## - TROPHIES: the earned count and every trophy as a cell of a paged grid (`RankTrophySection`);
## - RECORD: the wins grid and the stat lines, side by side where the width holds both, else paged
##   (`RankProgressSection`).
## The back link (P672a: the web has no back event) shares the tabs' row where both fit (P897,
## `share_top_row`), else it stands in the top bar; the footer bar shows the pager on a tab whose
## body needs more than one page. It hosts no banner.
## Open it with `stack.push(RankScreen.new())`; `progression` and `catalog` are for tests.

const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")
const TIGHT_GAP_DP: float = 4.0  ## The least between the ladder and the box under it.
const TAB_RANK: int = 0
const TAB_TROPHIES: int = 1
const TAB_RECORD: int = 2

## Tests inject these before the screen is pushed; null means the autoload and the data file.
var progression: ProgressionScript = null
var catalog: MapCatalog = null

## The tab row and its panes (RANK, TROPHIES, RECORD, in the tabs' order).
var tabs: MenuTabs
var panes: Array[VBoxContainer] = []
## The dark plates behind the TROPHIES and RECORD bodies, by tab (the hints read over the picture).
var plates: Dictionary[int, PanelContainer] = {}
var trophies: RankTrophySection
var record: RankProgressSection
var ladder: RankLadder
var earn: EarnXpBox

var _title: Label
var _progression: ProgressionScript


func _ready() -> void:
	top_left = true  # The title and the tabs stand at the top left, as a `MenuLevel`'s do.
	super()
	MainMenuText.register()
	MapSelectText.register()
	RankText.register()
	_progression = progression if progression != null else (Progression as ProgressionScript)
	_title = _label(tr(MainMenuText.CARD), &"CapsTitle", column)
	tabs = MenuTabs.new()
	tabs.name = &"Tabs"
	column.add_child(tabs)
	var words: PackedStringArray = [
		tr(RankText.TAB_RANK), tr(RankText.TAB_TROPHIES), tr(RankText.TAB_RECORD)
	]
	tabs.set_tabs(words)  # No tab art yet (art-director): each tab is its word, as Settings'.
	share_top_row(tabs)  # P897: the back link stands left of the tabs where both fit.
	for word: String in words:
		var pane: VBoxContainer = VBoxContainer.new()
		pane.name = StringName("Pane" + word.validate_node_name())
		pane.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
		column.add_child(pane)
		panes.append(pane)
	ladder = RankLadder.new()
	panes[TAB_RANK].add_child(ladder)
	earn = EarnXpBox.new()
	panes[TAB_RANK].add_child(earn)
	trophies = RankTrophySection.new()
	trophies.progression = _progression
	_plate(TAB_TROPHIES).add_child(trophies)
	record = RankProgressSection.new()
	_plate(TAB_RECORD).add_child(record)
	for view: PagedView in [trophies.list, record]:
		view.page_changed.connect(_on_page_changed.bind(view))
	use_footer()
	tabs.tab_changed.connect(_show_tab)
	scroll.resized.connect(_fit_rank)
	_progression.xp_changed.connect(_refresh)
	_refresh()
	_show_tab(TAB_RANK)
	_apply()  # The tabs exist now: the column takes the safe width.


## The name the back link of a screen over this one shows.
func screen_name() -> String:
	return tr(MainMenuText.RANK_ITEM)


## The paged body of tab `index`: the trophy grid, the record, or null (RANK needs no pager).
func paged_view(index: int) -> PagedView:
	match index:
		TAB_TROPHIES:
			return trophies.list
		TAB_RECORD:
			return record
	return null


## The room a paged body may fill: the screen's, less its plate's margins and border.
func page_room_px() -> Vector2:
	var room: Vector2 = super()
	var plate: PanelContainer = plates.get(tabs.selected) if tabs != null else null
	if plate != null:
		room.x = maxf(room.x - _plate_edges(plate).x, 0.0)
	return room


## The column takes the whole safe width (the tabs and a two-column grid measure it).
func _apply() -> void:
	super()
	if column == null or tabs == null:
		return
	column.custom_minimum_size.x = column_room_px()
	var view: PagedView = paged_view(tabs.selected)
	if view != null:
		view.reserved_px = _reserved_px(tabs.selected)
	_fit_rank()


## The RANK tab in the room: the box takes its height, the ladder closes up in what is left.
func _fit_rank() -> void:
	if earn == null:
		return
	var width: float = column_room_px()
	# The pane's room under the tabs, less the box.
	var room: float = page_room_px().y - _reserved_px(TAB_RANK)
	room -= earn.fit(width)
	var gap: float = UiScale.dp(GAP_DP)
	ladder.fit(width, room - gap)
	gap = clampf(room - ladder.custom_minimum_size.y, UiScale.dp(TIGHT_GAP_DP), gap)
	panes[TAB_RANK].add_theme_constant_override("separation", floori(gap))


## Shows the pane of tab `index`; a paged tab takes the pager, shown while it has 2 pages or more.
func _show_tab(index: int) -> void:
	for at: int in panes.size():
		panes[at].visible = at == index
	var view: PagedView = paged_view(index)
	if view == null:
		pager.visible = false
		return
	bind_pager(view, _reserved_px(index))
	pager.visible = int(view.call(&"pages")) > 1


func _on_page_changed(page: int, pages: int, view: PagedView) -> void:
	if view == paged_view(tabs.selected):
		show_page(page, pages)
		pager.visible = pages > 1


## The height above a tab's paged body inside the room: the title, the tabs and, on TROPHIES, the
## earned count, each with the column's separation under it.
func _reserved_px(index: int) -> float:
	var sep: float = float(column.get_theme_constant(&"separation"))
	var high: float = _title.get_combined_minimum_size().y + sep
	high += column_px(tabs)  # With the back link beside the tabs where it fits (P897).
	if plates.has(index):
		high += _plate_edges(plates[index]).y
	if index == TAB_TROPHIES:
		high += trophies.heading.get_combined_minimum_size().y
		high += float(trophies.get_theme_constant(&"separation"))
	return high


## A dark `MenuSectionPlate` in the pane of tab `index`, as tall as its content, for the body.
func _plate(index: int) -> PanelContainer:
	var plate: PanelContainer = PanelContainer.new()
	plate.name = &"Plate"
	plate.theme_type_variation = &"MenuSectionPlate"
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	plate.mouse_filter = Control.MOUSE_FILTER_PASS
	panes[index].add_child(plate)
	plates[index] = plate
	return plate


## The plate's margins and border on both sides, px (x: left and right, y: top and bottom).
static func _plate_edges(plate: PanelContainer) -> Vector2:
	return plate.get_theme_stylebox(&"panel").get_minimum_size()


func _label(text: String, variation: StringName, into: Container) -> Label:
	var label: Label = Label.new()
	label.text = text
	if variation != &"":
		label.theme_type_variation = variation
	into.add_child(label)
	return label


func _refresh() -> void:
	ladder.show_progress(_progression, _maps())
	earn.show_def(_progression.tuning)
	_fit_rank()
	record.refresh(_progression, _maps(), TutorialDirector.lessons_done())


func _maps() -> MapCatalog:
	return catalog if catalog != null else load(MapCatalog.DEFAULT_PATH) as MapCatalog
