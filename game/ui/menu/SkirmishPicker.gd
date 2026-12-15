class_name SkirmishPicker
extends MenuScreen
## The picker level of a Skirmish stepper (plan row NS13b, ADR 0066): the stepper's title (SIDE, MAP
## or LEVEL) at the top left over one big picture tile per value on a `PagedList` in `fill` mode,
## the amber back link to SKIRMISH left of the title where both fit (P897). The tiles share the room
## under the title: where the measured width holds more than one column they stand in a row, each
## with its picture on top; with one column they stack, each with its picture at the left. The
## column count is the one whose tiles give the largest square picture among those that keep every
## value on one page (plan row 180b; from the measured room, never from the orientation): an upright
## tablet stacks its three maps as rows. The picture is a square in every layout, so no letterbox
## shows round a square map. More values than fit go onto pages and the footer pager shows only
## above one page, so nothing scrolls. A tile is its picture (a side's emblem and tank on its team
## wash, a map's preview, a level's pips), the name in the caption face and one info line; the whole
## tile is the touch target. The current value is marked by "✓" and an outlined tile (`MenuItemOn`),
## never by colour alone. A value above the player's rank is a disabled tile with its picture dim
## and the lock and "RANK n" over it (the arrows still step to it to look at it). A tap on an open
## tile emits `picked`; the owner (`MapSelect`) sets the stepper and pops. No Command, no sim.
## A picker may also hold a row of `choices` beside its title, or under it where the width does
## not hold both (P698: the map's SIZE, SMALL / MEDIUM / LARGE): one 48 dp button each, the
## current one outlined and marked "✓". A tap emits `chose` and stays on the picker; the owner
## calls `show_choice` and `set_art` to follow it.

signal picked(id: StringName)
signal chose(id: StringName)

const CHECK: String = "✓"
const CHECK_DP: float = 20.0
const LOCK_DP: float = 24.0
const TILE_MIN_DP: float = 120.0  ## The least tile height: below it the tiles go onto pages.
const COLUMN_DP: float = 168.0  ## The least tile width.
const COLUMNS_MAX: int = 3
const PAD_DP: float = 8.0
const PICTURE_MIN_DP: float = 56.0
const PICTURE_SHARE: float = 0.5  ## Stacked tiles: a square picture's most share of the width.
## One column of rows is taken unless the width's columns give a picture more than this times
## bigger (rows read as a list on an upright screen, Michael's choice).
const ROWS_BIAS: float = 1.25
const LEVEL_SHARE: float = 0.4  ## Stacked tiles: a level's pips' share of the tile's width
const LEVEL_MAX_DP: float = 200.0  ## ... and its cap.
const INFO_LINES_MAX: int = 2  ## The info line wraps to two lines at most.
const DIM_ALPHA: float = 0.35  ## The picture of a locked tile.
const DIM_NAME_ALPHA: float = 0.6  ## The name of a locked tile.
const WASH_ALPHA: float = 0.55  ## The team wash behind a side.
const EMBLEM_AT: Rect2 = Rect2(0.02, 0.03, 0.74, 0.94)  ## Where a side's two pictures stand.
const ICON_AT: Rect2 = Rect2(0.38, 0.38, 0.62, 0.62)
const WHOLE: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)


## Three chevrons, `lit` of them filled in the accent and the rest only outlined (a count by
## shape, not by colour alone): the difficulty mark of a level.
class Pips:
	extends Control
	const TOTAL: int = 3
	var lit: int = 0

	func _draw() -> void:
		var on: Color = get_theme_color(&"font_color", &"MenuEyebrow")
		var off: Color = get_theme_color(&"font_color", &"MenuLockNote")
		var wide: float = minf(size.x / float(TOTAL) * 0.8, size.y * 0.5)
		var step: float = wide * 1.25
		var left: float = (size.x - step * float(TOTAL - 1) - wide) / 2.0
		var top: float = (size.y - wide) / 2.0
		for i: int in TOTAL:
			var x: float = left + step * float(i)
			var shape: PackedVector2Array = PackedVector2Array(
				[
					Vector2(x, top + wide),
					Vector2(x + wide / 2.0, top),
					Vector2(x + wide, top + wide),
					Vector2(x + wide / 2.0, top + wide * 0.62)
				]
			)
			if i < lit:
				draw_colored_polygon(shape, on)
			else:
				shape.append(shape[0])
				draw_polyline(shape, off, maxf(wide * 0.08, 1.0))


