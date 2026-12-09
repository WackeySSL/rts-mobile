class_name RankProgressSection
extends PagedView
## The RECORD tab of the Rank screen (ADR 0054 section 8, plan P673e; paged from plan row NS16, ADR
## 0066 section 6): two blocks, the wins grid (one row per map, one cell per level, a lock and the
## opening rank on a map or level not yet open) and the stat lines (lessons done, matches played,
## wins, time played and fastest win). From the measured room: side by side where the width holds
## two of `SECTION_DP` and both fit the height, else stacked where both fit, else one block a page.
## Every number is `Progression.career()` and the catalogs; nothing here is counted. Read-only:
## the controls are `MOUSE_FILTER_PASS`. The look is the theme's (`RankCell`, `RankCellOn` and
## `RankCellLocked`, the map cards with 4 dp margins; `MenuEyebrow`, `MenuTag`). Nothing runs per
## frame: the plan is made on a room, content or page change.

enum Plan { BESIDE, STACKED, PAGED }

const LOCK_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_lock.svg")
const LOCK_DP: float = 16.0
## Every level column is this wide (and the head over it), so the rows line up; the map name
## takes the rest of the line.
const CELL_DP: float = 80.0
const GAP_DP: float = 6.0
## Between a map's title and its cells (and the level heads): at the upright floor a title gets
## what three cells leave, and 6 dp gaps left it 33 dp, under "Curlew" (36 dp): a cut word.
const GRID_GAP_DP: float = 4.0
const CELL_INNER_DP: float = 4.0  ## The gap between a cell's lock and its words (`RankCell`).
const SECONDS_PER_HOUR: int = 3600
const SECONDS_PER_MINUTE: int = 60
## The narrowest a block may be beside the other: the wins grid's columns and the stat lines.
const SECTION_DP: float = 340.0
const BLOCK_GAP_DP: float = 12.0

## The wins grid and the stat lines.
var grid_block: VBoxContainer
var stats_block: VBoxContainer

var _progression: Node
var _maps: MapCatalog
var _lessons: PackedStringArray = PackedStringArray()
var _room: Vector2 = Vector2.ZERO
var _plan: Plan = Plan.STACKED
var _page: int = 0
var _replan_queued: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	grid_block = _block(&"Wins")
	stats_block = _block(&"Stats")
	for block: VBoxContainer in [grid_block, stats_block]:
		block.minimum_size_changed.connect(_queue_replan)  # Wrapped lines settle after a layout.


## Draws the section again from `progression` (its career and unlocks), `maps` and the lesson ids
## in `tutorial.done`.
func refresh(progression: Node, maps: MapCatalog, lessons: PackedStringArray) -> void:
	RankText.register()
	_progression = progression
	_maps = maps
	_lessons = lessons
	for block: VBoxContainer in [grid_block, stats_block]:
		for child: Node in block.get_children():
			block.remove_child(child)
			child.queue_free()
		block.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	var career: Dictionary = progression.call("career") as Dictionary
	grid_block.add_child(_wrapped_eyebrow(RankText.WINS_GRID))
	_add_grid(career)
	_add_stat(RankText.LESSONS, _lessons_text())
	_add_stat(RankText.MATCHES, str(int(career.get("finished", 0))))
	_add_stat(RankText.WINS, str(int(career.get("wins", 0))))
	_add_stat(RankText.TIME_PLAYED, time_text(int(career.get("play_ticks", 0))))
	_add_stat(RankText.FASTEST_WIN, fastest_text(int(career.get("best_win_ticks", 0))))
	_replan()


## The room the record may use, in px (`MenuScreen.bind_pager` feeds it).
func set_room(room: Vector2) -> void:
	if room.is_equal_approx(_room):
		return
	_room = room
	_replan()


## Turns by `step` pages, held at the first and the last.
func go(step: int) -> void:
	var target: int = clampi(_page + step, 0, pages() - 1)
	if target != _page:
		_page = target
		_replan()


func page() -> int:
	return _page


func pages() -> int:
	return 2 if _plan == Plan.PAGED else 1


