class_name PagedText
extends PagedView
## Long text flowed onto pages that fit the measured room (ADR 0066 section 6, plan row NS7), for
## a How to play section's entries. A screen gives `set_blocks` the entries (a title and a body
## each), an optional `heading` that tops every page, and lets `MenuScreen.bind_pager` feed the
## room and wire the footer's "n / N". Nothing here scrolls and nothing runs per frame: the pages
## are planned on a change of text, room, theme or turn of the phone, and turning only swaps the
## text of labels made then.
##
## A page break: blocks go onto the page in order while they fit. A block that does not fit starts
## the next page if one page can hold it. A block taller than a page is cut between its lines: its
## title stays with at least its first lines, and the rest goes on the next page without the
## title. A title never ends a page. Heights are measured with the theme's real fonts through
## `TextParagraph`, wrapped as the labels wrap (word smart), never by characters.
## A line of a body that starts with `BULLET` is a list item: its wrapped lines stand under its
## text, not under the bullet.

const WRAP_FLAGS: int = (
	TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
)
## What starts a list item, and how far its text stands in (dp).
const BULLET: String = "\u2022 "
const BULLET_DP: float = 14.0
## Lines of a long block that must follow its title on a page that already holds something.
const MIN_START_LINES: int = 2
## Theme type variations of the three kinds of label, so the look lives in `theme.tres`. The
## defaults are what `HowToPlayScreen` shows today: the section name and the entry titles in
## `CapsTitle`, the body in the plain Label. A screen may set other ones before `set_blocks`.
@export var heading_variation: StringName = &"CapsTitle":
	set(value):
		heading_variation = value
		_restyle()
@export var title_variation: StringName = &"CapsTitle":
	set(value):
		title_variation = value
		_restyle()
@export var body_variation: StringName = &"":
	set(value):
		body_variation = value
		_restyle()
@export var block_gap_dp: float = 16.0
@export var title_gap_dp: float = 4.0

## The heading shown at the top of every page ("" for none).
var heading: String = "":
	set(value):
		heading = value
		_replan()

var _blocks: Array[Block] = []
var _room: Vector2 = Vector2.ZERO
var _pages: Array[Array] = []  # Array of Array[Piece]
var _page: int = 0
var _first_block: int = 0  # The block and character the open page starts at: a resize keeps it.
var _first_char: int = 0
var _used_px: float = 0.0
var _heading_label: Label
var _probe: Label  # Hidden: its theme font is the body's.
var _title_probe: Label  # Hidden: its theme font is the titles'.
var _heading_px: float = 0.0
var _title_labels: Array[Label] = []
var _body_labels: Array[Label] = []
var _para: TextParagraph = TextParagraph.new()


## One entry or paragraph: `title` may be empty (a plain paragraph).
class Block:
	extends RefCounted
	var title: String = ""
	var body: String = ""

	func _init(title_text: String = "", body_text: String = "") -> void:
		title = title_text
		body = body_text


## One part of a block on a page: its title only on the first, the body from `start` to `end`.
class Piece:
	extends RefCounted
	var block: int = 0
	var show_title: bool = true
	var start: int = 0
	var end: int = 0
	var title_px: float = 0.0
	var body_px: float = 0.0
	var lines: Array[Vector2i] = []  # The body's lines on this page, as character ranges.


func _init() -> void:
	_heading_label = _make_label(heading_variation)
	_heading_label.visible = false
	_probe = _make_label(body_variation)
	_probe.visible = false
	_title_probe = _make_label(title_variation)
	_title_probe.visible = false


## Replaces the text (a title and a body per block) and opens the first page.
func set_blocks(blocks: Array[Block]) -> void:
	_blocks = blocks.duplicate()
	_first_block = 0
	_first_char = 0
	_replan()


func set_room(room: Vector2) -> void:
	if room.is_equal_approx(_room):
		return
	_room = room
	custom_minimum_size.x = room.x
	_replan()


## The room the pages are planned for (`set_room`).
func room() -> Vector2:
	return _room


func page() -> int:
	return _page


func pages() -> int:
	return maxi(_pages.size(), 1)


func has_prev() -> bool:
	return _page > 0


func has_next() -> bool:
	return _page < pages() - 1


## Index of the first block shown on the open page, -1 when there is no text.
func first_block() -> int:
	return _first_block if not _pages.is_empty() else -1


## The labels of the open page's body text, in order (for tests and screens that restyle them).
func body_labels() -> Array[Label]:
	var out: Array[Label] = []
	for label: Label in _body_labels:
		if label.visible:
			out.append(label)
	return out


func go(step: int) -> void:
	var target: int = clampi(_page + step, 0, pages() - 1)
	if target == _page:
		return
	_page = target
	_remember_first()
	_show()


func _get_minimum_size() -> Vector2:
	return Vector2(_room.x, _used_px)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_ENTER_TREE:
		_replan()
	elif what == NOTIFICATION_SORT_CHILDREN:
		_sort()


