class_name MenuScreen
extends Control
## One screen of the menu stack (ADR 0043 section 3): an opaque backdrop, the safe area, one column
## the width of the short side of the safe rect inside a scroll (a window too short for it
## scrolls), and the foot `AdBannerSlot`. Subclasses add their rows to `column` in `_ready` after
## `super()`; the buttons they add through `add_button` are at least 48 dp. The look is the theme's
## (the stack carries `theme.tres`, `HudTheme` scales it to dp). A touch goes no further.
## `use_pager` shows the pager `\u2039 n / N \u203a` in the footer (ADR 0066 section 6); a screen
## with a `PagedList` calls `bind_pager`, which feeds the list its room and wires the two together.
## Below the floor (ADR 0066 section 10: the safe rect under 360 dp on its short side) in a web
## browser tab, a screen that still scrolls shows `scroll_cue`: a fade and a "more" chevron at the
## foot of the scroll while there is more below. At and above the floor, and in the app, never.
## The frame is the safe rect exactly: the slot's bottom edge is the safe rect's bottom (the real
## banner is drawn there), and the gap round the column is inside the scroll.
## The back link stands in the fixed top bar above the scroll (P897, Michael 2026-12-14: at the
## foot it was missed): the amber chevron and the name of the screen it returns to. A screen with
## a title row at the top of a pane shares it with the link (`share_top_row`: the link at the left,
## the title right of it) and the bar hides, so it costs no height there; where the two do not fit
## side by side, or below the floor in a web tab where the page scrolls even so, the link stays in
## the bar. The footer
## bar keeps the pager, the hint and what a screen adds to `footer_row` (START), and shows only
## while one of them does.

## The pager's buttons (named for the fit guard, which presses PagerNext to the last page) turn by
## one: -1 for ‹, +1 for ›. A screen that pages its own content listens to this.
signal page_turn(step: int)

const GAP_DP: float = 12.0
const PIN_FRAMES: int = 3  ## The frames a page settles before its length pins the back link.
const BUTTON_DP: Vector2 = Vector2(0.0, 48.0)
const FLOOR_DP: float = 360.0  ## The short side of the safe rect at the smallest supported phone.
const TABLET_DP: float = 600.0  ## From this safe short side a column narrower than its room centres.
const CUE_DP: float = 48.0
const CUE_ICON_DP: float = 32.0  ## The chevron, low in the fade, clear of the row text above.
const CUE_VARIATION: StringName = &"MenuScrollCue"
const CUE_ART: String = "res://assets/art/svg/icons/glyph_chevron.svg"
const BACK_ICON_DP: float = 22.0  ## The back link's chevron, inside the link's 34 dp left margin.
const BACK_INK: StringName = &"money"  ## The menu's amber (HudTokens), the chevron's colour.

## The opaque colour behind the column; the stack gives it (from the scene).
var backdrop_color: Color
## The stack draws a picture under every screen, so the screen adds no colour of its own.
var see_through: bool = false
var column: VBoxContainer
var scroll: ScrollContainer
var slot: AdBannerSlot
## True: the column sits at the top left of the scroll, not centred (the main menu's, P664).
var top_left: bool = false
## The fixed top bar (P897): outside the scroll, above it, hidden until a screen calls
## `use_footer`. Its row holds the back link unless a screen's title row took it (`share_top_row`).
var top_bar: MarginContainer
var top_row: HBoxContainer
var back_link: Button
## The fixed footer bar (P672a): outside the scroll, under it. It shows while something in
## `footer_row` shows (the pager, a hint with words, a screen's START).
var footer: PanelContainer
var footer_row: HBoxContainer
var hint_label: Label
## The footer's pager (`use_pager`): the box, its two buttons and the "n / N" word.
var pager: HBoxContainer
var pager_prev: Button
var pager_next: Button
var pager_label: Label
## The fallback's fade and chevron at the foot of the scroll; shown only by `_update_cue`.
var scroll_cue: Control

