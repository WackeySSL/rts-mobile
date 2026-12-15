class_name PagedList
extends PagedView
## Fixed-height rows put onto pages and columns from the room measured at runtime (ADR 0066
## section 6, plan row NS6). A screen adds its rows with `set_items`, gives the room with
## `set_room` (`MenuScreen.bind_pager` does both on every resize and turn) and shows a pager that
## calls `go`. Every item is on exactly one page, in order, filled row by row (two columns read
## left to right), or down each column with `column_major`; only the open page is visible. Columns
## come from the measured width, never from the orientation: `max_columns` of at least
## `min_column_dp` each. The rows are `row_dp` tall and
## `gap_dp` apart; a page holds as many rows as the room's height lets through, at least one.
## Nothing here runs per frame: the page plan is made on a room, item or turn change and the sort
## only moves rectangles. A tablet holds more per page, so the same screen never scrolls.
## `fill` (the Skirmish picker's tiles, NS13b): `row_dp` is the least row height; the rows then
## share the room's height (a page of one row is as tall as the room), and no more columns stand
## than there are items, so a few tall tiles fill the room.
## `column_rule` (optional, plan row 180b): called with the room under the reserved part (px), the
## item count and the columns the width allows; it may ask for fewer columns (at least 1), and an
## answer whose rows the room cannot hold is refused (the width's count stays). The Skirmish picker
## takes the count whose tiles give the largest square picture.

const DEFAULT_MIN_COLUMN_DP: float = 264.0

@export var row_dp: float = 48.0
@export var gap_dp: float = 12.0
@export var min_column_dp: float = DEFAULT_MIN_COLUMN_DP:
	set = set_min_column_dp
@export var max_columns: int = 2
@export var fill: bool = false
## Fill each page down its first column, then the next (01-03 left, 04-06 right), instead of row by
## row; a page still holds `columns * rows` and the next page carries on (plan row NS14). A page
## with fewer items fills only the rows they need (`page_rows`): four in two columns are 2 + 2.
@export var column_major: bool = false

## See the header: `func(room: Vector2, count: int, most: int) -> int`, or empty for the widest.
var column_rule: Callable = Callable()
var _fill_px: float = 0.0  # The shared row height (px) in `fill` mode.

var _items: Array[Control] = []
var _room: Vector2 = Vector2.ZERO
var _columns: int = 1
var _rows: int = 1
var _first: int = 0  # The item the player last turned to: its page stays in view on a resize.
var _page: int = 0


## How many columns and rows fit `room` (px): the plan, pure so the tests can ask it directly.
static func grid_for(
	room: Vector2, row_px: float, gap_px: float, min_column_px: float, columns_max: int
) -> Vector2i:
	var cols: int = clampi(
		floori((room.x + gap_px) / maxf(min_column_px + gap_px, 1.0)), 1, columns_max
	)
	var rows: int = maxi(floori((room.y + gap_px) / maxf(row_px + gap_px, 1.0)), 1)
	return Vector2i(cols, rows)


## Replaces the rows (they become children; the old ones are freed) and opens the first page.
func set_items(items: Array[Control]) -> void:
	for old: Control in _items:
		if is_instance_valid(old) and not items.has(old):
			remove_child(old)
			old.queue_free()
	_items = items.duplicate()
	for item: Control in _items:
		if item.get_parent() != self:
			add_child(item)
	_first = 0
	_replan()


## A new least column width plans the pages again (a screen that measures its rows once they are in
## the tree, and again when the theme scale changes).
func set_min_column_dp(value: float) -> void:
	if is_equal_approx(value, min_column_dp):
		return
	min_column_dp = value
	if not _items.is_empty():
		_replan()


## The room the list may use, in px (the screen's measured width and the height under its title).
func set_room(room: Vector2) -> void:
	if room.is_equal_approx(_room):
		return
	_room = room
	_replan()


func page() -> int:
	return _page


func pages() -> int:
	return maxi(ceili(float(_items.size()) / float(per_page())), 1)


func per_page() -> int:
	return _columns * _rows


func columns() -> int:
	return _columns


func rows() -> int:
	return _rows


func item_count() -> int:
	return _items.size()


## The index of the first item of the open page (0 for an empty list).
func first_index() -> int:
	return _page * per_page()


@warning_ignore("integer_division")
func page_of(index: int) -> int:
	return clampi(index, 0, maxi(_items.size() - 1, 0)) / per_page()


func has_prev() -> bool:
	return _page > 0


func has_next() -> bool:
	return _page < pages() - 1


## Turns by `step` pages, held at the first and the last. The page's first item is what a later
## resize keeps in view.
func go(step: int) -> void:
	var target: int = clampi(_page + step, 0, pages() - 1)
	if target == _page:
		return
	_first = target * per_page()
	_replan()


func _get_minimum_size() -> Vector2:
	var used: int = page_rows()
	var gap: float = UiScale.dp(gap_dp)
	return Vector2(_room.x, maxf(float(used) * _row_px() + float(maxi(used - 1, 0)) * gap, 0.0))


@warning_ignore("integer_division")
func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	var gap: float = UiScale.dp(gap_dp)
	var row_px: float = _row_px()
	var width: float = (size.x - gap * float(_columns - 1)) / float(_columns)
	var start: int = _page * per_page()
	var rows_here: int = maxi(page_rows(), 1)
	for i: int in _items.size():
		var slot: int = i - start
		if slot < 0 or slot >= per_page():
			continue
		var cell: Vector2i = Vector2i(slot % _columns, slot / _columns)
		if column_major:
			cell = Vector2i(slot / rows_here, slot % rows_here)
		var at: Vector2 = Vector2(float(cell.x) * (width + gap), float(cell.y) * (row_px + gap))
		fit_child_in_rect(_items[i], Rect2(at, Vector2(width, row_px)))


## The plan from the room: the grid, the page that holds `_first`, which rows show. Runs on a
## change of room, items or page, never per frame.
func _replan() -> void:
	var grid: Vector2i = grid_for(
		Vector2(_room.x, _room.y - reserved_px),
		UiScale.dp(row_dp),
		UiScale.dp(gap_dp),
		UiScale.dp(min_column_dp),
		max_columns
	)
	_columns = mini(grid.x, maxi(_items.size(), 1)) if fill else grid.x
	if column_rule.is_valid():
		var room: Vector2 = Vector2(_room.x, _room.y - reserved_px)
		var asked: int = clampi(int(column_rule.call(room, _items.size(), _columns)), 1, _columns)
		# An answer whose rows the room cannot hold would page what the width's count does not.
		if ceili(float(_items.size()) / float(asked)) <= grid.y:
			_columns = asked
	_rows = grid.y
	_page = page_of(_first)
	if fill:  # The rows the open page uses, the one count `_get_minimum_size` and the sort use.
		var used: int = maxi(page_rows(), 1)
		var high: float = _room.y - reserved_px - UiScale.dp(gap_dp) * float(used - 1)
		_fill_px = floorf(high / float(used))
	var start: int = _page * per_page()
	for i: int in _items.size():
		_items[i].visible = i >= start and i < start + per_page()
	update_minimum_size()
	queue_sort()
	page_changed.emit(_page, pages())


## The rows the open page uses: as many as its items need in `columns`, at most `rows`.
func page_rows() -> int:
	return mini(_rows, ceili(float(_shown_count()) / float(_columns)))


func _row_px() -> float:
	return maxf(UiScale.dp(row_dp), _fill_px) if fill else UiScale.dp(row_dp)


func _shown_count() -> int:
	return clampi(_items.size() - _page * per_page(), 0, per_page())


func _reserved_changed() -> void:
	_replan()