func _sort() -> void:
	var y: float = 0.0
	if _heading_label.visible:
		fit_child_in_rect(_heading_label, Rect2(0.0, 0.0, size.x, _heading_px))
		y = _heading_px + UiScale.dp(block_gap_dp)
	if _page >= _pages.size():
		return
	var slot: int = 0
	for piece: Piece in _pages[_page]:
		if piece.show_title:
			fit_child_in_rect(_title_labels[slot], Rect2(0.0, y, size.x, piece.title_px))
			y += piece.title_px + UiScale.dp(title_gap_dp)
		fit_child_in_rect(_body_labels[slot], Rect2(0.0, y, size.x, piece.body_px))
		y += piece.body_px + UiScale.dp(block_gap_dp)
		slot += 1


func _restyle() -> void:
	if _heading_label == null:
		return
	_heading_label.theme_type_variation = heading_variation
	_probe.theme_type_variation = body_variation
	_title_probe.theme_type_variation = title_variation
	for label: Label in _title_labels:
		label.theme_type_variation = title_variation
	for label: Label in _body_labels:
		label.theme_type_variation = body_variation
	_replan()


func _make_label(variation: StringName = &"") -> Label:
	var label: Label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_FILL  # From the top of its slot: a label is centred else,
	# and a cut that ends in a line break makes it a line taller, over the title above it.
	if variation != &"":
		label.theme_type_variation = variation
	add_child(label)
	return label


## Plans the pages from the room and the text. Runs on a change, never per frame.
func _replan() -> void:
	if not is_inside_tree() or _room.x <= 0.0:
		return
	var room_y: float = maxf(_room.y - reserved_px, 0.0)
	_heading_label.text = heading.to_upper()
	_heading_label.visible = not heading.is_empty()
	_heading_px = _measure(_heading_label, _heading_label.text).y
	var left: float = room_y
	if _heading_label.visible:
		left -= _heading_px + UiScale.dp(block_gap_dp)
	_pages = _flow(maxf(left, 0.0))
	var most: int = 0
	for page_pieces: Array in _pages:
		most = maxi(most, page_pieces.size())
	while _title_labels.size() < most:
		_title_labels.append(_make_label(title_variation))
		_body_labels.append(_make_label(body_variation))
	_page = _page_of(_first_block, _first_char)  # The anchor stays, so turns never drift.
	_show()  # It emits page_changed.


## Puts the labels' texts and visibility on the open page and refreshes the minimum height.
func _show() -> void:
	var slot: int = 0
	var used: float = 0.0
	if _heading_label.visible:
		used = _heading_px + UiScale.dp(block_gap_dp)
	if _page < _pages.size():
		for piece: Piece in _pages[_page]:
			var block: Block = _blocks[piece.block]
			_title_labels[slot].visible = piece.show_title
			_title_labels[slot].text = block.title.to_upper()
			_body_labels[slot].visible = true
			_body_labels[slot].text = _display(block.body, piece)
			_body_labels[slot].tab_stops = [UiScale.dp(BULLET_DP)]
			used += piece.body_px + UiScale.dp(block_gap_dp)
			if piece.show_title:
				used += piece.title_px + UiScale.dp(title_gap_dp)
			slot += 1
		used -= UiScale.dp(block_gap_dp)
	for i: int in range(slot, _body_labels.size()):
		_title_labels[i].visible = false
		_body_labels[i].visible = false
	_used_px = maxf(used, 0.0)
	update_minimum_size()
	queue_sort()
	page_changed.emit(_page, pages())


func _remember_first() -> void:
	if _page < _pages.size() and not _pages[_page].is_empty():
		var piece: Piece = _pages[_page][0]
		_first_block = piece.block
		_first_char = piece.start


## The page whose pieces hold the character `at` of `block`.
func _page_of(block: int, at: int) -> int:
	for i: int in _pages.size():
		for piece: Piece in _pages[i]:
			if piece.block == block and _holds(piece, at):
				return i
	return 0


## Whether `piece` holds character `at`. Pieces of one block are contiguous ([s, X) then [X, e)),
## so the end is exclusive: a cut's first character belongs to the continuation. Only an empty
## block (start == end) holds its own start.
static func _holds(piece: Piece, at: int) -> bool:
	if piece.start == piece.end:
		return at == piece.start
	return piece.start <= at and at < piece.end