func plan() -> Plan:
	return _plan


## "H h MM min" from an hour on, else "M min SS s".
static func time_text(ticks: int) -> String:
	RankText.register()
	var seconds: int = maxi(ticks, 0) / Sim.TICK_RATE
	if seconds >= SECONDS_PER_HOUR:
		var hours: int = seconds / SECONDS_PER_HOUR
		var minutes: int = seconds % SECONDS_PER_HOUR / SECONDS_PER_MINUTE
		return TranslationServer.translate(RankText.TIME_LONG) % [hours, minutes]
	var short: Array[int] = [seconds / SECONDS_PER_MINUTE, seconds % SECONDS_PER_MINUTE]
	return TranslationServer.translate(RankText.TIME_SHORT) % short


## "M:SS", or "None yet" while there is no win.
static func fastest_text(ticks: int) -> String:
	if ticks <= 0:
		return TranslationServer.translate(RankText.NO_WIN)
	RankText.register()
	var seconds: int = ticks / Sim.TICK_RATE
	var clock: Array[int] = [seconds / SECONDS_PER_MINUTE, seconds % SECONDS_PER_MINUTE]
	return TranslationServer.translate(RankText.FASTEST) % clock


## The rank a cell of `map_id` at `level` opens at, or 0 when it is open.
func cell_lock_rank(map_id: StringName, level: StringName) -> int:
	var rank: int = 0
	for row: Array in [[&"map", map_id], [&"level", level]]:
		var kind: StringName = row[0] as StringName
		var id: StringName = row[1] as StringName
		if not bool(_progression.call("is_unlocked", kind, id)):
			rank = maxi(rank, int(_progression.call("unlock_rank", kind, id)))
	return rank


func _lessons_text() -> String:
	var count: int = 0
	for id: StringName in TutorialStart.ORDER:
		count += 1 if _lessons.has(String(id)) else 0
	return tr(RankText.OF) % [count, TutorialStart.ORDER.size()]


func _add_grid(career: Dictionary) -> void:
	var wins: Dictionary = career.get("wins_grid", {}) as Dictionary
	var heads: Array[Control] = []
	var cells: Array[Control] = []
	var head: HBoxContainer = _row(grid_block)
	var corner: Control = Control.new()  # Over the map names: nothing, they need no head.
	corner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	corner.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(corner)
	for level: StringName in MapSelect.LEVELS:
		var word: Label = _eyebrow(MapSelect.LEVEL_TEXT[level])
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		word.custom_minimum_size.x = UiScale.dp(CELL_DP)
		head.add_child(word)
		heads.append(word)
	for map_id: StringName in _maps.map_ids():
		var line: HBoxContainer = _row(grid_block)
		line.name = StringName("Map_" + String(map_id))
		var title: Label = Label.new()
		title.text = _maps.title(map_id)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD  # Whole words: a name is never cut.
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(title)
		var row: Dictionary = wins.get(String(map_id), {}) as Dictionary
		for level: StringName in MapSelect.LEVELS:
			var cell: PanelContainer = _cell(map_id, level, int(row.get(String(level), 0)))
			line.add_child(cell)
			cells.append(cell)
	_even_widths(heads, cells)


func _cell(map_id: StringName, level: StringName, wins: int) -> PanelContainer:
	var lock: int = cell_lock_rank(map_id, level)
	var cell: PanelContainer = PanelContainer.new()
	cell.name = StringName("Cell_%s_%s" % [map_id, level])
	cell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cell.custom_minimum_size.x = UiScale.dp(CELL_DP)
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.theme_type_variation = (
		&"RankCellLocked" if lock > 0 else (&"RankCellOn" if wins > 0 else &"RankCell")
	)
	var stack: HBoxContainer = HBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", roundi(UiScale.dp(CELL_INNER_DP)))
	stack.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.add_child(stack)
	if lock > 0:
		var icon: TextureRect = TextureRect.new()
		icon.name = &"Lock"
		icon.texture = LOCK_ART
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = UiScale.dp_vec(LOCK_DP, LOCK_DP)
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		stack.add_child(icon)
	var text: Label = Label.new()
	text.name = &"Value"
	text.text = tr(RankText.CELL_LOCKED) % lock if lock > 0 else str(wins)
	text.theme_type_variation = &"MenuFooterHint" if lock > 0 else &"MenuRankLabel"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_PASS
	stack.add_child(text)
	return cell


