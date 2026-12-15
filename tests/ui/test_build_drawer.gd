extends GdUnitTestSuite
## The build drawer (plan P120, ADR 0025 sections 5 and 6) in the main scene: at the six sizes of
## ScreenSizes.ALL with the engine's own metrics and at every profile of both orientations, also
## with a cutout. Sideways a side panel at the right edge, 312 to 420 dp wide and the full safe
## height, its backdrop reaching on to the screen's edge and its content inside the safe rect;
## upright a bottom sheet of the full safe width and half the height (at least 312 dp), moved to
## the nearest whole row of cards and the same on every tab (the P266 follow-up). The close
## button (at the tabs row's end), the tabs (with their names) and the cards are at least 48 dp and
## inside the safe rect (upright the card list runs on to the screen's edge and its last row
## scrolls clear of it, P120i); the cards are as many columns as fit on every tab (three upright
## on the 6-inch phone and at 360 dp, four from about 450 dp), and on the smallest web phone the
## grid scrolls vertically. The slide (`menu_slide_ms`) eases out, ends on its target, can be
## reversed, and a turn ends it; the zone and the top follow it (ADR 0024 section 4). The interim
## places: upright the closed drawer's zone is BUILD's own 64 dp, sideways it is 0. The unfold
## rules are test_build_drawer_triggers'.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const Sw: GDScript = preload("res://tests/ui/support/sidebar_world.gd")
const AtlasCache: GDScript = preload("res://tests/ui/support/atlas_cache.gd")
const CUTOUT_PX: int = 100
const TOLERANCE_PX: float = 1.5
const BASE: Array[String] = [
	"headquarters", "power_plant", "barracks", "refinery", "vehicle_factory"
]
const TABS: Array[String] = ["TabStructures", "TabInfantry", "TabVehicles"]
const NAMES: Array[String] = ["Structures", "Infantry", "Vehicles"]

var _window_size_before: Vector2i
var _main: Node2D
var _sidebar: BuildSidebar
var _told: Array[Vector2] = []  ## (top, height) of each `zone_changed`.


func before() -> void:
	_window_size_before = get_window().size
	AtlasCache.begin()


func after() -> void:
	get_window().size = _window_size_before
	AtlasCache.end(self, 1)


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	HudLayout.bottom_zone_dp = 0.0
	HudLayout.menu_top_px = INF


func before_test() -> void:
	MenuRig.begin()


