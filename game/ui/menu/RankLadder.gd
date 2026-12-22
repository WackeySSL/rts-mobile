class_name RankLadder
extends Control
## The ladder of ranks on the Rank screen's RANK tab (row 273, Michael's drawing "Rangstigen" of
## 2026-12-22): "RANK n NAME", then every rank's badge (`RankBadge`) on one line, a row sideways and
## a column upright, each with its name and what it opens (`UnlockNote`). The player's rank is
## larger and lit; the ranks below it are earned, the ones above dim. On the stretch to the next
## rank stands the XP bar with "10 / 150 XP" and "140 XP to Lancer". As many ranks as the data has.
##
## It lays itself out for the width and the height it is given (`fit`), because the narrowest phone
## has no px to spare: sideways the ranks stand as far apart as their words need, an unlock's words
## wrap onto two lines and the stretch's two texts move to the end of the title's line where the
## width is short; upright the rows close up to `ROW_MIN_DP`. Nothing is ever dropped or cut.

const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")
const TOKENS: StringName = &"HudTokens"
const CURRENT_DP: float = 56.0
const CURRENT_LOW_DP: float = 46.0  ## Sideways, where the height is short.
const GAP_DP: float = 6.0
## Sideways.
const SPACING_DP: float = 100.0  ## Between two badges where there is room.
const WORD_GAP_DP: float = 8.0  ## Between two ranks' words.
const BAR_DP: float = 12.0
const LINE_DP: float = 4.0
## Upright: a row's height, by the room.
const ROW_MIN_DP: float = 36.0
const ROW_MAX_DP: float = 52.0
const CURRENT_ROW_DP: float = 60.0
const ROW_AIR_DP: float = 6.0  ## Of a row's height, over and under its badge.

var title: Label
var bar: ProgressBar = ProgressBar.new()
var numbers: Label
var to_next: Label
var badges: Array[RankBadge] = []
var names: Array[Label] = []
var notes: Array[UnlockNote] = []

var _rank: int = 1
var _top: bool = false
var _width: float = 0.0
var _room: float = 0.0
var _links: Array[Rect2] = []  ## The line between each badge and the next.


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	title = _label(&"MenuRankLabel", &"RankTitle")
	bar.name = &"XpBar"
	bar.theme_type_variation = &"MenuXpBar"
	bar.show_percentage = false
	add_child(bar)
	numbers = _label(&"RankNumber", &"XpNumbers")
	to_next = _label(&"RankNote", &"ToNext")


## The player's rank and XP from `progression`, the unlocks' names from `maps`.
func show_progress(progression: ProgressionScript, maps: MapCatalog) -> void:
	MainMenuText.register()
	RankText.register()
	var count: int = progression.max_rank()
	while badges.size() < count:
		_add_rank()
	_rank = progression.rank()
	var total: int = progression.xp()
	var floor_xp: int = progression.rank_floor_xp()
	var next_xp: int = progression.next_rank_xp()
	_top = next_xp <= floor_xp
	for index: int in badges.size():
		var rank: int = index + 1
		var badge: RankBadge = badges[index]
		badge.max_rank = count
		badge.rank = rank
		badge.state = RankBadge.State.EARNED if rank < _rank else RankBadge.State.LOCKED
		if rank == _rank:
			badge.state = RankBadge.State.CURRENT
		names[index].text = progression.title(rank).to_upper()
		names[index].theme_type_variation = &"RankName" if rank <= _rank else &"RankNameDim"
		notes[index].show_note(
			RankUnlock.words(progression.tuning.unlock_at(rank), maps),
			UnlockNote.Look.OPEN if rank <= _rank else UnlockNote.Look.LOCKED
		)
	title.text = tr(MainMenuText.RANK) % [_rank, progression.title(_rank).to_upper()]
	bar.min_value = floor_xp
	bar.max_value = maxi(next_xp, floor_xp + 1)
	bar.value = total
	if _top:
		numbers.text = tr(MainMenuText.XP_TOP) % total
		to_next.text = ""
	else:
		numbers.text = tr(MainMenuText.XP) % [total - floor_xp, next_xp - floor_xp]
		to_next.text = tr(RankText.TO_NEXT) % [next_xp - total, progression.title(_rank + 1)]
	fit(_width, _room)


## Lays the ladder out in `width` px, and in `room` px of height where it can close up for it.
func fit(width: float, room: float) -> void:
	_width = width
	_room = room
	if width <= 0.0 or badges.is_empty():
		return
	_links.clear()
	for index: int in badges.size():
		badges[index].box_dp = CURRENT_DP if index + 1 == _rank else RankBadge.BOX_DP
		notes[index].apply_dp()
	_place(title, Vector2.ZERO)
	var top: float = title.size.y + UiScale.dp(GAP_DP)
	var upright: bool = HudLayout.is_portrait()
	if upright:
		_wrap(false)
	var high: float = _column(top) if upright else _row(top)
	if not upright and high > room:
		badges[_rank - 1].box_dp = CURRENT_LOW_DP
		high = _row(title.size.y)
	custom_minimum_size = Vector2(width, high)
	queue_redraw()