## Between the footer's plate and its row: the right margin that ends the row where the column's
## rows end (NS22's look pass, Michael 2026-12-16: the right-aligned hint stood closer to the edge).
var _footer_pad: MarginContainer
var _frame: MarginContainer
var _gap: MarginContainer
var _footer_on: bool = false
var _back_name: String = ""
var _pin_size: Vector2 = Vector2(-1.0, -1.0)  ## The window size `_pinned` was measured for.
var _pinned: bool = false
var _paged: PagedView
var _chevron: TextureRect
var _shared: Control
var _shared_home: Node
var _shared_index: int = 0
var _shared_wrap: TextServer.AutowrapMode = TextServer.AUTOWRAP_OFF
var _title_row: HBoxContainer
var _link_word: String = ""
## True while the link in a title row shows its chevron alone (its name does not fit beside the
## title); its accessible name still says where it goes.
var _compact: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not see_through:
		var backdrop: ColorRect = ColorRect.new()
		backdrop.name = &"Backdrop"
		backdrop.color = backdrop_color
		backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(backdrop)
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame = MarginContainer.new()
	_frame.name = &"Frame"
	add_child(_frame)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	_frame.add_child(rows)
	_build_top_bar(rows)
	scroll = TouchScroll.new()
	scroll.name = &"Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(scroll)
	_gap = MarginContainer.new()
	_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_gap)
	var centre: Container = VBoxContainer.new() if top_left else CenterContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gap.add_child(centre)
	column = VBoxContainer.new()
	column.name = &"Column"
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	centre.add_child(column)
	_build_footer(rows)
	slot = AdBannerSlot.new()
	slot.name = &"AdBannerSlot"
	rows.add_child(slot)  # Last: nothing is below it.
	_build_cue()
	get_viewport().size_changed.connect(_apply)
	_apply()


## True below the floor: the safe rect's short side (the height sideways, the width upright, as
## `UiScale.is_portrait_size` says) is under 360 dp. A cutout never makes it so (it takes the
## other side).
func below_floor() -> bool:
	return is_below_floor(get_viewport())


## The same test for any node's viewport (`WebFullscreen` asks it on the battle screen too).
static func is_below_floor(viewport: Viewport) -> bool:
	var safe: Rect2 = UiScale.safe_rect_base()
	var upright: bool = UiScale.is_portrait_size(Vector2i(viewport.get_visible_rect().size))
	return (safe.size.x if upright else safe.size.y) < UiScale.dp(FLOOR_DP) - 1.0


func _build_cue() -> void:
	scroll_cue = Control.new()
	scroll_cue.name = &"ScrollCue"
	scroll_cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll_cue.visible = false
	add_child(scroll_cue)
	var fade: TextureRect = TextureRect.new()
	var gradient: Gradient = Gradient.new()
	gradient.colors = PackedColorArray(
		[
			scroll_cue.get_theme_color(&"fade_clear", CUE_VARIATION),
			scroll_cue.get_theme_color(&"fade_full", CUE_VARIATION)
		]
	)
	var ramp: GradientTexture2D = GradientTexture2D.new()
	ramp.gradient = gradient
	ramp.fill_from = Vector2(0.0, 0.0)
	ramp.fill_to = Vector2(0.0, 1.0)
	fade.texture = ramp
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll_cue.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var more: TextureRect = TextureRect.new()
	more.texture = load(CUE_ART) as Texture2D
	more.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	more.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	more.rotation = PI / 2.0  # Points down.
	scroll_cue.add_child(more)
	var icon: float = UiScale.dp(CUE_ICON_DP)
	more.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	more.custom_minimum_size = Vector2(icon, icon)
	more.offset_left = -icon / 2.0
	more.offset_right = icon / 2.0
	more.offset_top = -icon
	more.offset_bottom = 0.0
	more.pivot_offset = Vector2(icon, icon) / 2.0
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	bar.changed.connect(_update_cue)
	bar.value_changed.connect(func(_value: float) -> void: _update_cue())
	scroll.resized.connect(_update_cue)


## Shows the cue while the scroll has more below, below the floor, in a web tab.
func _update_cue() -> void:
	if scroll_cue == null:
		return
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	var more: bool = bar.max_value - bar.page - bar.value > 1.0
	scroll_cue.visible = more and UiScale.current().os_name == "Web" and below_floor()
	if scroll_cue.visible:
		var high: float = UiScale.dp(CUE_DP)
		scroll_cue.size = Vector2(scroll.size.x, high)
		scroll_cue.position = scroll.global_position - global_position
		scroll_cue.position.y += scroll.size.y - high