func test_the_drawer_fills_its_side_or_its_half_and_its_parts_are_inside_the_safe_rect() -> void:
	for screen: Dictionary in _screens():
		await _open(screen["size"], screen["metrics"])
		var why: String = str(screen["label"])
		var full: Rect2 = get_viewport().get_visible_rect()
		var safe: Rect2 = SafeAreaMargin.rect_inside(full, SafeAreaMargin.DEFAULT_MARGIN_DP)
		var back: Rect2 = _rect("Backdrop")
		var dp: float = UiScale.dp(1.0)
		assert_bool(_sidebar.visible).override_failure_message(why).is_true()
		if HudLayout.is_portrait():
			assert_float(back.end.y).override_failure_message(why).is_equal_approx(full.end.y, 1.0)
			assert_float(back.position.x).override_failure_message(why).is_equal_approx(
				safe.position.x, 1.0
			)
			assert_float(back.size.x).override_failure_message(why).is_equal_approx(
				safe.size.x, 1.0
			)
			var sheet: float = back.size.y - (full.end.y - safe.end.y)
			var want: float = minf(maxf(safe.size.y * 0.5, 312.0 * dp), safe.size.y)
			var row: float = (ItemTile.CARD_PORTRAIT_DP.y + 8.0) * dp  # A row and its gap.
			assert_float(sheet).override_failure_message(why).is_between(
				want - row * 0.5 - 1.0, minf(want + row * 0.5 + 1.0, safe.size.y)
			)
		else:
			assert_float(back.end.x).override_failure_message(why).is_equal_approx(full.end.x, 1.0)
			assert_float(back.position.y).override_failure_message(why).is_equal_approx(
				safe.position.y, 1.0
			)
			assert_float(back.size.y).override_failure_message(why).is_equal_approx(
				safe.size.y, 1.0
			)
			var panel: float = (back.size.x - (full.end.x - safe.end.x)) / dp
			assert_float(panel).override_failure_message(why).is_between(311.5, 420.5)
		# The panel token of ADR 0025 section 13, and upright the handle row (row 214): one close
		# button as wide as the row and 48 dp high, as the row was, its chevron in the middle.
		assert_str(_hud("Backdrop").theme_type_variation).is_equal("HudPlate")
		var grab: Control = _hud("Grab") as Control
		assert_bool(grab.visible).override_failure_message(why).is_equal(HudLayout.is_portrait())
		if grab.visible:
			var close: Rect2 = _rect("Close")
			var row: Rect2 = _rect("Grab")
			assert_float(row.size.y).override_failure_message(why).is_equal_approx(
				UiScale.dp(HudCorners.CLOSE_DP), 1.0
			)
			assert_float(close.size.x).override_failure_message(why).is_equal_approx(
				row.size.x, TOLERANCE_PX
			)
			assert_float(close.size.y).override_failure_message(why).is_equal_approx(
				row.size.y, TOLERANCE_PX
			)
			var glyph: Control = _hud("Close").find_children("*", "TextureRect", false, false)[0]
			var middle: Vector2 = glyph.get_global_transform() * (glyph.size * 0.5)  # Turned down.
			assert_that(middle).override_failure_message(why).is_equal_approx(
				row.get_center(), Vector2(1.0, 1.0)
			)
		var least: float = UiScale.dp(48.0) - TOLERANCE_PX
		var parts: Array[Control] = [_hud("Close") as Control]
		for tab: String in TABS:
			parts.append(_hud(tab) as Control)
		for part: Control in parts:
			var at: String = "%s: %s %s, safe %s" % [why, part.name, part.get_global_rect(), safe]
			(
				assert_bool(safe.grow(TOLERANCE_PX).encloses(part.get_global_rect()))
				. override_failure_message(at)
				. is_true()
			)
			assert_float(part.size.x).override_failure_message(at).is_greater_equal(least)
			assert_float(part.size.y).override_failure_message(at).is_greater_equal(least)
		for index: int in TABS.size():
			var tab: Button = _hud(TABS[index]) as Button
			var name_label: Label = tab.find_child("Name", true, false) as Label
			assert_str(name_label.text).is_equal(NAMES[index])
			# The tab is no taller than TAB_DP, and the whole name fits the box it is in.
			var tall: String = "%s: %s is %s high" % [why, TABS[index], tab.size.y]
			assert_float(tab.size.y).override_failure_message(tall).is_less_equal(
				BuildSidebar.TAB_DP * dp + TOLERANCE_PX
			)
			var content: Control = tab.get_node("Content")
			var plate: StyleBox = tab.get_theme_stylebox(&"normal", &"SidebarTab")
			var inner: float = (
				tab.size.y - plate.get_margin(SIDE_TOP) - plate.get_margin(SIDE_BOTTOM)
			)
			var packed: String = (
				"%s: %s's icon and name need %s of %s"
				% [why, TABS[index], content.get_combined_minimum_size().y, inner]
			)
			(
				assert_float(content.get_combined_minimum_size().y)
				. override_failure_message(packed)
				. is_less_equal(inner + 0.5)
			)
			var font: Font = name_label.get_theme_font(&"font")
			var font_size: int = name_label.get_theme_font_size(&"font_size")
			var wide: float = (
				font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
			)
			var cut: String = (
				"%s: %s is %s wide in %s" % [why, name_label.text, wide, name_label.size.x]
			)
			assert_float(wide).override_failure_message(cut).is_less_equal(name_label.size.x + 0.5)
			assert_float(float(font_size)).override_failure_message(why).is_greater_equal(
				roundf(14.0 * dp) - 0.5
			)
		var tiles: Array[ItemTile] = _visible_tiles()
		assert_int(tiles.size()).is_greater(0)
		var card: Vector2 = (
			ItemTile.CARD_PORTRAIT_DP if HudLayout.is_portrait() else ItemTile.CARD_DP
		)
		var first: Rect2 = tiles[0].get_global_rect()
		var at_card: String = "%s: first card %s, safe %s" % [why, first, safe]
		(
			assert_bool(safe.grow(TOLERANCE_PX).encloses(first))
			. override_failure_message(at_card)
			. is_true()
		)
		assert_float(first.size.x).override_failure_message(at_card).is_greater_equal(
			card.x * dp - TOLERANCE_PX
		)
		assert_float(first.size.y).override_failure_message(at_card).is_greater_equal(
			card.y * dp - TOLERANCE_PX
		)
		var grid: GridContainer = _sidebar.find_children("*", "GridContainer", true, false)[0]
		assert_int(grid.columns).override_failure_message(why).is_greater_equal(2)
		for tile: ItemTile in tiles:  # The columns are what fits: no card leaves the drawer.
			var rect: Rect2 = tile.get_global_rect()
			assert_float(rect.end.x).override_failure_message(why).is_less_equal(
				_rect("Items").end.x + TOLERANCE_PX
			)