## Sideways: one row. The stretch's texts stand on it where they fit, if need be with the unlocks'
## words on two lines; else they end the title's line. Returns the ladder's height.
func _row(top: float) -> float:
	var at: int = _rank - 1  # The stretch: from the player's rank to the next.
	var steps: PackedFloat32Array
	var more: float = 0.0  # What the stretch lacks for its texts.
	var inside: bool = false
	for wrapped: bool in [false, true]:
		_wrap(wrapped)
		steps = _steps()
		more = _stretch_lack(steps)
		inside = not _top and _span(steps) + more <= _width
		if inside:
			break
	if not inside:
		_wrap(false)
		steps = _steps()
		if _span(steps) > _width:
			_wrap(true)
			steps = _steps()
	var spare: float = maxf(_width - _span(steps), 0.0)
	if not _top:
		more = minf(more, spare)
		steps[at] += more
		spare -= more
	spare = _spread(steps, spare, at)
	if not _top:
		steps[at] += spare
	var middle: float = top + _tall(badges[at]) * 0.5
	var x: float = _half(0)
	var foot: float = 0.0
	for index: int in badges.size():
		var badge: RankBadge = badges[index]
		_place(badge, Vector2(x, middle) - badge.get_combined_minimum_size() * 0.5)
		var y: float = top + _tall(badges[at]) + UiScale.dp(LINE_DP)
		_place(names[index], Vector2(x - _wide(names[index]) * 0.5, y))
		y += _tall(names[index])
		_place(notes[index], Vector2(x - _wide(notes[index]) * 0.5, y))
		foot = maxf(foot, y + _tall(notes[index]) if notes[index].label.text != "" else y)
		if index < steps.size():
			_link(index, Vector2(x, middle), Vector2(x + steps[index], middle))
			x += steps[index]
	_place_stretch(inside, at, middle)
	return foot


## The bar on the stretch and its two texts: over and under it, or at the end of the title's line
## where the stretch is too short for them. A top rank has no stretch: the total ends the title.
func _place_stretch(inside: bool, at: int, middle: float) -> void:
	bar.visible = not _top
	var line: float = _tall(title)
	if not _top:
		var from: float = badges[at].position.x + _wide(badges[at])
		var stretch: float = badges[at + 1].position.x - from
		var thick: float = UiScale.dp(BAR_DP)
		bar.position = Vector2(from, middle - thick * 0.5)
		bar.size = Vector2(stretch, thick)
		if inside:
			var gap: float = UiScale.dp(LINE_DP) * 0.5
			var x: float = from + stretch * 0.5
			_place(
				numbers, Vector2(x - _wide(numbers) * 0.5, bar.position.y - _tall(numbers) - gap)
			)
			_place(to_next, Vector2(x - _wide(to_next) * 0.5, bar.get_rect().end.y + gap))
			return
	var end: float = _width - _wide(to_next)
	_place(to_next, Vector2(end, (line - _tall(to_next)) * 0.5))
	end -= UiScale.dp(WORD_GAP_DP) * 2.0 if to_next.text != "" else 0.0
	_place(numbers, Vector2(end - _wide(numbers), (line - _tall(numbers)) * 0.5))


## Upright: one column, the player's row taller with the bar in it. Returns the ladder's height.
func _column(top: float) -> float:
	var current: float = UiScale.dp(CURRENT_ROW_DP)
	var others: float = float(maxi(badges.size() - 1, 1))
	var row: float = clampf(
		(_room - top - current) / others, UiScale.dp(ROW_MIN_DP), UiScale.dp(ROW_MAX_DP)
	)
	var box_dp: float = minf(row / UiScale.dp(1.0) - ROW_AIR_DP, RankBadge.BOX_DP)
	var axis: float = UiScale.dp(CURRENT_DP) * 0.5
	var left: float = axis * 2.0 + UiScale.dp(GAP_DP) * 2.0
	var y: float = top
	var before: Vector2 = Vector2.ZERO
	for index: int in badges.size():
		var mine: bool = index + 1 == _rank
		var high: float = current if mine else row
		var badge: RankBadge = badges[index]
		if not mine:
			badge.box_dp = box_dp
		var centre: Vector2 = Vector2(axis, y + high * 0.5)
		_place(badge, centre - badge.get_combined_minimum_size() * 0.5)
		if index > 0:
			_link(index - 1, before, centre)
		before = centre
		var words: float = centre.y
		if mine:
			words = _place_current(y, high, left)
		_place(names[index], Vector2(left, words - _tall(names[index]) * 0.5))
		var note: UnlockNote = notes[index]
		_place(note, Vector2(_width - _wide(note), words - _tall(note) * 0.5))
		y += high
	return y


