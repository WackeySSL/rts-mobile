class_name RankTrophySection
extends VBoxContainer
## The TROPHIES tab of the Rank screen (ADR 0054 section 8, P673d; a paged grid from plan row NS16,
## ADR 0066 section 6): the earned count ("TROPHIES n / N") over a `PagedList` of every trophy of
## the catalog, one cell each: its `TrophyBadge`, its name with EARNED or the progress ("7/10") at
## the right, and its hint as one line under the name. The name and the hint are `TickerLabel`s:
## a line longer than the cell runs (NS20's rule), and stands still, ending in "…", under Reduced
## effects. The cells are `TrophyBadge.SIZE_DP` tall; the columns come from the measured
## width (at least `CELL_DP` each), the rows per page from the measured height. A trophy gives no
## reward. Cells are read-only (`MOUSE_FILTER_PASS`). The section calls
## `Progression.refresh_trophies()` each time it enters the tree, so a screen coming back refreshes.

const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")
const GAP_DP: float = 12.0
## Between two cells: two rows fit the sideways floor on the plate (12 dp leaves one).
const CELL_GAP_DP: float = 8.0
const CELL_DP: float = 264.0  ## The narrowest a cell may be: the badge, a name and its status.
const MAX_COLUMNS: int = 3
const TEXT_GAP_DP: float = 8.0

## The progression the cells read; set before the section enters the tree.
var progression: ProgressionScript
## The earned count over the grid.
var heading: Label
## The grid of cells.
var list: PagedList


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	heading = Label.new()
	heading.name = &"Heading"
	heading.theme_type_variation = &"MenuEyebrow"
	add_child(heading)
	list = PagedList.new()
	list.name = &"Grid"
	list.row_dp = TrophyBadge.SIZE_DP
	list.gap_dp = CELL_GAP_DP
	list.min_column_dp = CELL_DP
	list.max_columns = MAX_COLUMNS
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(list)


## The progress of a trophy as (done, total), or (0, 0) when it has none to show: a COUNT trophy
## against its counter, a WIN_GRID trophy by the cells won. Lessons and one-match trophies read as
## their hint alone.
static func progress_of(def: TrophyDef, career: CareerStats) -> Vector2i:
	if def.kind == TrophyDef.Kind.COUNT:
		return Vector2i(mini(career.counter(def.counter, def.key), def.count), def.count)
	if def.kind != TrophyDef.Kind.WIN_GRID:
		return Vector2i.ZERO
	var maps: Array[StringName] = def.map_ids.duplicate()
	var levels: Array[StringName] = def.levels.duplicate()
	if maps.is_empty():
		maps.append(&"")  # An empty list means any, which `wins_on` reads from an empty id.
	if levels.is_empty():
		levels.append(&"")
	var won: int = 0
	for map_id: StringName in maps:
		for level: StringName in levels:
			won += 1 if career.wins_on(map_id, level) > 0 else 0
	return Vector2i(won, maps.size() * levels.size())


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and progression != null:
		progression.refresh_trophies()
		_rebuild()


func _rebuild() -> void:
	RankText.register()
	add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	heading.text = tr(RankText.TROPHIES)
	var catalog: TrophyCatalog = progression.trophy_catalog()
	if catalog == null:
		list.set_items([])
		return
	var career: CareerStats = CareerStats.read(progression.career(), 1, _ignore)
	var earned: int = progression.earned_count()
	heading.text = tr(RankText.TROPHIES_COUNT) % [earned, catalog.trophies.size()]
	var cells: Array[Control] = []
	for def: TrophyDef in catalog.trophies:
		cells.append(_cell(def, career))
	list.set_items(cells)


func _ignore(_message: String) -> void:
	pass


func _cell(def: TrophyDef, career: CareerStats) -> HBoxContainer:
	var lit: bool = progression.is_earned(def.id)
	var cell: HBoxContainer = HBoxContainer.new()
	cell.name = String(def.id)
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	var badge: TrophyBadge = TrophyBadge.new()
	badge.glyph = def.glyph
	badge.pips = def.pips
	badge.lit = lit
	cell.add_child(badge)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.mouse_filter = Control.MOUSE_FILTER_PASS
	texts.add_theme_constant_override("separation", 0)
	cell.add_child(texts)
	var top: HBoxContainer = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_theme_constant_override("separation", roundi(UiScale.dp(TEXT_GAP_DP)))
	texts.add_child(top)
	var title: TickerLabel = _ticker(&"Name", tr(def.name), &"Label" if lit else &"MenuNumber")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var status: String = tr(RankText.EARNED) if lit else _progress_words(def, career)
	if status != "":
		top.add_child(_label(&"Status", status, &"MenuTag" if lit else &"MenuFooterHint"))
	texts.add_child(_ticker(&"Hint", tr(def.hint), &"MenuFooterHint"))
	return cell


## "7/10" for a trophy with a count above one; "" otherwise (the hint already says it).
func _progress_words(def: TrophyDef, career: CareerStats) -> String:
	var progress: Vector2i = progress_of(def, career)
	return tr(RankText.PROGRESS) % [progress.x, progress.y] if progress.y > 1 else ""


## One line that runs where it is longer than the cell (a `TickerLabel`, NS20's rule: never cut,
## except under Reduced effects, where it stands still and ends in "…").
func _ticker(ticker_name: StringName, text: String, look: StringName) -> TickerLabel:
	var ticker: TickerLabel = TickerLabel.new()
	ticker.name = ticker_name
	ticker.text = text
	ticker.label_variation = look
	ticker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return ticker


func _label(label_name: StringName, text: String, look: StringName) -> Label:
	var label: Label = Label.new()
	label.name = label_name
	label.text = text
	label.theme_type_variation = look
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	return label