## Michael, 2026-11-05 (P120i): upright the card list runs on to the screen's edge and scrolls under
## the gesture bar; the grid's foot room is the old band (the padding, the edge beyond the safe rect
## and the panel's margin), so the last row still scrolls clear of it. It runs on the shipped seven
## structures, so that the grid scrolls upright.
## The P266 follow-up: upright the sheet ends on a whole row of cards, so no card that starts inside
## the sheet is cut at its foot (the safe rect's) with its name out of sight until a scroll, at
## every upright profile, the 360 x 640 dp phone and with a cutout too; the sheet's height is the
## same on every tab, so the tabs never move under a finger, and it stays inside the safe rect.
func test_upright_the_sheet_ends_on_a_whole_row_and_keeps_its_height_on_every_tab() -> void:
	var profiles: Dictionary[StringName, UiMetrics] = UiProfiles.portrait()
	var small: Dictionary[StringName, UiMetrics] = UiProfiles.smallest_phone()
	for profile_name: StringName in [&"smallest_portrait", &"smallest_cut_portrait"]:
		profiles[profile_name] = small[profile_name]
	for profile_name: StringName in profiles:
		var m: UiMetrics = profiles[profile_name]
		await _open(m.window_size, m, true, true)
		var why: String = str(profile_name)
		var safe: Rect2 = SafeAreaMargin.rect_inside(
			get_viewport().get_visible_rect(), SafeAreaMargin.DEFAULT_MARGIN_DP
		)
		var tops: Array[float] = []
		for index: int in _sidebar._tabs.size():
			if not _sidebar._tabs[index].visible:
				continue
			_sidebar.select_tab(index)
			await _settle()
			var top: float = _rect("Backdrop").position.y
			tops.append(top)
			assert_float(top).override_failure_message(why).is_greater_equal(safe.position.y - 0.5)
			for tile: ItemTile in _sidebar._tiles:
				var card: Rect2 = tile.get_global_rect()
				if tile.visible and card.position.y < safe.end.y - 0.5:
					(
						assert_float(card.end.y)
						. override_failure_message("%s tab %d: %s" % [why, index, tile.name])
						. is_less_equal(safe.end.y + 0.5)
					)
		for top: float in tops:
			assert_float(top).override_failure_message(why).is_equal_approx(tops[0], 0.5)


## Row 219: sideways the panel is the full safe height, so the cards grow (never below 96 dp) until
## the card list ends on a whole row: no card that starts inside the list is cut at its foot, on
## every tab, at every landscape profile, the 640 x 360 dp phone and with a cutout too.
func test_sideways_the_card_list_ends_on_a_whole_row_on_every_tab() -> void:
	var profiles: Dictionary[StringName, UiMetrics] = UiProfiles.all()
	var small: Dictionary[StringName, UiMetrics] = UiProfiles.smallest_phone()
	for profile_name: StringName in [&"smallest", &"smallest_cut"]:
		profiles[profile_name] = small[profile_name]
	for profile_name: StringName in profiles:
		var m: UiMetrics = profiles[profile_name]
		await _open(m.window_size, m, true, true)
		if HudLayout.is_portrait():
			continue
		var why: String = str(profile_name)
		for index: int in _sidebar._tabs.size():
			if not _sidebar._tabs[index].visible:
				continue
			_sidebar.select_tab(index)
			await _settle()
			var list: Rect2 = _rect("Items")
			for tile: ItemTile in _sidebar._tiles:
				var card: Rect2 = tile.get_global_rect()
				if not tile.visible:
					continue
				assert_float(card.size.y).override_failure_message(why).is_greater_equal(
					UiScale.dp(ItemTile.CARD_DP.y) - TOLERANCE_PX
				)
				if card.position.y < list.end.y - 0.5:
					(
						assert_float(card.end.y)
						. override_failure_message("%s tab %d: %s" % [why, index, tile.name])
						. is_less_equal(list.end.y + 0.5)
					)