## The player's row upright: the name and the unlock over the bar, the two texts under it. Returns
## the middle of the name's line.
func _place_current(y: float, high: float, left: float) -> float:
	var word: float = _tall(names[_rank - 1])
	var thick: float = UiScale.dp(BAR_DP)
	var gap: float = UiScale.dp(LINE_DP) * 0.5
	var start: float = y + (high - word - thick - _tall(numbers) - gap) * 0.5
	bar.visible = true
	bar.position = Vector2(left, start + word + gap)
	bar.size = Vector2(_width - left, thick)
	var foot: float = bar.position.y + thick
	_place(numbers, Vector2(left, foot))
	# Beside the numbers; where the two are too long for the bar, on the name's line (the high ranks,
	# which open nothing).
	var under: float = foot + (_tall(numbers) - _tall(to_next)) * 0.5
	if _wide(numbers) + _wide(to_next) + UiScale.dp(WORD_GAP_DP) > bar.size.x:
		under = start + (word - _tall(to_next)) * 0.5
	_place(to_next, Vector2(_width - _wide(to_next), under))
	return start + word * 0.5


## How much longer than its step the stretch must be to carry its two texts; 0 at the top rank.
func _stretch_lack(steps: PackedFloat32Array) -> float:
	if _top:
		return 0.0
	var at: int = _rank - 1
	var texts: float = maxf(_wide(numbers), _wide(to_next)) + UiScale.dp(WORD_GAP_DP) * 2.0
	var ends: float = (_wide(badges[at]) + _wide(badges[at + 1])) * 0.5
	return maxf(texts + ends - steps[at], 0.0)


func _wrap(wrapped: bool) -> void:
	for note: UnlockNote in notes:
		note.wrapped = wrapped


## The least distance between each badge and the next: their words must not touch, nor the badges.
func _steps() -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var gap: float = UiScale.dp(WORD_GAP_DP)
	for index: int in badges.size() - 1:
		var step: float = 0.0
		for row: Array in [badges, names, notes]:
			var one: Control = row[index]
			var two: Control = row[index + 1]
			step = maxf(step, (_wide(one) + _wide(two)) * 0.5 + gap)
		out.append(step)
	return out


## Gives `spare` px to the steps but the stretch's (`at`), the shortest first, up to SPACING_DP (at
## the top rank, which has no stretch, all of it).
## Returns what is left.
func _spread(steps: PackedFloat32Array, spare: float, at: int) -> float:
	var full: float = _width if _top else UiScale.dp(SPACING_DP)
	var level: float = 0.0
	var order: PackedFloat32Array = PackedFloat32Array()
	for index: int in steps.size():
		if index != at or _top:
			order.append(steps[index])
	order.sort()
	var left: float = maxf(spare, 0.0)
	for index: int in order.size():
		if order[index] >= full:
			break
		level = order[index]
		var next: float = order[index + 1] if index + 1 < order.size() else full
		var rise: float = minf(maxf(minf(next, full) - level, 0.0), left / float(index + 1))
		left -= rise * float(index + 1)
		level += rise
		if left <= 0.0:
			break
	for index: int in steps.size():
		if index != at or _top:
			steps[index] = maxf(steps[index], level)
	return left


## From the first rank's left edge to the last one's right edge.
func _span(steps: PackedFloat32Array) -> float:
	var out: float = _half(0) + _half(badges.size() - 1)
	for step: float in steps:
		out += step
	return out


func _half(index: int) -> float:
	return maxf(maxf(_wide(badges[index]), _wide(names[index])), _wide(notes[index])) * 0.5


func _link(index: int, from: Vector2, to: Vector2) -> void:
	var thick: float = UiScale.dp(LINE_DP)
	var half: Vector2 = Vector2.ONE * thick * 0.5
	_links.resize(maxi(_links.size(), index + 1))
	_links[index] = Rect2(from - half, to - from + half * 2.0)


## The line behind the badges: amber up to the player's rank, plain above it.
func _draw() -> void:
	for index: int in _links.size():
		var token: StringName = &"money" if index + 1 < _rank else &"border"
		draw_rect(_links[index], get_theme_color(token, TOKENS))


func _place(control: Control, at: Vector2) -> void:
	control.size = control.get_combined_minimum_size()
	control.position = at


## A control's least width; 0 for a line without words.
func _wide(control: Control) -> float:
	var note: UnlockNote = control as UnlockNote
	if note != null and note.label.text == "":
		return 0.0
	return control.get_combined_minimum_size().x


func _tall(control: Control) -> float:
	return control.get_combined_minimum_size().y


func _add_rank() -> void:
	var badge: RankBadge = RankBadge.new()
	add_child(badge)
	badges.append(badge)
	names.append(_label(&"RankName", StringName("Name%d" % badges.size())))
	var note: UnlockNote = UnlockNote.new()
	add_child(note)
	notes.append(note)


func _label(variation: StringName, node_name: StringName) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.theme_type_variation = variation
	add_child(label)
	return label