## The widest the column can be: the safe width inside the gaps, less the scroll bar's width.
func column_room_px() -> float:
	var inside: Rect2 = SafeAreaMargin.rect_inside(get_viewport().get_visible_rect(), GAP_DP)
	return maxf(inside.size.x - scroll.get_v_scroll_bar().get_combined_minimum_size().x, 0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:
		_apply()  # A screen back from under another one lays itself out for the screen it is on.
		_refresh_footer.call_deferred()  # The stack lists a pushed screen only after its _ready.


## Virtual. The name the back link of the screen above shows, after its chevron.
func screen_name() -> String:
	return ""


## Shows the top bar with the back link to the screen below (P672a: the web has no back event)
## and an optional hint in the footer bar. The root screen never calls it.
func use_footer(hint: String = "") -> void:
	_footer_on = true
	hint_label.text = hint
	top_bar.visible = not link_in_title_row()
	_refresh_footer()
	_fit_footer()


## The link reads this name instead of the screen below's (a screen that closes an inner view
## first, such as a section of How to play, names the list it returns to). "" goes back to the rule.
func set_back_name(name_text: String) -> void:
	_back_name = name_text
	_refresh_footer()


## Virtual. Back (the Android button, ADR 0043 section 4) asks the screen first: true means the
## screen used it (it closed a sub-state), false lets the stack pop.
func on_back() -> bool:
	return false


## The top bar: the back link at the column's left edge (the chevron starts where the column does).
func _build_top_bar(rows: VBoxContainer) -> void:
	top_bar = MarginContainer.new()
	top_bar.name = &"TopBar"
	top_bar.visible = false
	rows.add_child(top_bar)
	top_row = HBoxContainer.new()
	top_row.name = &"TopRow"
	top_bar.add_child(top_row)
	back_link = Button.new()
	back_link.name = &"BackLink"
	back_link.theme_type_variation = &"MenuBackLink"
	back_link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	back_link.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_link.set_meta(&"ui_cue", &"ui_back")
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = Vector2(48.0, 48.0)
	back_link.add_child(floor_dp)
	back_link.pressed.connect(_go_back)
	back_link.minimum_size_changed.connect(_place_shared, CONNECT_DEFERRED)  # Its name changed.
	top_row.add_child(back_link)
	var chevron: TextureRect = TextureRect.new()
	chevron.name = &"BackChevron"
	chevron.texture = load(CUE_ART) as Texture2D
	chevron.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chevron.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chevron.flip_h = true  # Points left: back.
	back_link.add_child(chevron)
	chevron.modulate = chevron.get_theme_color(BACK_INK, &"HudTokens")  # In the tree: the theme's.
	var icon: float = UiScale.dp(BACK_ICON_DP)
	chevron.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	chevron.offset_left = UiScale.dp(4.0)
	chevron.offset_right = UiScale.dp(4.0) + icon
	_chevron = chevron


func _build_footer(rows: VBoxContainer) -> void:
	footer = PanelContainer.new()
	footer.name = &"Footer"
	footer.theme_type_variation = &"MenuFooter"
	footer.visible = false
	rows.add_child(footer)
	footer_row = HBoxContainer.new()
	footer_row.child_entered_tree.connect(_watch_footer_child)
	_footer_pad = MarginContainer.new()
	_footer_pad.name = &"FooterPad"
	footer.add_child(_footer_pad)
	_footer_pad.add_child(footer_row)
	var row: HBoxContainer = footer_row
	pager = HBoxContainer.new()
	pager.name = &"Pager"
	pager.visible = false
	pager.add_theme_constant_override("separation", 0)
	row.add_child(pager)
	pager_prev = _pager_button(&"PagerPrev", "\u2039", -1)
	pager_label = Label.new()
	pager_label.name = &"PagerLabel"
	pager_label.theme_type_variation = &"MenuFooterHint"
	pager_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pager.add_child(pager_label)
	pager_next = _pager_button(&"PagerNext", "\u203a", 1)
	hint_label = Label.new()
	hint_label.name = &"Hint"
	hint_label.theme_type_variation = &"MenuFooterHint"
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(hint_label)


func _pager_button(button_name: StringName, glyph: String, step: int) -> Button:
	var button: Button = Button.new()
	button.name = button_name
	button.theme_type_variation = &"MenuPagerButton"
	button.text = glyph
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = Vector2(48.0, 48.0)
	button.add_child(floor_dp)
	button.pressed.connect(func() -> void: page_turn.emit(step))
	pager.add_child(button)
	return button


## The screen's title row (`control`, the first row of its pane) takes the back link at its left
## wherever both fit the pane's width side by side; then the top bar hides and costs no height.
## Where they do not fit, the link stays in the top bar over the screen. Returns `control`.
func share_top_row(control: Control) -> Control:
	_shared = control
	_shared_home = control.get_parent()
	_shared_index = control.get_index()
	if control is Label:
		_shared_wrap = (control as Label).autowrap_mode
	_title_row = HBoxContainer.new()
	_title_row.name = &"TitleRow"
	_shared_home.add_child(_title_row)
	_shared_home.move_child(_title_row, _shared_index)
	control.reparent(_title_row, false)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # A wrapping title keeps the row's width.
	_place_shared()
	return control


## The height the row of `control` takes in its pane with the gap under it (the title row, at
## least the link's 48 dp, while the link stands in it).
func column_px(control: Control) -> float:
	var high: float = control.get_combined_minimum_size().y
	if control == _shared and link_in_title_row():  # The row's own cache updates a frame late.
		high = maxf(high, back_link.get_combined_minimum_size().y)
	return high + float(column.get_theme_constant(&"separation"))


## True while the back link stands in a screen's title row (`share_top_row`), not the top bar.
func link_in_title_row() -> bool:
	return _title_row != null and back_link.get_parent() == _title_row


func _place_shared() -> void:
	if _shared == null or not is_inside_tree():
		return
	var home: Control = _shared_home as Control
	var room: float = home.custom_minimum_size.x if home != null else 0.0
	if room <= 0.0:
		room = column_room_px()
	var gap: float = UiScale.dp(GAP_DP)
	var tabs: MenuTabs = _shared as MenuTabs
	if tabs != null:  # Measured at the full room, as `LicencesScreen` does.
		tabs.room_px = room
		tabs.select(tabs.selected, false)
	var title_px: float = _one_line_width(_shared)
	# A page that scrolls even with the link in its title row (below the floor in a web tab, the
	# only place a menu may scroll) keeps the link in the fixed bar: the web has no back event, so
	# a page scrolled to its end must still show it (P672a). Measured first, so the bar never makes
	# the scroll it is there to survive.
	var pinned: bool = _pinned_for(get_viewport().get_visible_rect().size)
	var beside: bool = not pinned and _link_px(_link_word) + gap + title_px <= room
	var compact: bool = not pinned and not beside and _link_px("") + gap + title_px <= room
	beside = beside or compact
	if tabs != null and beside:  # The tabs fit what the link leaves.
		tabs.room_px = room - _link_px("" if compact else _link_word) - gap
		tabs.select(tabs.selected, false)
	if compact != _compact:
		_compact = compact
		_show_link_word()
	var label: Label = _shared as Label
	_title_row.add_theme_constant_override("separation", roundi(gap))
	if beside and back_link.get_parent() != _title_row:
		back_link.reparent(_title_row, false)
		_title_row.move_child(back_link, 0)
	elif not beside and back_link.get_parent() != top_row:
		back_link.reparent(top_row, false)
	if label != null:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF if beside else _shared_wrap
	top_bar.visible = _footer_on and not beside


## Whether the link is pinned to the bar in a window of `size`. Below the floor in a web tab the
## page is measured once per size, a few frames after it is laid out with the link in its row
## (`_judge_pin`), and the answer holds until the size changes: a screen that fits its content to
## the room (MapSelect's picture) would otherwise flip the link between the two every frame.
func _pinned_for(size: Vector2) -> bool:
	if UiScale.current().os_name != "Web" or not below_floor():
		_pin_size = Vector2(-1.0, -1.0)
		return false
	if size != _pin_size:
		_pin_size = size
		_pinned = false
		_judge_pin(size)
	return _pinned


func _judge_pin(size: Vector2, frames: int = PIN_FRAMES) -> void:
	if not is_inside_tree() or size != _pin_size:
		return
	if frames > 0:  # A one-shot hook on the tree: it goes with this screen if it is freed.
		get_tree().process_frame.connect(_judge_pin.bind(size, frames - 1), CONNECT_ONE_SHOT)
		return
	_pinned = _scrolls_with_link_in_row()
	if _pinned:
		_apply()  # The bar takes room: the screen lays itself out again, as after a resize.


## Whether the page is taller than its scroll with the link in the title row: the room then is the
## scroll's and, while the link stands in the bar, the bar's height too.
func _scrolls_with_link_in_row() -> bool:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	var room: float = scroll.size.y
	if top_bar.visible and not link_in_title_row():
		room += top_bar.size.y
	return bar.max_value > room + 1.0


## The link's width with `word` on it: its margins (the chevron's on the left) and the word, at
## least the 48 dp target.
func _link_px(word: String) -> float:
	var font: Font = back_link.get_theme_font(&"font")
	var size: int = back_link.get_theme_font_size(&"font_size")
	var text_px: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	var margins: float = back_link.get_theme_stylebox(&"normal").get_minimum_size().x
	return maxf(margins + text_px, UiScale.dp(48.0))


## The name on the link, or none while `_compact` (the chevron then sits in the middle of the
## 48 dp target).
func _show_link_word() -> void:
	back_link.text = "" if _compact else _link_word
	var icon: float = UiScale.dp(BACK_ICON_DP)
	var left: float = (UiScale.dp(48.0) - icon) / 2.0 if _compact else UiScale.dp(4.0)
	_chevron.offset_left = left
	_chevron.offset_right = left + icon


## A label's width on one line (a wrapping label's minimum is near 0); any other control's minimum.
static func _one_line_width(control: Control) -> float:
	var label: Label = control as Label
	if label == null:
		return control.get_combined_minimum_size().x
	var font: Font = label.get_theme_font(&"font")
	var size: int = label.get_theme_font_size(&"font_size")
	var text_px: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	return text_px + label.get_theme_stylebox(&"normal").get_minimum_size().x


func _watch_footer_child(child: Node) -> void:
	var control: Control = child as Control
	if control != null and not control.visibility_changed.is_connected(_fit_footer):
		control.visibility_changed.connect(_fit_footer)
	_fit_footer.call_deferred()


## A screen with a top bar shows the footer bar only while something in it shows: the pager, a
## hint with words, or what the screen added (START). The main menu runs its own footer.
func _fit_footer() -> void:
	if _footer_on and footer != null:
		footer.visible = _footer_holds(true)


## Whether something in the footer row shows: a hint counts only with words, the pager only when
## `with_pager`.
func _footer_holds(with_pager: bool) -> bool:
	for child: Node in footer_row.get_children():
		var control: Control = child as Control
		if control == null or not control.visible or (control == pager and not with_pager):
			continue
		if control == hint_label and hint_label.text.is_empty():
			continue
		return true
	return false


## The footer bar's height while it shows: a 48 dp row and its panel's edge.
func _footer_px() -> float:
	return UiScale.dp(48.0) + footer.get_theme_stylebox(&"panel").get_minimum_size().y


## Shows the pager in the footer bar, at its left (the footer comes on with it). The
## label and the two ends follow `show_page`; until a screen calls it the pager reads 1 / 1.
func use_pager() -> void:
	if not _footer_on:
		use_footer()
	pager.visible = true
	show_page(0, 1)


## The pager reads "page + 1 / pages" and ‹ and › are disabled at the first and the last page.
func show_page(page: int, pages: int) -> void:
	pager_label.text = " %d / %d " % [page + 1, pages]
	pager_prev.disabled = page <= 0
	pager_next.disabled = page >= pages - 1


## The screen's `list` is paged by the pager: the list gets this screen's room now, on every
## resize and turn, and the pager's buttons turn it. `reserved_px` is what the screen puts above
## or below the list inside the room (its title, a row of tabs).
func bind_pager(list: PagedView, reserved_px: float = 0.0) -> void:
	if is_instance_valid(_paged) and _paged != list:  # A re-bind lets go of the old body first.
		page_turn.disconnect(_paged.go)
		_paged.page_changed.disconnect(show_page)
	_paged = list
	list.reserved_px = reserved_px
	use_pager()
	if not page_turn.is_connected(list.go):
		page_turn.connect(list.go)
	if not list.page_changed.is_connected(show_page):
		list.page_changed.connect(show_page)
	if not scroll.resized.is_connected(_feed_room):
		scroll.resized.connect(_feed_room)
	_feed_room()


## The room a list may fill: the safe width inside the gaps and the scroll's height inside them.
func page_room_px() -> Vector2:
	var gap: float = UiScale.dp(GAP_DP)
	return Vector2(column_room_px(), maxf(scroll.size.y - 2.0 * gap, 0.0))


## The list first gets the room it would have without the footer bar; when the bar must show all
## the same (the screen keeps its pager on, or the bar holds a hint or START), the bar's height
## comes off. So a list that fits once the pager hides is not paged for a bar that then goes
## (P897: the back link left the bar, which may now be empty).
func _feed_room() -> void:
	if is_instance_valid(_paged):
		var room: Vector2 = page_room_px()
		var bar: float = _footer_px()
		if footer.visible:
			room.y += bar
		_paged.set_room(room)
		if pager.visible or _footer_holds(false):
			room.y -= bar
			_paged.set_room(room)
		column.custom_minimum_size.x = maxf(
			column.custom_minimum_size.x, _paged.get_minimum_size().x
		)


## The link's words: the override, else the screen below's `screen_name()`, else BACK (the first
## screen of a stack, such as Settings over the pause menu).
func _refresh_footer() -> void:
	if not _footer_on or back_link == null:
		return
	var name_text: String = _back_name
	if name_text.is_empty():
		var stack: MenuStack = get_parent() as MenuStack
		var below: MenuScreen = stack.screen_below(self) if stack != null else null
		name_text = below.screen_name() if below != null else ""
	if name_text.is_empty():
		name_text = tr("BACK")
	_link_word = name_text.to_upper()
	back_link.accessibility_name = tr(MenuText.BACK_TO) % _link_word
	_show_link_word()
	_place_shared()


## Pressed back link: the stack's `back()`, so `on_back()` rules still hold.
func _go_back() -> void:
	var stack: MenuStack = get_parent() as MenuStack
	if stack != null:
		stack.back()


## A MenuItem (P662) of at least 48 dp calling `action`; `text` is upper case (no case property).
func add_button(text: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"MenuItem"
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = BUTTON_DP
	button.add_child(floor_dp)
	button.pressed.connect(action)
	column.add_child(button)
	return button


## The margins follow `SafeAreaMargin`'s rule (each axis takes the larger inset of its two sides,
## recomputed on a resize; the gap round the column is inside the scroll, so its own margin is 0).
## One exception: the bottom is the safe rect's own bottom, so the slot's bottom edge lies on it
## (the real banner is drawn there, ADR 0043 section 8). The column is as wide as the short side of
## the safe rect inside the gaps, so a phone held either way gets one column. The column gives the
## vertical scroll bar's width back, so a long column that scrolls stays inside the safe rect in
## portrait too (a short one that needs no bar is a few px narrower).
func _apply() -> void:
	if _frame == null or not is_inside_tree():
		return
	var full: Rect2 = get_viewport().get_visible_rect()
	var inset: Vector2i = SafeAreaMargin.inset_px(full, 0.0)
	var safe: Rect2 = UiScale.safe_rect_base().intersection(full)
	_frame.add_theme_constant_override("margin_left", inset.x)
	_frame.add_theme_constant_override("margin_right", inset.x)
	_frame.add_theme_constant_override("margin_top", inset.y)
	_frame.add_theme_constant_override("margin_bottom", ceili(maxf(full.end.y - safe.end.y, 0.0)))
	var gap: int = roundi(UiScale.dp(GAP_DP))
	for side: String in ["left", "top", "right", "bottom"]:
		_gap.add_theme_constant_override("margin_" + side, gap)
	top_bar.add_theme_constant_override("margin_left", gap)
	top_bar.add_theme_constant_override("margin_right", gap)
	top_row.add_theme_constant_override("separation", gap)
	_place_shared.call_deferred()  # After the screen's own layout has set its panes' widths.
	column.add_theme_constant_override("separation", gap)
	var inside: Rect2 = SafeAreaMargin.rect_inside(full, GAP_DP)
	var bar_px: float = scroll.get_v_scroll_bar().get_combined_minimum_size().x
	column.custom_minimum_size.x = maxf(minf(inside.size.x, inside.size.y) - bar_px, 0.0)
	# A tablet-class screen (the safe rect's short side at least `TABLET_DP`, Android's own sw600dp)
	# centres a column narrower than its room (a width cap or the short side); a phone keeps it at
	# the left, as before (NS22's look pass, Michael 2026-12-16).
	var short_dp: float = minf(safe.size.x, safe.size.y) / UiScale.base_px_per_dp()
	var tablet: bool = short_dp >= TABLET_DP
	column.size_flags_horizontal = SIZE_SHRINK_CENTER if tablet else SIZE_SHRINK_BEGIN
	var plate: float = footer.get_theme_stylebox(&"panel").get_margin(SIDE_RIGHT)
	_footer_pad.add_theme_constant_override("margin_right", maxi(roundi(gap + bar_px - plate), 0))
	_update_cue()