## One value: its id, word, the "RANK n" note of a locked one ("" when open), its info line, the
## large picture `art` (an emblem or a map's preview), a small `icon` over it, the `team` (an
## index into `WorldSort.TRIADS`, -1 for none) that washes it and tints the emblem, and `pips` (1 to
## 3) for a level.
class Option:
	extends RefCounted
	var id: StringName
	var word: String
	var note: String
	var art: Texture2D
	var info: String = ""
	var icon: Texture2D = null
	var team: int = -1
	var pips: int = 0

	static func make(
		id_in: StringName, word_in: String, note_in: String = "", art_in: Texture2D = null
	) -> Option:
		var made: Option = Option.new()
		made.id = id_in
		made.word = word_in
		made.note = note_in
		made.art = art_in
		return made


var heading: String = ""  ## The title: the stepper's caption.
var help: String = ""  ## The help line under the title ("" for none).
var options: Array[Option] = []
var current: StringName = &""
var choices_caption: String = ""  ## The word before the choices row ("" for none).
var choices: Array[Option] = []  ## The choices row (only `id` and `word` are read); empty: none.
var choice: StringName = &""  ## The current choice.
var choice_buttons: Dictionary[StringName, Button] = {}
var list: PagedList
var cards: Dictionary[StringName, Button] = {}
## Each tile's face (picture and words), shaped by the list's columns, and the labels of the words
## (the name and the info line) that the fit guard measures.
var faces: Dictionary[StringName, BoxContainer] = {}
var words: Array[Label] = []

var _title: Label
var _help: Label
## The longest word and the check: the room a picture at the left leaves the name.
var _name_room_px: float = 0.0
var _head: VBoxContainer  ## With choices: the title's line, and the choices' own line when needed.
var _line: HBoxContainer
var _choices: HBoxContainer
var _arts: Dictionary[StringName, TextureRect] = {}


func _ready() -> void:
	top_left = true
	super()
	_title = Label.new()
	_title.text = heading
	_title.theme_type_variation = &"CapsTitle"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if choices.is_empty():
		column.add_child(_title)
	else:
		_build_choices()
	share_top_row(_title if _line == null else _line)  # P897: the back link left of the title.
	if help != "":
		_help = Label.new()
		_help.name = &"Help"
		_help.text = help
		_help.theme_type_variation = &"MenuFooterHint"  # The small muted body face of the hints.
		_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(_help)
	list = PagedList.new()
	list.fill = true
	list.row_dp = TILE_MIN_DP
	list.max_columns = COLUMNS_MAX
	list.column_rule = _best_columns
	column.add_child(list)
	var rows: Array[Control] = []
	for option: Option in options:
		cards[option.id] = _card(option)
		rows.append(cards[option.id])
	list.set_items(rows)
	_fit_columns()
	use_footer()
	bind_pager(list, _reserved_px())
	list.page_changed.connect(_on_page_changed)
	_on_page_changed(list.page(), list.pages())


func screen_name() -> String:
	return heading


func _reserved_px() -> float:
	var reserved: float = column_px(_title if _line == null else _line)  # With the back link.
	if _head != null and _choices.get_parent() == _head:
		reserved += _choices.get_combined_minimum_size().y + UiScale.dp(GAP_DP)
	if _help != null:
		# The wrapped height at the column's width, so a second line is paid for too.
		var font: Font = _help.get_theme_font("font")
		var size: int = _help.get_theme_font_size("font_size")
		var wrapped: Vector2 = font.get_multiline_string_size(
			_help.text, HORIZONTAL_ALIGNMENT_LEFT, maxf(column_room_px(), 1.0), size
		)
		reserved += wrapped.y + UiScale.dp(GAP_DP)
	return reserved


## Marks `id` as the current choice: "✓" and the outline (`MenuItemOn`), never colour alone.
func show_choice(id: StringName) -> void:
	choice = id
	for option: Option in choices:
		var button: Button = choice_buttons[option.id]
		var on: bool = option.id == choice
		button.theme_type_variation = &"MenuItemOn" if on else &"MenuItem"
		button.text = ("%s %s" % [CHECK, option.word]) if on else option.word


