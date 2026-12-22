class_name ResultRank
extends VBoxContainer
## The way from one rank to the next on the result screen (row 273, Michael's drawing B of
## 2026-12-22): the player's rank badge at the left end and the next rank's, dim, at the right end;
## between them the XP counted inside the rank over the bar; the two ranks' names under their
## badges; and one line on what a rank opens. `show_rank` sets all of it together, so the badges,
## the numbers, the bar's range and the line never disagree. The owner moves the bar's value.

const BAR_DP: float = 12.0
const GAP_DP: float = 8.0
const LINE_GAP_DP: float = 4.0  ## Between the lines, and the numbers and their bar.
const TIGHT_BADGE_DP: float = 36.0
## The least width (dp): the XP numbers of the longest rank and the longest two names fit in it.
const WIDTH_DP: float = 246.0

## No gaps and smaller badges: a mission's card upright, whose worst case (every star, a rank-up and
## the offer) has no px to spare at the floor.
var tight: bool = false:
	set(value):
		if tight != value:
			tight = value
			apply_dp()
var bar: ProgressBar = ProgressBar.new()
var numbers: Label
var current: RankBadge = RankBadge.new()
var next: RankBadge = RankBadge.new()
var current_name: Label
var next_name: Label
var note: UnlockNote = UnlockNote.new()

var _ends: HBoxContainer = HBoxContainer.new()
var _way: VBoxContainer = VBoxContainer.new()


func _init() -> void:
	add_child(_ends)
	current.name = &"CurrentBadge"
	_ends.add_child(current)
	_way.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_way.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ends.add_child(_way)
	next.name = &"NextBadge"
	next.state = RankBadge.State.LOCKED
	_ends.add_child(next)
	numbers = _label(_way, &"RankNumber")
	numbers.name = &"XpNumbers"
	numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.name = &"XpBar"
	bar.theme_type_variation = &"MenuXpBar"
	bar.show_percentage = false
	_way.add_child(bar)
	var names: HBoxContainer = HBoxContainer.new()
	add_child(names)
	current_name = _label(names, &"RankName")
	current_name.name = &"CurrentName"
	current_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_name = _label(names, &"RankNameDim")
	next_name.name = &"NextName"
	note.name = &"UnlockNote"
	add_child(note)


func _ready() -> void:
	apply_dp()


func apply_dp() -> void:
	custom_minimum_size.x = UiScale.dp(WIDTH_DP)
	bar.custom_minimum_size.y = UiScale.dp(BAR_DP)
	_ends.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	for box: BoxContainer in [self, _way]:
		box.add_theme_constant_override("separation", line_gap_px())
	for badge: RankBadge in [current, next]:
		badge.box_dp = TIGHT_BADGE_DP if tight else RankBadge.BOX_DP
	note.apply_dp()


## The gap between the lines, here and in the pane round it.
func line_gap_px() -> int:
	return 0 if tight else roundi(UiScale.dp(LINE_GAP_DP))


## Rank `rank`, which runs from `floor_xp` to `next_xp`, with `xp` earned in all. A top rank (no
## next) has a full bar, the plain total and no next badge. `gained` is the unlock this award
## opened (a row of `def.unlocks`, or {}): the line then tells it; else it counts the XP to the next
## rank and names what that rank opens, or the rank itself when it opens nothing.
func show_rank(
	rank: int,
	floor_xp: int,
	next_xp: int,
	xp: int,
	titles: Callable,
	def: ProgressionDef,
	gained: Dictionary
) -> void:
	var top: bool = next_xp <= floor_xp
	bar.min_value = floor_xp
	bar.max_value = maxi(next_xp, floor_xp + 1)
	numbers.text = (
		tr(ResultText.XP_TOTAL) % xp
		if top
		else tr(ResultText.XP_PROGRESS) % [xp - floor_xp, next_xp - floor_xp]
	)
	current.max_rank = def.rank_xp.size()
	next.max_rank = current.max_rank
	current.rank = rank
	next.rank = rank + 1
	next.visible = not top
	var next_title: String = "" if top else str(titles.call(rank + 1))
	current_name.text = str(titles.call(rank)).to_upper()
	next_name.text = next_title.to_upper()
	var maps: MapCatalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
	if not gained.is_empty():
		note.show_note(RankUnlock.news(gained, maps), UnlockNote.Look.OPEN)
	elif top:
		note.show_note("", UnlockNote.Look.PLAIN)
	else:
		var opens: String = RankUnlock.words(def.unlock_at(rank + 1), maps)
		var words: String = opens if opens != "" else next_title
		note.show_note(
			tr(ResultText.XP_TO_GO) % [next_xp - xp, words],
			UnlockNote.Look.LOCKED if opens != "" else UnlockNote.Look.PLAIN
		)


func _label(parent: Node, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	parent.add_child(label)
	return label
