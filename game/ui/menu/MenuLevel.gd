class_name MenuLevel
extends MenuScreen
## A level of the menu tree (ADR 0066 section 3, plan row NS10): a left-aligned title over a list
## of `MenuRowButton`s, each leading through `MenuRoutes`, the back link at the top going up one
## level. The list is a `PagedList` of one column, `LIST_DP` wide where the room is wider: it holds
## as many rows as the measured room lets through, and when a level ever has more it shows the
## footer pager instead of scrolling (the pager stays hidden while one page holds everything).
## A subclass gives `level_title()` and `make_items()`, and `refresh_items()` when its hint lines
## follow data. A route nobody registered leaves the row present and disabled.

const LIST_DP: float = 400.0  ## The list's width where the room is wider (the NS5 mockups).

## The routes the rows use; tests replace it.
var routes: MenuRoutes = MenuRoutes.shared

var list: PagedList
var items: Array[MenuRowButton] = []

var _title: Label


## Virtual. The title, upper case.
func level_title() -> String:
	return ""


## Virtual. The rows, in order; the first is amber.
func make_items() -> Array[MenuRowButton]:
	return []


## Virtual. Called on every return to the level, to bring hint lines up to date.
func refresh_items() -> void:
	pass


func _ready() -> void:
	top_left = true
	super()
	_title = Label.new()
	_title.text = level_title()
	_title.theme_type_variation = &"CapsTitle"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(_title)
	list = PagedList.new()
	list.max_columns = 1
	items = make_items()
	var rows: Array[Control] = []
	for row: MenuRowButton in items:
		row.pressed.connect(routes.open_from.bind(self, row.route))
		rows.append(row)
	list.row_dp = MenuRowButton.HINT_DP if items.any(_has_hint) else BUTTON_DP.y
	column.add_child(list)
	list.set_items(rows)
	use_footer()
	bind_pager(list, _reserved_px())
	list.page_changed.connect(_on_page_changed)
	routes.changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	if routes != null and routes.changed.is_connected(_refresh):
		routes.changed.disconnect(_refresh)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and list != null:
		if not routes.changed.is_connected(_refresh):
			routes.changed.connect(_refresh)
		_refresh()


func screen_name() -> String:
	return level_title()


## The room under the title, inside the column: what the list may not use.
func _reserved_px() -> float:
	return _title.get_combined_minimum_size().y + UiScale.dp(GAP_DP)


## A level is one column of at most `LIST_DP`.
func page_room_px() -> Vector2:
	var room: Vector2 = super()
	return Vector2(minf(room.x, UiScale.dp(LIST_DP)), room.y)


func _apply() -> void:
	super()
	if list != null:
		list.reserved_px = _reserved_px()


func _refresh() -> void:
	refresh_items()
	for index: int in items.size():
		items[index].show_as(index + 1, index == 0, routes.has(items[index].route))


func _on_page_changed(_page: int, pages: int) -> void:
	pager.visible = pages > 1


static func _has_hint(row: MenuRowButton) -> bool:
	return row.hint != ""