## Every cell and level head as wide as the widest of them (at least `CELL_DP`), so the level
## columns line up whatever a cell holds (a number, or the lock and its rank).
static func _even_widths(heads: Array[Control], cells: Array[Control]) -> void:
	var widest: float = UiScale.dp(CELL_DP)
	for part: Control in heads + cells:
		part.custom_minimum_size.x = 0.0
		widest = maxf(widest, part.get_combined_minimum_size().x)
	for part: Control in heads + cells:
		part.custom_minimum_size.x = widest


func _add_stat(name_key: StringName, value: String) -> void:
	var line: HBoxContainer = _row(stats_block)
	line.name = StringName("Stat_" + String(name_key))
	var name_label: Label = Label.new()
	name_label.text = tr(name_key)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(name_label)
	var value_label: Label = Label.new()
	value_label.name = &"Value"
	value_label.text = value
	value_label.theme_type_variation = &"MenuTag"
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(value_label)


func _row(into: VBoxContainer) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	var gap: float = GRID_GAP_DP if into == grid_block else GAP_DP
	line.add_theme_constant_override("separation", roundi(UiScale.dp(gap)))
	into.add_child(line)
	return line


func _eyebrow(key: StringName) -> Label:
	var label: Label = Label.new()
	label.text = tr(key)
	label.theme_type_variation = &"MenuEyebrow"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	return label


func _wrapped_eyebrow(key: StringName) -> Label:
	var label: Label = _eyebrow(key)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _block(block_name: StringName) -> VBoxContainer:
	var block: VBoxContainer = VBoxContainer.new()
	block.name = block_name
	block.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(block)
	return block


## One replan at the end of the frame, however many blocks changed their minimum size in it.
func _queue_replan() -> void:
	if not _replan_queued:
		_replan_queued = true
		_replan.call_deferred()


## The plan from the room and the blocks' measured heights (on a room, content or page change).
func _replan() -> void:
	_replan_queued = false
	if not is_instance_valid(grid_block):
		return
	var gap: float = UiScale.dp(BLOCK_GAP_DP)
	var high: float = _room.y - reserved_px
	var half: float = (_room.x - gap) / 2.0
	var grid_beside: float = _height_at(grid_block, half)
	var stats_beside: float = _height_at(stats_block, half)
	var grid_full: float = _height_at(grid_block, _room.x)
	var stats_full: float = _height_at(stats_block, _room.x)
	if half >= UiScale.dp(SECTION_DP) and maxf(grid_beside, stats_beside) <= high:
		_plan = Plan.BESIDE
	elif grid_full + gap + stats_full <= high:
		_plan = Plan.STACKED
	else:
		_plan = Plan.PAGED
	_page = clampi(_page, 0, pages() - 1)
	grid_block.visible = _plan != Plan.PAGED or _page == 0
	stats_block.visible = _plan != Plan.PAGED or _page == 1
	update_minimum_size()
	queue_sort()
	page_changed.emit(_page, pages())


## A block's height at `width` px, measured from its rows (a hidden block is never laid out, so
## its own sizes are stale): a wrapped label at the width its row leaves it.
func _height_at(block: VBoxContainer, width: float) -> float:
	var total: float = 0.0
	var shown: int = 0
	for child: Node in block.get_children():
		var part: Control = child as Control
		if part == null or part.is_queued_for_deletion():
			continue
		shown += 1
		total += _row_height(part, width)
	return total + float(maxi(shown - 1, 0)) * float(block.get_theme_constant(&"separation"))