## Swaps the picture of tile `id` (a map's preview after the size changed).
func set_art(id: StringName, texture: Texture2D) -> void:
	if _arts.has(id):
		_arts[id].texture = texture


## The title and the choices share the top line where the width holds both (the tiles keep their
## height on the smallest phone sideways); else the choices take their own line under the title.
func _build_choices() -> void:
	_head = VBoxContainer.new()
	_head.name = &"Head"
	column.add_child(_head)
	_line = HBoxContainer.new()
	_head.add_child(_line)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line.add_child(_title)
	_choices = HBoxContainer.new()
	_choices.name = &"Choices"
	_choices.set_meta(&"menu_tabs", true)  # Like a tab bar: on every page, and the fit guard walks it.
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.add_child(_choices)
	if choices_caption != "":
		var caption: Label = Label.new()
		caption.text = choices_caption
		caption.theme_type_variation = &"MenuEyebrow"
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_choices.add_child(caption)
	for option: Option in choices:
		var button: Button = Button.new()
		button.name = StringName("Choice_" + String(option.id))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(chose.emit.bind(option.id))
		_floor(button, BUTTON_DP)
		_choices.add_child(button)
		choice_buttons[option.id] = button
	show_choice(choice)
	_place_choices()


## The choices beside the title when the column's width holds both, else on their own line.
func _place_choices() -> void:
	if _head == null:
		return
	var gap: int = roundi(UiScale.dp(GAP_DP))
	for box: BoxContainer in [_head, _line, _choices]:
		box.add_theme_constant_override("separation", gap)
	var wide: float = (
		_title.get_combined_minimum_size().x + gap + _choices.get_combined_minimum_size().x
	)
	var beside: bool = wide <= column_room_px()
	var parent: Node = _line if beside else _head
	if _choices.get_parent() != parent:
		_choices.get_parent().remove_child(_choices)
		parent.add_child(_choices)


func _apply() -> void:
	super()
	_place_choices()
	if list != null:
		list.reserved_px = _reserved_px()
		_fit_columns()


## A column is at least as wide as the longest word of a tile with its padding, so no word is cut
## (Michael): with less room the list takes fewer columns and more pages.
func _fit_columns() -> void:
	var widest: float = 0.0
	for label: Label in words:
		var font: Font = label.get_theme_font("font")
		var size: int = label.get_theme_font_size("font_size")
		for word: String in label.text.split(" "):
			widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	var chrome: float = 2.0 * UiScale.dp(PAD_DP + 1.0) + UiScale.dp(CHECK_DP + GAP_DP)
	list.min_column_dp = maxf(COLUMN_DP, ceilf((widest + chrome) / UiScale.dp(1.0)))
	_name_room_px = widest + UiScale.dp(CHECK_DP + GAP_DP)


## The column count for the tiles: it compares only two, the width's count (`most`, as before) and
## one column of rows (Michael, 2026-12-15: the picker's tiles as rows), and takes the one with the
## larger square picture, where rows win unless the width's count gives a picture more than
## `ROWS_BIAS` times theirs. A count that the list's own plan (`PagedList.grid_for`) cannot hold on
## one page is never taken; `most` where neither fits (the list pages as before, and with three
## values and `most` 2 that is the 2 + 1 grid it was).
## Several columns stand the picture on top of the name and info lines; one column puts it at the
## left, at most `PICTURE_SHARE` of the tile's width.
func _best_columns(room: Vector2, count: int, most: int) -> int:
	var gap: float = UiScale.dp(GAP_DP)
	var list_gap: float = UiScale.dp(list.gap_dp)
	var pad: float = 2.0 * UiScale.dp(PAD_DP + 1.0)
	var name_px: float = _line_px(&"CapsTitle")
	var info_px: float = _line_px(&"") * INFO_LINES_MAX
	var best: int = most
	var best_side: float = -1.0
	var widest: int = mini(most, maxi(count, 1))
	for cols: int in [widest, 1] if widest > 1 else [1]:
		var rows: int = ceili(float(count) / float(cols))
		# The rows the list itself will plan (`grid_for` floors, with no slack): fewer than needed
		# would send a value to a second page.
		var fit: int = PagedList.grid_for(room, UiScale.dp(TILE_MIN_DP), list_gap, 1.0, 1).y
		if fit < rows:
			continue
		var high: float = (room.y - list_gap * float(rows - 1)) / float(rows)
		var wide: float = (room.x - list_gap * float(cols - 1)) / float(cols) - pad
		var side: float = 0.0
		if cols > 1:  # The picture on top of the name (two lines at most) and the info lines.
			side = minf(wide, high - pad - 2.0 * name_px - info_px - 2.0 * gap)
		else:  # The picture at the left of the name, the info lines under both.
			side = minf(wide * PICTURE_SHARE, high - pad - info_px - gap)
		if cols == 1:
			side *= ROWS_BIAS
		if side > best_side + 0.5:
			best_side = side
			best = cols
	return best


