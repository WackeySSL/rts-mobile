class_name EarnXpBox
extends PanelContainer
## "HOW YOU EARN XP" on the Rank screen's RANK tab (row 273): what each result pays, then how long
## the time counts and what the computer's level does to it. Every number is `ProgressionDef`'s.

const GAP_DP: float = 4.0  ## Between a word and its number.
const LINE_GAP_DP: float = 2.0
const COLUMN_GAP_DP: float = 12.0
const COLUMNS: Array[int] = [7, 4, 2]  ## The most that fit: one line, two, or the upright four.

var grid: GridContainer = GridContainer.new()
var note: Label

var _rows: VBoxContainer = VBoxContainer.new()


func _init() -> void:
	theme_type_variation = &"RankEarnPlate"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rows)
	_label(_rows, &"MenuEyebrow").name = &"Heading"
	_rows.add_child(grid)
	note = _label(_rows, &"RankNote")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func show_def(def: ProgressionDef) -> void:
	RankText.register()
	(_rows.get_child(0) as Label).text = tr(RankText.EARN)
	for cell: Node in grid.get_children():
		grid.remove_child(cell)
		cell.free()
	_cell(RankText.EARN_WIN, def.outcome_xp.get(MatchSummary.OUTCOME_WIN, 0))
	_cell(RankText.EARN_DRAW, def.outcome_xp.get(MatchSummary.OUTCOME_DRAW, 0))
	_cell(RankText.EARN_DEFEAT, def.outcome_xp.get(MatchSummary.OUTCOME_LOSS, 0))
	_cell(RankText.EARN_MINUTE, def.xp_per_minute, RankText.EARN_PLUS)
	_cell(RankText.EARN_MISSION, def.mission_xp)
	_cell(RankText.EARN_STAR, def.star_xp)
	_cell(RankText.EARN_LESSON, def.lesson_xp)
	@warning_ignore("integer_division")
	var minutes: int = def.minute_cap / maxi(def.xp_per_minute, 1)
	note.text = (
		tr(RankText.EARN_NOTE)
		% [minutes, def.level_percent.get(&"easy", 100), def.level_percent.get(&"hard", 100)]
	)


## Lays the box out in `width` px: the results in as few lines as fit.
## Returns the height it takes there at once (a wrapping label's own minimum follows a frame later),
## so the owner can give the rest to what stands above it.
func fit(width: float) -> float:
	_rows.add_theme_constant_override("separation", roundi(UiScale.dp(LINE_GAP_DP)))
	grid.add_theme_constant_override("h_separation", roundi(UiScale.dp(COLUMN_GAP_DP)))
	grid.add_theme_constant_override("v_separation", 0)
	for cell: Node in grid.get_children():
		(cell as Control).add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	var edges: Vector2 = get_theme_stylebox(&"panel").get_minimum_size()
	var inside: float = width - edges.x
	for columns: int in COLUMNS:
		grid.columns = columns
		if grid.get_combined_minimum_size().x <= inside:
			break
	custom_minimum_size.x = width
	var high: float = edges.y + 2.0 * float(_rows.get_theme_constant(&"separation"))
	high += (_rows.get_child(0) as Control).get_combined_minimum_size().y
	return high + grid.get_combined_minimum_size().y + _note_high(inside)


## The note's height wrapped in `width` px.
func _note_high(width: float) -> float:
	var font: Font = note.get_theme_font(&"font")
	var points: int = note.get_theme_font_size(&"font_size")
	var line: float = font.get_height(points)
	var text: float = (
		font.get_multiline_string_size(note.text, HORIZONTAL_ALIGNMENT_LEFT, width, points).y
	)
	return text + (roundf(text / line) - 1.0) * float(note.get_theme_constant(&"line_spacing"))


func _cell(key: StringName, xp: int, form: StringName = RankText.EARN_PLAIN) -> void:
	var cell: HBoxContainer = HBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(cell)
	_label(cell, &"RankEarn").text = tr(key)
	_label(cell, &"RankEarnNumber").text = tr(form) % xp


func _label(parent: Node, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	parent.add_child(label)
	return label