## Row 220: the card list hides its own scroll bar, so a thin pill at its right edge shows that more
## cards lie below, only while a card is out of view (Structures, the suite's seven, on the 360 x
## 640 and 640 x 360 dp phones), never while every card shows (Infantry, two): at the six sizes and
## those phones, upright and sideways.
## It stands in the list's right margin, inside the panel, over no card, and takes no touch.
func test_the_scroll_hint_shows_only_while_cards_are_out_of_view() -> void:
	var shown: int = 0
	var screens: Array[Array] = []
	for size: Vector2i in ScreenSizes.ALL:
		screens.append([size, null])
	var small: Dictionary[StringName, UiMetrics] = UiProfiles.smallest_phone()
	for profile_name: StringName in [&"smallest", &"smallest_portrait"]:
		screens.append([small[profile_name].window_size, small[profile_name]])
	for screen: Array in screens:
		await _open(screen[0], screen[1], true, true)
		var why: String = "%s %s" % [screen[0], "dp" if screen[1] != null else "engine"]
		var hint: ScrollHint = _hud("ScrollHint") as ScrollHint
		assert_int(hint.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
		for index: int in [World.Tab.STRUCTURES, World.Tab.INFANTRY]:
			_sidebar.select_tab(index)
			await _settle()
			var foot: float = _rect("Items").end.y - hint.slack_px
			var hidden: bool = false
			for tile: ItemTile in _sidebar._tiles:
				if tile.visible and tile.get_global_rect().end.y > foot + 0.5:
					hidden = true
			var label: String = "%s tab %d" % [why, index]
			assert_bool(hint.visible).override_failure_message(label).is_equal(hidden)
			if index == World.Tab.INFANTRY:
				assert_bool(hint.visible).override_failure_message(label).is_false()
			if not hint.visible:
				continue
			shown += 1
			var pill: Rect2 = hint.get_global_rect()
			assert_float(pill.position.x).override_failure_message(label).is_greater_equal(
				_rect("Items").end.x - TOLERANCE_PX
			)
			assert_bool(_rect("Backdrop").grow(TOLERANCE_PX).encloses(pill)).is_true()
			for tile: ItemTile in _sidebar._tiles:
				if tile.visible:
					assert_bool(tile.get_global_rect().intersects(pill)).is_false()
	assert_int(shown).is_greater_equal(2)  # Both small phones hold fewer than the seven structures.


func test_upright_the_card_list_reaches_the_screens_edge_and_the_last_row_scrolls_clear() -> void:
	var seen: int = 0
	var scrolling: int = 0
	var plain_edge: float = -1.0
	for screen: Dictionary in _screens():
		if not UiScale.is_portrait_size(screen["size"]):
			continue
		await _open(screen["size"], screen["metrics"], true, true)
		seen += 1
		var why: String = str(screen["label"])
		var full: Rect2 = get_viewport().get_visible_rect()
		var safe: Rect2 = SafeAreaMargin.rect_inside(full, SafeAreaMargin.DEFAULT_MARGIN_DP)
		var edge: float = full.end.y - safe.end.y
		var gap: float = float(roundi(UiScale.dp(SafeAreaMargin.DEFAULT_MARGIN_DP)))
		if why.ends_with("with a cutout"):
			assert_float(edge).override_failure_message(why).is_greater(gap + 0.5)
		var pad: int = roundi(UiScale.dp(BuildSidebar.PAD_DP))
		var panel_foot: int = roundi(
			_hud("Backdrop").get_theme_stylebox(&"panel").get_margin(SIDE_BOTTOM)
		)
		var items: ScrollContainer = _hud("Items")
		assert_float(items.get_global_rect().end.y).override_failure_message(why).is_equal_approx(
			_rect("Backdrop").end.y, 1.0
		)
		assert_float(items.get_global_rect().end.y).override_failure_message(why).is_equal_approx(
			full.end.y, 1.0
		)
		var room: MarginContainer = _hud("GridRoom")
		assert_int(room.get_theme_constant("margin_bottom")).override_failure_message(why).is_equal(
			pad + roundi(edge) + panel_foot
		)
		var bar: VScrollBar = items.get_v_scroll_bar()
		if bar.max_value <= bar.page + 1.0:
			continue
		scrolling += 1
		items.scroll_vertical = ceili(bar.max_value)
		await await_idle_frame()
		var last: float = 0.0
		for tile: ItemTile in _visible_tiles():
			last = maxf(last, tile.get_global_rect().end.y)
		var want: float = safe.end.y - pad - panel_foot
		var foot: String = "%s: last row ends %s, old content bottom %s" % [why, last, want]
		assert_float(last).override_failure_message(foot).is_equal_approx(want, 1.0)
	assert_int(seen).is_greater(0)
	assert_int(scrolling).override_failure_message("no upright grid scrolled").is_greater(0)


## P591: `reveal_tile` is the Ready chip's scroll moved into a method. Upright it brings the last
## card of a scrolling grid clear of the foot room, and `show_ready` scrolls to the same place.
func test_reveal_tile_clears_the_upright_foot_room_and_the_ready_chip_scrolls_the_same() -> void:
	var scrolling: int = 0
	for name: StringName in [&"android_6in_portrait", &"web_phone_portrait"]:
		var metrics: UiMetrics = UiProfiles.by_name(name)
		await _open(metrics.window_size, metrics, true, true)
		var items: ScrollContainer = _hud("Items")
		var bar: VScrollBar = items.get_v_scroll_bar()
		if bar.max_value <= bar.page + 1.0:
			continue
		scrolling += 1
		var tiles: Array[ItemTile] = _visible_tiles()
		var last: ItemTile = tiles[tiles.size() - 1]
		var safe: Rect2 = SafeAreaMargin.rect_inside(
			get_viewport().get_visible_rect(), SafeAreaMargin.DEFAULT_MARGIN_DP
		)
		items.scroll_vertical = 0
		await await_idle_frame()
		_sidebar.reveal_tile(last)
		await await_idle_frame()
		var by_reveal: int = items.scroll_vertical
		assert_int(by_reveal).override_failure_message(str(name)).is_greater(0)
		assert_float(last.get_global_rect().end.y).is_less_equal(safe.end.y + TOLERANCE_PX)
		items.scroll_vertical = 0
		last.state = ItemTile.State.READY
		for other: ItemTile in tiles:  # `show_ready` takes the first READY card: it must be `last`.
			assert_bool(other == last or other.state != ItemTile.State.READY).is_true()
		await _sidebar.show_ready()
		assert_int(items.scroll_vertical).override_failure_message(str(name)).is_equal(by_reveal)
	assert_int(scrolling).override_failure_message("no upright grid scrolled").is_greater(0)


## Sideways nothing moves: the stack keeps the padding at the left, the right (with the edge beyond
## the safe rect) and the foot, and none at the top, as before P120i.
func test_sideways_the_stack_keeps_its_padding_as_before() -> void:
	var seen: int = 0
	for screen: Dictionary in _screens():
		if UiScale.is_portrait_size(screen["size"]):
			continue
		await _open(screen["size"], screen["metrics"])
		seen += 1
		var why: String = str(screen["label"])
		var full: Rect2 = get_viewport().get_visible_rect()
		var safe: Rect2 = SafeAreaMargin.rect_inside(full, SafeAreaMargin.DEFAULT_MARGIN_DP)
		var edge: float = full.end.x - safe.end.x
		var pad: float = float(roundi(UiScale.dp(BuildSidebar.PAD_DP)))
		var around: Rect2 = _rect("Pad")
		var want: Rect2 = Rect2(
			around.position + Vector2(pad, 0.0),
			around.size - Vector2(2.0 * pad + roundf(edge), pad)
		)
		var got: Rect2 = _rect("Stack")
		var at: String = "%s: stack %s, want %s" % [why, got, want]
		assert_float(got.position.x).override_failure_message(at).is_equal_approx(
			want.position.x, 1.0
		)
		assert_float(got.position.y).override_failure_message(at).is_equal_approx(
			want.position.y, 1.0
		)
		assert_float(got.size.x).override_failure_message(at).is_equal_approx(want.size.x, 1.0)
		assert_float(got.size.y).override_failure_message(at).is_equal_approx(want.size.y, 1.0)
		(
			assert_int((_hud("GridRoom") as MarginContainer).get_theme_constant("margin_bottom"))
			. is_equal(0)
		)
	assert_int(seen).is_greater(0)


func test_the_columns_are_three_upright_on_the_phone_and_four_on_a_wide_screen() -> void:
	for name: StringName in [&"android_6in_portrait", &"web_phone_portrait"]:
		var metrics: UiMetrics = UiProfiles.by_name(name)
		await _open(metrics.window_size, metrics)
		var grid: GridContainer = _sidebar.find_children("*", "GridContainer", true, false)[0]
		assert_int(grid.columns).override_failure_message(str(name)).is_equal(3)
	var wide: UiMetrics = UiProfiles.by_name(&"web_tablet_portrait")
	await _open(wide.window_size, wide)
	var tablet: GridContainer = _sidebar.find_children("*", "GridContainer", true, false)[0]
	assert_int(tablet.columns).is_greater_equal(4)
	var phone: UiMetrics = UiProfiles.by_name(&"android_6in")
	await _open(phone.window_size, phone)
	var side: GridContainer = _sidebar.find_children("*", "GridContainer", true, false)[0]
	assert_int(side.columns).is_equal(3)


func test_on_the_smallest_web_phone_the_grid_scrolls_vertically() -> void:
	var metrics: UiMetrics = UiProfiles.by_name(&"web_phone_small")
	await _open(metrics.window_size, metrics)
	var items: ScrollContainer = _hud("Items")
	var bar: VScrollBar = items.get_v_scroll_bar()
	assert_float(bar.max_value).is_greater(bar.page + 1.0)  # More than the room shows.
	assert_int(items.horizontal_scroll_mode).is_equal(ScrollContainer.SCROLL_MODE_DISABLED)
	# The top of the first card shows, and the drawer's content stays inside the safe height.
	var first: Rect2 = _visible_tiles()[0].get_global_rect()
	assert_float(first.position.y).is_greater_equal(items.get_global_rect().position.y - 0.5)
	assert_float(first.position.y).is_less(items.get_global_rect().end.y)
	var safe: Rect2 = SafeAreaMargin.rect_inside(
		get_viewport().get_visible_rect(), SafeAreaMargin.DEFAULT_MARGIN_DP
	)
	assert_bool(safe.grow(TOLERANCE_PX).encloses(items.get_global_rect())).is_true()


## Michael, 2026-11-05: the head row and the queue row are gone; the close button ends the tabs row
## (the pill is not in the drawer), and the cards fill the drawer's width.
func test_the_close_button_ends_the_tabs_row_and_the_cards_fill_the_width() -> void:
	for screen: Dictionary in _screens():
		await _open(screen["size"], screen["metrics"])
		var why: String = str(screen["label"])
		(
			assert_object(_sidebar.find_child("Head", true, false))
			. override_failure_message(why)
			. is_null()
		)
		assert_object(_sidebar.find_child("QueueRow", true, false)).is_null()
		assert_object(_sidebar.find_child("Economy", true, false)).is_null()
		var tabs: Rect2 = _rect("Tabs")
		var close: Rect2 = _rect("Close")
		# Michael, 2026-11-15: the chevron is out of the tabs row: upright at the right end of the
		# handle row above the tabs, sideways a handle on the panel's left edge.
		assert_bool(close.intersects(tabs)).override_failure_message(why).is_false()
		if HudLayout.is_portrait():
			var grab: Rect2 = _rect("Grab")
			assert_float(close.end.x).override_failure_message(why).is_equal_approx(grab.end.x, 1.0)
			assert_float(close.end.y).override_failure_message(why).is_less_equal(
				tabs.position.y + 1.0
			)
		else:
			var panel: Rect2 = _rect("Backdrop")
			assert_float(close.end.x).override_failure_message(why).is_equal_approx(
				panel.position.x, 1.0
			)
			assert_float(close.get_center().y).override_failure_message(why).is_equal_approx(
				panel.get_center().y, 1.0
			)
		assert_float(close.size.x).override_failure_message(why).is_greater_equal(
			UiScale.dp(48.0) - TOLERANCE_PX
		)
		# The grid has the room between the tabs row and the drawer's foot, edge to edge.
		var items: Rect2 = _rect("Items")
		assert_float(items.position.y).is_greater_equal(tabs.end.y - 1.0)
		assert_float(items.size.x).override_failure_message(why).is_equal_approx(tabs.size.x, 1.0)
		# Every tab's name lies inside its own tab, whatever the width (the narrowest panel is 312 dp).
		for tab_name: String in TABS:
			var tab_rect: Rect2 = _rect(tab_name)
			var name_rect: Rect2 = (
				((_hud(tab_name) as Control).find_child("Name", true, false) as Control)
				. get_global_rect()
			)
			var inside: String = "%s: %s %s in %s" % [why, tab_name, name_rect, tab_rect]
			(
				assert_bool(tab_rect.grow(0.5).encloses(name_rect))
				. override_failure_message(inside)
				. is_true()
			)
		var widths: Array[float] = []
		for tab: int in TABS.size():
			_sidebar.select_tab(tab)
			await await_idle_frame()
			await await_idle_frame()
			var cards: Array[ItemTile] = _visible_tiles()
			assert_bool(cards.is_empty()).override_failure_message(why).is_false()
			var left: float = 1e9
			var right: float = -1e9
			for card: ItemTile in cards:
				left = minf(left, card.get_global_rect().position.x)
				right = maxf(right, card.get_global_rect().end.x)
				var floor_px: float = UiScale.dp(48.0) - TOLERANCE_PX
				assert_float(card.size.x).override_failure_message(why).is_greater_equal(floor_px)
			var gap: String = (
				"%s, tab %d: cards %s..%s in items %s" % [why, tab, left, right, items]
			)
			assert_float(left - items.position.x).override_failure_message(gap).is_less_equal(1.5)
			widths.append(cards[0].size.x)
			# One width on every tab, however many cards the tab has.
			var spread: float = absf(widths[-1] - widths[0])
			var allowed: float = BuildSidebar.CARD_SLACK_PX + 2.0
			assert_float(spread).override_failure_message(gap).is_less_equal(allowed)
			# A full row ends at the right edge, like the left margin (a short row leaves the rest).
			var columns: int = (
				(_sidebar.find_children("*", "GridContainer", true, false)[0] as GridContainer)
				. columns
			)
			if cards.size() >= columns:
				assert_float(items.end.x - right).override_failure_message(gap).is_between(
					-0.5, 1.5
				)


func test_the_zone_is_zero_while_closed_upright_and_sideways() -> void:
	for screen: Dictionary in _screens():
		await _open(screen["size"], screen["metrics"], false)
		var why: String = str(screen["label"])
		assert_bool(_sidebar.visible).override_failure_message(why).is_false()
		assert_float(HudLayout.bottom_zone_dp).override_failure_message(why).is_equal(0.0)
		assert_bool(is_inf(HudLayout.menu_top_px)).override_failure_message(why).is_true()
	assert_float(HudLayout.BUILD_ROW_DP).is_equal(HudCorners.BUILD_DP + HudCorners.GAP_DP)


func test_the_slide_eases_out_ends_on_the_target_and_the_zone_follows_it() -> void:
	for name: StringName in [&"android_6in", &"android_6in_portrait"]:
		var metrics: UiMetrics = UiProfiles.by_name(name)
		await _open(metrics.window_size, metrics, false)
		BuildSidebar.set_slide_ms_override(160)
		var portrait: bool = HudLayout.is_portrait()
		_sidebar.open()
		var seen: Array[float] = []
		var step: float = 0.016
		for frame: int in 12:
			_sidebar.advance(step)
			var handle: bool = (_sidebar.find_child("Close", true, false) as Control).visible
			seen.append(_sidebar.size.y if portrait else _sidebar.size.x)
			if not portrait:
				# The panel shows as much as it has slid; the handle strip joins only when open.
				var full: float = _rect("Backdrop").size.x + UiScale.dp(48.0)
				assert_bool(handle).override_failure_message("frame %d" % frame).is_equal(
					is_equal_approx(_sidebar.size.x, full)
				)
				if not handle:
					assert_float(_sidebar.size.x).is_less_equal(_rect("Backdrop").size.x + 0.5)
			if portrait:
				var zone: float = HudLayout.bottom_zone_px()
				var top: float = HudLayout.menu_top_px
				assert_float(_sidebar.position.y).is_equal_approx(top, 1.0)
				assert_float(zone).is_greater_equal(UiScale.dp(64.0) - 0.01)
		for index: int in range(1, seen.size()):
			assert_float(seen[index]).is_greater_equal(seen[index - 1])
		var back: Rect2 = _rect("Backdrop")
		var pull: float = 0.0 if portrait else UiScale.dp(48.0)
		assert_float(seen[-1]).is_equal_approx(back.size.y if portrait else back.size.x + pull, 1.0)
		assert_float(seen[0]).is_less(seen[-1] * 0.7)  # Eases out: the first steps are the longest.
		if portrait:
			assert_array(_told).is_not_empty()
		else:
			assert_array(_told).is_empty()
		if not portrait:  # The close starts: the handle goes at once, the panel slides as moved.
			_sidebar.collapse()
			_sidebar.advance(step)
			assert_bool((_sidebar.find_child("Close", true, false) as Control).visible).is_false()
			assert_float(_sidebar.size.x).is_less(back.size.x)
		BuildSidebar.set_slide_ms_override(0)


func _visible_tiles() -> Array[ItemTile]:
	var tiles: Array[ItemTile] = []
	for node: Node in _sidebar.find_children("Tile_*", "", true, false):
		if (node as Control).visible:
			tiles.append(node as ItemTile)
	return tiles


## Every screen to test, as {label, size, metrics (a profile, or null for the engine's own)}. Each
## profile comes twice, the second time with a cutout of 100 px on the side where a phone has its
## camera (the left in landscape, the top in portrait).
func _screens() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for size: Vector2i in ScreenSizes.ALL:
		all.append({"label": "size %s" % size, "size": size, "metrics": null})
	var profiles: Dictionary[StringName, UiMetrics] = UiProfiles.all()
	profiles.merge(UiProfiles.portrait())
	profiles.merge(UiProfiles.notch_design())
	for profile_name: StringName in profiles:
		var m: UiMetrics = profiles[profile_name]
		var cut: Rect2i = Rect2i(0, CUTOUT_PX, m.window_size.x, m.window_size.y - CUTOUT_PX)
		if not UiScale.is_portrait_size(m.window_size):
			cut = Rect2i(CUTOUT_PX, 0, m.window_size.x - CUTOUT_PX, m.window_size.y)
		all.append({"label": str(profile_name), "size": m.window_size, "metrics": m})
		var with_cutout: UiMetrics = UiProfiles.with_safe_area(m, cut)
		all.append(
			{
				"label": "%s with a cutout" % profile_name,
				"size": m.window_size,
				"metrics": with_cutout
			}
		)
	return all


func _hud(node_name: String) -> Node:
	return _main.get_node("Hud").find_child(node_name, true, false)


func _rect(node_name: String) -> Rect2:
	return (_hud(node_name) as Control).get_global_rect()


func _settle() -> void:
	await await_idle_frame()
	await await_idle_frame()


## A new main scene at `size`, under `metrics` (a profile; null for the engine's own), its match
## paused, with a snapshot of a base for the sidebar (which reads a runner of its own), the drawer
## open when `drawer`; `full_list`: the shipped seven structures, else the suite's five.
func _open(
	size: Vector2i, metrics: UiMetrics, drawer: bool = true, full_list: bool = false
) -> void:
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
	if metrics != null:
		UiScale.set_override(metrics)
	else:
		UiScale.clear_override()
	get_window().size = size
	await await_idle_frame()
	_main = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	_main.get_node("MatchRunner").paused = true
	add_child(_main)
	await await_idle_frame()
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = _main.get_node("MatchRunner").scenario
	_sidebar = _hud("BuildSidebar")
	_sidebar.runner = runner
	var world: World = Sw.world_full() if full_list else Sw.world()
	Sw.own(world, BASE)
	runner.snapshot = Sw.snapshot(world)
	_sidebar.refresh()
	_told.clear()
	_sidebar.zone_changed.connect(
		func(top: float, height: float) -> void: _told.append(Vector2(top, height))
	)
	if drawer:
		_sidebar.open()
	await _settle()