## One line of the label look `look` in this screen's theme.
func _line_px(look: StringName) -> float:
	var probe: Label = Label.new()
	probe.theme_type_variation = look
	add_child(probe)
	var font: Font = probe.get_theme_font("font")
	var height: float = font.get_height(probe.get_theme_font_size("font_size"))
	remove_child(probe)
	probe.free()
	return height


## The footer pager shows only above one page; the pictures stand on top of their words where the
## tiles stand side by side, else at their left.
func _on_page_changed(_page: int, pages: int) -> void:
	pager.visible = pages > 1
	var stood: bool = list.columns() > 1
	for face: BoxContainer in faces.values():
		face.vertical = stood
		(face.get_child(1) as Control).size_flags_vertical = (
			Control.SIZE_SHRINK_BEGIN if stood else Control.SIZE_SHRINK_CENTER
		)
		_shape(face)


## A map's or a side's picture is a square in both layouts, so its square art fills it with no
## letterbox; a level's pips keep the old frame. On top (the tiles side by side) the side is the
## face's width or the height the name and info lines leave, the smaller; at the left (one column)
## it is at most `PICTURE_SHARE` of the face's width, leaves the name its longest word, and takes
## the height the info lines leave. The room is the tile's, not the face's, which the picture's own
## floor would hold open.
func _shape(face: BoxContainer) -> void:
	var frame: Control = face.get_child(0) as Control
	var floor_px: float = UiScale.dp(PICTURE_MIN_DP)
	var body: Control = face.get_parent() as Control
	var card: Control = body.get_parent().get_parent() as Control
	var gap: float = UiScale.dp(GAP_DP)
	var spare: float = card.size.y - 2.0 * UiScale.dp(PAD_DP + 1.0)
	spare -= (body.get_child(1) as Control).get_combined_minimum_size().y + gap
	var square: bool = face.get_meta(&"square", false)
	if face.vertical:
		var head: float = (face.get_child(1) as Control).get_combined_minimum_size().y
		var side: float = maxf(floor_px, floorf(minf(face.size.x, spare - head - gap)))
		frame.size_flags_horizontal = (
			Control.SIZE_SHRINK_CENTER if square else Control.SIZE_EXPAND_FILL
		)
		frame.size_flags_vertical = (
			Control.SIZE_SHRINK_BEGIN if square else Control.SIZE_EXPAND_FILL
		)
		frame.custom_minimum_size = Vector2(side, side) if square else Vector2(floor_px, floor_px)
		return
	var width: float = minf(face.size.x * PICTURE_SHARE, face.size.x - _name_room_px - gap)
	if not square:
		width = minf(face.size.x * LEVEL_SHARE, UiScale.dp(LEVEL_MAX_DP))
	width = maxf(floor_px, floorf(width))
	var height: float = maxf(floor_px, floorf(minf(spare, width)))
	frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.custom_minimum_size = Vector2(height, height) if square else Vector2(width, height)


