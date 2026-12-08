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

## The pager's buttons (named for the fit guard, which presses PagerNext to the last page) turn by
## one: -1 for ‹, +1 for ›. A screen that pages its own content listens to this.
signal page_turn(step: int)

const GAP_DP: float = 12.0
const BUTTON_DP: Vector2 = Vector2(0.0, 48.0)
const FLOOR_DP: float = 360.0  ## The short side of the safe rect at the smallest supported phone.
const CUE_DP: float = 48.0
const CUE_ICON_DP: float = 32.0  ## The chevron, low in the fade, clear of the row text above.
const CUE_VARIATION: StringName = &"MenuScrollCue"
const CUE_ART: String = "res://assets/art/svg/icons/glyph_chevron.svg"

## The opaque colour behind the column; the stack gives it (from the scene).
var backdrop_color: Color
## The stack draws a picture under every screen, so the screen adds no colour of its own.
var see_through: bool = false
var column: VBoxContainer
var scroll: ScrollContainer
var slot: AdBannerSlot
## True: the column sits at the top left of the scroll, not centred (the main menu's, P664).
var top_left: bool = false
## The fixed footer bar (P672a): outside the scroll, hidden until a screen calls `use_footer`.
var footer: PanelContainer
var back_link: Button
var hint_label: Label
## The footer's pager (`use_pager`): the box, its two buttons and the "n / N" word.
var pager: HBoxContainer
var pager_prev: Button
var pager_next: Button
var pager_label: Label
## The fallback's fade and chevron at the foot of the scroll; shown only by `_update_cue`.
var scroll_cue: Control

var _frame: MarginContainer
var _gap: MarginContainer
var _footer_on: bool = false
var _back_name: String = ""
var _paged: PagedView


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


## Virtual. The name the footer's back link of the screen above shows: "‹ " and this.
func screen_name() -> String:
	return ""


## Shows the footer bar with the back link to the screen below (P672a: the web has no back event)
## and an optional hint at its right. The root screen never calls it.
func use_footer(hint: String = "") -> void:
	_footer_on = true
	hint_label.text = hint
	footer.visible = true
	_refresh_footer()


## The link reads this name instead of the screen below's (a screen that closes an inner view
## first, such as a section of How to play, names the list it returns to). "" goes back to the rule.
func set_back_name(name_text: String) -> void:
	_back_name = name_text
	_refresh_footer()


## Virtual. Back (the Android button, ADR 0043 section 4) asks the screen first: true means the
## screen used it (it closed a sub-state), false lets the stack pop.
func on_back() -> bool:
	return false


func _build_footer(rows: VBoxContainer) -> void:
	footer = PanelContainer.new()
	footer.name = &"Footer"
	footer.theme_type_variation = &"MenuFooter"
	footer.visible = false
	rows.add_child(footer)
	var row: HBoxContainer = HBoxContainer.new()
	footer.add_child(row)
	back_link = Button.new()
	back_link.name = &"BackLink"
	back_link.theme_type_variation = &"MenuFooterLink"
	back_link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	back_link.set_meta(&"ui_cue", &"ui_back")
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = Vector2(48.0, 48.0)
	back_link.add_child(floor_dp)
	back_link.pressed.connect(_go_back)
	row.add_child(back_link)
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


## Shows the pager in the footer bar, right of the back link (the footer comes on with it). The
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


func _feed_room() -> void:
	if is_instance_valid(_paged):
		_paged.set_room(page_room_px())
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
	back_link.text = "\u2039 " + name_text.to_upper()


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
	column.add_theme_constant_override("separation", gap)
	var inside: Rect2 = SafeAreaMargin.rect_inside(full, GAP_DP)
	var bar_px: float = scroll.get_v_scroll_bar().get_combined_minimum_size().x
	column.custom_minimum_size.x = maxf(minf(inside.size.x, inside.size.y) - bar_px, 0.0)
	_update_cue()