## The page plan for `room_y` px: the break rules above.
func _flow(room_y: float) -> Array[Array]:
	var out: Array[Array] = []
	var page_pieces: Array[Piece] = []
	var used: float = 0.0
	var gap: float = UiScale.dp(block_gap_dp)
	var title_gap: float = UiScale.dp(title_gap_dp)
	for b: int in _blocks.size():
		var block: Block = _blocks[b]
		var title_px: float = 0.0
		if not block.title.is_empty():
			title_px = _measure(_title_probe, block.title.to_upper()).y + title_gap
		var lines: Array[Vector2i] = _lines(block.body)
		var line_px: float = _line_px()
		var at: int = 0  # The first line of the block not yet placed.
		var first_piece: bool = true
		while at < lines.size() or first_piece:
			var lead: float = title_px if first_piece else 0.0
			var fit: int = lines.size() - at
			var whole: float = lead + _lines_px(fit, line_px)
			var room_left: float = room_y - used - (gap if not page_pieces.is_empty() else 0.0)
			if whole > room_left and not page_pieces.is_empty():
				# One page holds the rest of the block: break before it. Otherwise cut it here
				# when its title keeps a few lines, else break first.
				var cut: int = _lines_that_fit(room_left - lead, line_px)
				if whole <= room_y or cut < mini(MIN_START_LINES, fit):
					out.append(page_pieces)
					page_pieces = []
					used = 0.0
					continue
			room_left = room_y - used - (gap if not page_pieces.is_empty() else 0.0)
			var take: int = fit
			if lead + _lines_px(fit, line_px) > room_left:
				take = clampi(_lines_that_fit(room_left - lead, line_px), 1, fit)
			var piece: Piece = Piece.new()
			piece.block = b
			piece.show_title = first_piece and not block.title.is_empty()
			piece.title_px = maxf(title_px - title_gap, 0.0) if piece.show_title else 0.0
			piece.start = lines[at].x if at < lines.size() else 0
			piece.end = lines[at + take - 1].y if take > 0 else 0
			piece.lines = lines.slice(at, at + take)
			piece.body_px = _lines_px(take, line_px)
			used += (gap if not page_pieces.is_empty() else 0.0) + piece.body_px
			if piece.show_title:
				used += title_px
			page_pieces.append(piece)
			at += take
			first_piece = false
			if at < lines.size():  # The rest of a block taller than the page: a new page.
				out.append(page_pieces)
				page_pieces = []
				used = 0.0
	if not page_pieces.is_empty():
		out.append(page_pieces)
	return out


## The wrapped lines of `text` at the room's width, as character ranges.
func _lines(text: String) -> Array[Vector2i]:
	if not text.contains(BULLET):
		return _wrapped(text, _room.x, 0)
	var out: Array[Vector2i] = []
	var at: int = 0
	for part: String in text.split("\n"):
		if part.begins_with(BULLET):
			var inner: float = _room.x - ceilf(UiScale.dp(BULLET_DP)) - 1.0
			var item: Array[Vector2i] = _wrapped(
				part.trim_prefix(BULLET), inner, at + BULLET.length()
			)
			item[0].x = at  # The bullet belongs to the item's first line.
			out.append_array(item)
		else:
			out.append_array(_wrapped(part, _room.x, at))
		at += part.length() + 1
	return out


## The lines of `text` wrapped at `width`, as character ranges from `offset`.
func _wrapped(text: String, width: float, offset: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	_set_paragraph(_probe, text, width)
	for i: int in _para.get_line_count():
		out.append(_para.get_line_range(i) + Vector2i(offset, offset))
	return out


## The body's text of `piece` as its label shows it. A body with a list is set line by line, each
## line of an item behind a tab.
func _display(body: String, piece: Piece) -> String:
	if not body.contains(BULLET):
		return body.substr(piece.start, piece.end - piece.start)
	var shown: PackedStringArray = []
	for line: Vector2i in piece.lines:
		var text: String = body.substr(line.x, line.y - line.x).strip_edges()
		var begins: int = body.rfind("\n", line.x - 1) + 1 if line.x > 0 else 0
		if body.substr(begins, BULLET.length()) != BULLET:
			shown.append(text)
		elif line.x == begins:
			shown.append(
				BULLET.strip_edges() + "\t" + text.trim_prefix(BULLET.strip_edges()).strip_edges()
			)
		else:
			shown.append("\t" + text)
	return "\n".join(shown)


func _set_paragraph(probe: Label, text: String, width: float = _room.x) -> void:
	_para.clear()
	_para.break_flags = WRAP_FLAGS
	_para.width = width
	_para.add_string(text, probe.get_theme_font("font"), probe.get_theme_font_size("font_size"))


## The wrapped size of `text` as `probe` labels draw it: the paragraph's width and its lines at the
## label's own line height (the paragraph's own height is a pixel or two short on every line).
func _measure(probe: Label, text: String) -> Vector2:
	_set_paragraph(probe, text)
	var font: Font = probe.get_theme_font("font")
	var line: float = (
		font.get_height(probe.get_theme_font_size("font_size"))
		+ float(probe.get_theme_constant("line_spacing"))
	)
	return Vector2(_para.get_size().x, float(_para.get_line_count()) * line)


func _line_px() -> float:
	var font: Font = _probe.get_theme_font("font")
	var size_px: int = _probe.get_theme_font_size("font_size")
	return font.get_height(size_px) + float(_probe.get_theme_constant("line_spacing"))


func _lines_px(count: int, line_px: float) -> float:
	return float(count) * line_px


func _lines_that_fit(room_px: float, line_px: float) -> int:
	return maxi(floori(room_px / maxf(line_px, 1.0)), 0)


func _reserved_changed() -> void:
	_replan()