## The tile: a flat button, the whole touch target, with its face laid over it.
func _card(option: Option) -> Button:
	var card: Button = Button.new()
	card.name = StringName("Card_" + String(option.id))
	card.theme_type_variation = &"MenuItemOn" if option.id == current else &"MenuItem"
	card.disabled = option.note != ""
	if not card.disabled:
		card.pressed.connect(picked.emit.bind(option.id))
	_floor(card, BUTTON_DP)
	var pad: MarginContainer = _keep(MarginContainer.new(), card) as MarginContainer
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "top", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + edge, roundi(UiScale.dp(PAD_DP)))
	var body: VBoxContainer = _keep(VBoxContainer.new(), pad) as VBoxContainer
	body.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	var face: BoxContainer = _keep(BoxContainer.new(), body) as BoxContainer
	face.size_flags_vertical = Control.SIZE_EXPAND_FILL
	face.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	faces[option.id] = face
	face.set_meta(&"square", option.art != null)  # A map or a side: its art is square.
	face.resized.connect(_shape.bind(face))
	card.resized.connect(_shape.bind(face))
	face.add_child(_picture(option, card.disabled))
	var head: HBoxContainer = _keep(HBoxContainer.new(), face) as HBoxContainer
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var check: Label = _label(head, CHECK if option.id == current else "", &"MenuOptionName")
	check.name = &"Check"
	_floor(check, Vector2(CHECK_DP, 0.0))
	var name_label: Label = _label(head, option.word, &"CapsTitle")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var info: Label = _label(body, option.info, &"")  # The body face, as the briefing's hook.
	info.name = &"Info"
	if card.disabled:
		var dim: Color = name_label.modulate
		dim.a = DIM_NAME_ALPHA
		name_label.modulate = dim
	words.append_array([name_label, info])
	return card


## The picture area: the wash, the art, the icon or the pips on a framed stage, dim for a locked
## tile with the lock and its "RANK n" over it.
func _picture(option: Option, locked: bool) -> PanelContainer:
	var frame: PanelContainer = _keep(PanelContainer.new(), null) as PanelContainer
	frame.name = &"Picture"
	frame.theme_type_variation = &"MenuMapPreview"
	frame.custom_minimum_size = Vector2.ONE * UiScale.dp(PICTURE_MIN_DP)  # `_shape` sizes it.
	var stage: Control = _keep(Control.new(), frame)
	stage.name = &"Stage"
	if locked:
		var dim: Color = stage.modulate
		dim.a = DIM_ALPHA
		stage.modulate = dim
	if option.team >= 0:
		var wash: ColorRect = _keep(ColorRect.new(), stage) as ColorRect
		wash.color = MapPreview.triad_colour(option.team, 2, WASH_ALPHA)
		wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if option.art != null:
		var art: TextureRect = _art(stage, option.art, EMBLEM_AT if option.icon != null else WHOLE)
		_arts[option.id] = art
		if option.team >= 0:
			art.modulate = MapPreview.triad_colour(option.team, 0)
	if option.icon != null:
		_art(stage, option.icon, ICON_AT)
	if option.pips > 0:
		var pips: Pips = _keep(Pips.new(), stage) as Pips
		pips.lit = option.pips
		pips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if locked:
		var over: CenterContainer = _keep(CenterContainer.new(), frame) as CenterContainer
		var stack: VBoxContainer = _keep(VBoxContainer.new(), over) as VBoxContainer
		_floor(_art(stack, MenuStepper.LOCK_ART, WHOLE), Vector2.ONE * LOCK_DP)
		var note: Label = _label(stack, option.note, &"MenuOptionName")
		note.name = &"Note"
		note.autowrap_mode = TextServer.AUTOWRAP_OFF  # "RANK 3" is one short line.
	return frame


## `node` takes no touch (the tile is the target) and joins `parent` when there is one.
func _keep(node: Control, parent: Node) -> Control:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(node)
	return node


func _label(parent: Control, text: String, look: StringName) -> Label:
	var label: Label = _keep(Label.new(), parent) as Label
	label.text = text
	label.theme_type_variation = look
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


## A picture, in `at` (fractions of its parent) when the parent is a plain stage.
func _art(parent: Control, texture: Texture2D, at: Rect2) -> TextureRect:
	var art: TextureRect = _keep(TextureRect.new(), parent) as TextureRect
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not parent is Container:
		art.anchor_left = at.position.x
		art.anchor_top = at.position.y
		art.anchor_right = at.end.x
		art.anchor_bottom = at.end.y
	return art


func _floor(control: Control, min_dp: Vector2) -> void:
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = min_dp
	control.add_child(floor_dp)