## A row's height at `width` px: a wrapped label alone, or the tallest part of an HBox row where
## a wrapped label gets the width its fixed neighbours leave.
static func _row_height(part: Control, width: float) -> float:
	var label: Label = part as Label
	if label != null:
		return _label_height(label, width)
	var row: HBoxContainer = part as HBoxContainer
	if row == null:
		return part.get_combined_minimum_size().y
	var fixed: float = (
		float(maxi(row.get_child_count() - 1, 0)) * row.get_theme_constant(&"separation")
	)
	for child: Node in row.get_children():
		var other: Label = child as Label
		if other == null or other.autowrap_mode == TextServer.AUTOWRAP_OFF:
			fixed += (child as Control).get_combined_minimum_size().x
	var high: float = 0.0
	for child: Node in row.get_children():
		var other: Label = child as Label
		if other != null:
			high = maxf(high, _label_height(other, width - fixed))
		else:
			high = maxf(high, (child as Control).get_combined_minimum_size().y)
	return high


static func _label_height(label: Label, width: float) -> float:
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		return label.get_combined_minimum_size().y
	return _wrapped_height(label, width)


## A wrapped label's height at `width` px as the Label lays it out: its lines (a TextParagraph
## broken as the label breaks) at the font's height, `line_spacing` between them, and its
## `normal` stylebox's margins. The font's own multiline size leaves the spacing and the box out,
## which is 3 px short on two lines.
static func _wrapped_height(label: Label, width: float) -> float:
	var font: Font = label.get_theme_font(&"font")
	var size_px: int = label.get_theme_font_size(&"font_size")
	var box: StyleBox = label.get_theme_stylebox(&"normal")
	var margins: Vector2 = box.get_minimum_size() if box != null else Vector2.ZERO
	var para: TextParagraph = TextParagraph.new()
	para.break_flags = _break_flags(label.autowrap_mode)
	para.width = maxf(width - margins.x, 1.0)
	para.add_string(label.text, font, size_px)
	var lines: int = maxi(para.get_line_count(), 1)
	var spacing: float = float(label.get_theme_constant(&"line_spacing"))
	return float(lines) * (font.get_height(size_px) + spacing) - spacing + margins.y


## The TextServer break flags of a Label's `autowrap_mode`, as the Label uses them.
static func _break_flags(mode: TextServer.AutowrapMode) -> int:
	var flags: int = TextServer.BREAK_MANDATORY
	match mode:
		TextServer.AUTOWRAP_ARBITRARY:
			flags |= TextServer.BREAK_GRAPHEME_BOUND
		TextServer.AUTOWRAP_WORD:
			flags |= TextServer.BREAK_WORD_BOUND
		TextServer.AUTOWRAP_WORD_SMART:
			flags |= TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	return flags


func _get_minimum_size() -> Vector2:
	var gap: float = UiScale.dp(BLOCK_GAP_DP)
	var grid: Vector2 = grid_block.get_combined_minimum_size()
	var stats: Vector2 = stats_block.get_combined_minimum_size()
	match _plan:
		Plan.BESIDE:
			return Vector2(_room.x, maxf(grid.y, stats.y))
		Plan.STACKED:
			return Vector2(_room.x, grid.y + gap + stats.y)
	return Vector2(_room.x, grid.y if _page == 0 else stats.y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_RESIZED:
		_queue_replan()  # A hidden tab never laid its lines out; a new width wraps them anew.
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	var gap: float = UiScale.dp(BLOCK_GAP_DP)
	match _plan:
		Plan.BESIDE:
			var half: float = (size.x - gap) / 2.0
			fit_child_in_rect(grid_block, Rect2(0.0, 0.0, half, size.y))
			fit_child_in_rect(stats_block, Rect2(half + gap, 0.0, half, size.y))
		Plan.STACKED:
			var top: float = grid_block.get_combined_minimum_size().y
			fit_child_in_rect(grid_block, Rect2(0.0, 0.0, size.x, top))
			fit_child_in_rect(stats_block, Rect2(0.0, top + gap, size.x, size.y - top - gap))
		_:
			var shown: VBoxContainer = grid_block if _page == 0 else stats_block
			fit_child_in_rect(shown, Rect2(Vector2.ZERO, size))


func _reserved_changed() -> void:
	_replan()
