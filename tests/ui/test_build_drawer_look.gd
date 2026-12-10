extends GdUnitTestSuite
## The build drawer in the Treadline look (ADR 0049 section 3, plan row P611): square plates with
## a 1 dp line, read from the theme (`ItemTile`, `ItemTileLit`, `ItemTileDim`, `SidebarTab`,
## `ItemBanner` and the Derrick League's twins), no override on any control, and no size changed by
## the look. The sizes themselves are pinned by the other build_sidebar suites.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const Sw: GDScript = preload("res://tests/ui/support/sidebar_world.gd")
const PROFILES: Array[StringName] = [&"android_6in", &"android_6in_portrait"]
const BASE: Array[String] = [
	"headquarters", "power_plant", "barracks", "refinery", "vehicle_factory"
]
const OLD_GREEN: Color = Color(0.18823529, 0.64313725, 0.42352941, 1)
const SQUARE: Array[int] = [
	CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT
]
const THEME: Theme = preload("res://game/ui/theme.tres")
const SIDES: Array[int] = [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]

var _window_size_before: Vector2i
var _main: Node2D
var _runner: MatchRunner
var _sidebar: BuildSidebar


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	HudLayout.bottom_zone_dp = 0.0
	HudLayout.menu_top_px = INF


func test_a_state_resolves_to_its_theme_type() -> void:
	var rest: StringName = ItemTile.VARIATION
	var cases: Array = [
		[ItemTile.State.AVAILABLE, 0, 0.0, rest, rest],
		[ItemTile.State.RESEARCHED, 0, 0.0, rest, rest],
		[ItemTile.State.AVAILABLE, 2, 0.0, ItemTile.LIT_VARIATION, ItemTile.LIT_FOSSIL_VARIATION],
		[ItemTile.State.AVAILABLE, 1, 0.4, ItemTile.LIT_VARIATION, ItemTile.LIT_FOSSIL_VARIATION],
		[ItemTile.State.READY, 0, 1.0, ItemTile.LIT_VARIATION, ItemTile.LIT_FOSSIL_VARIATION],
		[ItemTile.State.LOCKED, 0, 0.0, ItemTile.DIM_VARIATION, ItemTile.DIM_VARIATION],
		[ItemTile.State.UNAFFORDABLE, 0, 0.0, ItemTile.DIM_VARIATION, ItemTile.DIM_VARIATION],
		[
			ItemTile.State.UNAFFORDABLE,
			3,
			0.4,
			ItemTile.LIT_VARIATION,
			ItemTile.LIT_FOSSIL_VARIATION
		],
		[ItemTile.State.FULL, 3, 0.0, ItemTile.LIT_VARIATION, ItemTile.LIT_FOSSIL_VARIATION],
		[ItemTile.State.FULL, 1, 0.4, ItemTile.LIT_VARIATION, ItemTile.LIT_FOSSIL_VARIATION],
		[ItemTile.State.LOCKED, 2, 0.4, ItemTile.DIM_VARIATION, ItemTile.DIM_VARIATION],
		[ItemTile.State.FULL, 0, 0.0, ItemTile.DIM_VARIATION, ItemTile.DIM_VARIATION],
	]
	for row: Array in cases:
		var why: String = str(row)
		var renew: StringName = ItemTile.variation_for(row[0], row[1], row[2], false)
		var fossil: StringName = ItemTile.variation_for(row[0], row[1], row[2], true)
		assert_str(renew).override_failure_message(why).is_equal(row[3])
		assert_str(fossil).override_failure_message(why).is_equal(row[4])


func test_the_theme_types_are_square_with_the_token_colours_and_the_accents() -> void:
	var theme: Theme = _theme()
	var tokens: StringName = &"HudTokens"
	var raised: Color = theme.get_color(&"panel_raised", tokens)
	var line: Color = theme.get_color(&"border", tokens)
	var touch: Color = theme.get_color(&"touch", tokens)
	var ground: Color = theme.get_color(&"ground", tokens)
	var renew: Color = theme.get_color(&"accent", &"AccentRenew")
	var fossil: Color = theme.get_color(&"accent", &"AccentFossil")
	var plates: Array = [
		[&"ItemTile", &"normal", raised, line],
		[&"ItemTile", &"hover", raised, line],
		[&"ItemTile", &"pressed", touch, line],
		[&"ItemTile", &"hover_pressed", touch, line],
		[&"ItemTileLit", &"normal", raised, renew],
		[&"ItemTileLit", &"pressed", touch, renew],
		[&"ItemTileLitFossil", &"normal", raised, fossil],
		[&"ItemTileLitFossil", &"hover_pressed", touch, fossil],
		[&"ItemTileDim", &"normal", ground, line],
		[&"ItemTileDim", &"hover", ground, line],
	]
	for row: Array in plates:
		var box: StyleBoxFlat = _box(theme, row[1], row[0]) as StyleBoxFlat
		var why: String = "%s %s" % [row[0], row[1]]
		assert_that(box.bg_color).override_failure_message(why).is_equal(row[2])
		assert_that(box.border_color).override_failure_message(why).is_equal(row[3])
		for corner: int in SQUARE:
			(
				assert_int(box.get_corner_radius(corner as Corner))
				. override_failure_message(why)
				. is_equal(0)
			)
		for side: int in SIDES:
			assert_int(box.get_border_width(side as Side)).override_failure_message(why).is_equal(1)
		_assert_old_margins(box, why)
	# The lit twin is a variation of the lit type, the lit and the dim of the tile.
	assert_str(str(theme.get_type_variation_base(&"ItemTileLitFossil"))).is_equal("ItemTileLit")
	assert_str(str(theme.get_type_variation_base(&"ItemTileLit"))).is_equal("ItemTile")
	assert_str(str(theme.get_type_variation_base(&"ItemTileDim"))).is_equal("ItemTile")
	assert_str(str(theme.get_type_variation_base(&"SidebarTabFossil"))).is_equal("SidebarTab")
	assert_str(str(theme.get_type_variation_base(&"ItemBannerFossil"))).is_equal("ItemBanner")


func test_the_tabs_closed_and_open_in_both_sides() -> void:
	var theme: Theme = _theme()
	var tokens: StringName = &"HudTokens"
	var line: Color = theme.get_color(&"border", tokens)
	var sides: Array = [
		[&"SidebarTab", theme.get_color(&"accent", &"AccentRenew")],
		[&"SidebarTabFossil", theme.get_color(&"accent", &"AccentFossil")],
	]
	for side: Array in sides:
		var kind: StringName = side[0]
		for state: StringName in [&"normal", &"hover"]:
			var rest: StyleBoxFlat = _box(theme, state, kind) as StyleBoxFlat
			assert_that(rest.bg_color).is_equal(theme.get_color(&"panel_raised", tokens))
			assert_that(rest.border_color).is_equal(line)
			assert_int(rest.border_width_bottom).is_equal(1)  # The 1 dp foot bar.
			(
				assert_int(rest.border_width_left + rest.border_width_top + rest.border_width_right)
				. is_equal(0)
			)
			assert_int(rest.corner_radius_top_left).is_equal(0)
			assert_int(rest.corner_radius_bottom_right).is_equal(0)
			_assert_old_margins(rest, "%s %s" % [kind, state])
		for state: StringName in [&"pressed", &"hover_pressed"]:
			var open: StyleBoxFlat = _box(theme, state, kind) as StyleBoxFlat
			assert_that(open.bg_color).is_equal(theme.get_color(&"touch", tokens))
			assert_that(open.border_color).is_equal(side[1])
			assert_int(open.border_width_bottom).is_equal(3)  # The open tab's 3 dp accent bar.
			(
				assert_int(open.border_width_left + open.border_width_top + open.border_width_right)
				. is_equal(0)
			)
			assert_int(open.corner_radius_top_left).is_equal(0)
			_assert_old_margins(open, "%s %s" % [kind, state])


func test_the_ready_banner_is_the_accent_with_its_text_and_not_the_old_green() -> void:
	var theme: Theme = _theme()
	for side: Array in [[&"ItemBanner", &"AccentRenew"], [&"ItemBannerFossil", &"AccentFossil"]]:
		var box: StyleBoxFlat = _box(theme, &"normal", side[0]) as StyleBoxFlat
		assert_that(box.bg_color).is_equal(theme.get_color(&"accent", side[1]))
		assert_that(box.bg_color).is_not_equal(OLD_GREEN)
		for corner: int in SQUARE:
			assert_int(box.get_corner_radius(corner as Corner)).is_equal(0)
		assert_that(_font(theme, side[0])).is_equal(theme.get_color(&"on_accent", side[1]))
	var cost: StyleBoxFlat = _box(theme, &"normal", &"ItemCost") as StyleBoxFlat
	for corner: int in SQUARE:
		assert_int(cost.get_corner_radius(corner as Corner)).is_equal(0)


## The strike controls took their plates from `ItemTile`; they keep the rounded boxes of main at
## f56087505 (the two `StyleBoxFlat_tab` boxes: a dark plate with a 2 dp grey edge, and the lighter
## one with the white edge and the 6 dp foot bar), whatever the drawer looks like.
func test_the_strike_button_keeps_its_old_plates() -> void:
	var theme: Theme = _theme()
	for kind: StringName in [&"StrikeButton", &"StrikeConfirm"]:
		for state: StringName in [&"normal", &"hover", &"disabled"]:
			_assert_old_rest(_box(theme, state, kind) as StyleBoxFlat, "%s %s" % [kind, state])
		for state: StringName in [&"pressed", &"hover_pressed"]:
			_assert_old_open(_box(theme, state, kind) as StyleBoxFlat, "%s %s" % [kind, state])


## The strike button's Ready word and time, and the menus' tab rows, keep the boxes of main at
## f56087505 though the drawer's ItemBanner, ItemCost and SidebarTab are square now.
func test_the_strike_banner_and_cost_and_the_menu_tabs_keep_their_old_boxes() -> void:
	var theme: Theme = _theme()
	var banner: StyleBoxFlat = _box(theme, &"normal", &"StrikeBanner") as StyleBoxFlat
	assert_that(banner.bg_color).is_equal(OLD_GREEN)
	for corner: int in SQUARE:
		assert_int(banner.get_corner_radius(corner as Corner)).is_equal(6)
	for side: int in SIDES:
		assert_int(banner.get_border_width(side as Side)).is_equal(0)
		assert_float(banner.get_content_margin(side as Side)).is_equal(-1.0)
	assert_that(_font(theme, &"StrikeBanner")).is_equal(Color(0.06, 0.08, 0.11, 1))
	assert_int(theme.get_font_size(&"font_size", &"ItemBanner")).is_equal(14)
	var cost: StyleBoxFlat = _box(theme, &"normal", &"StrikeCost") as StyleBoxFlat
	assert_that(cost.bg_color).is_equal(Color(0.06, 0.08, 0.11, 0.9))
	for corner: int in SQUARE:
		assert_int(cost.get_corner_radius(corner as Corner)).is_equal(4)
	for side: int in SIDES:
		assert_int(cost.get_border_width(side as Side)).is_equal(0)
	assert_float(cost.get_content_margin(SIDE_LEFT)).is_equal(4.0)
	assert_float(cost.get_content_margin(SIDE_RIGHT)).is_equal(4.0)
	assert_float(cost.get_content_margin(SIDE_TOP)).is_equal(-1.0)
	assert_float(cost.get_content_margin(SIDE_BOTTOM)).is_equal(-1.0)
	assert_str(str(theme.get_type_variation_base(&"StrikeCost"))).is_equal("ItemCost")
	assert_str(str(theme.get_type_variation_base(&"StrikeBanner"))).is_equal("ItemBanner")
	# The tab rows of the menus: the old rounded plates, and the old icon tints of SidebarTab.
	assert_str(MenuTabs.TAB_VARIATION).is_equal("MenuRowTab")
	for state: StringName in [&"normal", &"hover"]:
		_assert_old_rest(_box(theme, state, &"MenuRowTab") as StyleBoxFlat, "MenuRowTab " + state)
	for state: StringName in [&"pressed", &"hover_pressed"]:
		_assert_old_open(_box(theme, state, &"MenuRowTab") as StyleBoxFlat, "MenuRowTab " + state)
	assert_that(theme.get_color(&"icon_normal_color", &"SidebarTab")).is_equal(
		Color(0.60392157, 0.64705882, 0.69411765, 1)
	)
	assert_that(theme.get_color(&"icon_pressed_color", &"SidebarTab")).is_equal(Color(1, 1, 1, 1))


func test_each_tile_state_wears_its_type_and_keeps_its_size_in_both_orientations() -> void:
	for profile: StringName in PROFILES:
		await _open(profile)
		var world: World = Sw.world()
		world.faction_ids = [&"renew", &"fossil"]
		Sw.own(world, ["headquarters", "power_plant", "barracks"])  # No refinery: the factory waits.
		await _publish(world, 1)
		var why: String = String(profile)
		var plain: ItemTile = _tile("power_plant")
		var locked: ItemTile = _tile("vehicle_factory")
		var size: Vector2 = plain.size
		assert_str(plain.theme_type_variation).override_failure_message(why).is_equal("ItemTile")
		assert_str(locked.theme_type_variation).override_failure_message(why).is_equal(
			"ItemTileDim"
		)
		assert_that(locked.size).override_failure_message(why).is_equal(size)
		# One queued: the lit type, and the same size.
		Sw.enqueue(world, World.Tab.STRUCTURES, ["power_plant"], 7)
		await _publish(world, 1)
		assert_str(plain.theme_type_variation).override_failure_message(why).is_equal("ItemTileLit")
		assert_that(plain.size).override_failure_message(why).is_equal(size)
		# Finished: lit, and the banner on the accent.
		var done: int = (
			world.type_build_ticks[Sw.type_of(world, "power_plant")] * Production.PROGRESS_PER_TICK
		)
		Sw.enqueue(world, World.Tab.STRUCTURES, ["power_plant"], done)
		await _publish(world, 1)
		assert_int(plain.state).is_equal(ItemTile.State.READY)
		assert_str(plain.theme_type_variation).override_failure_message(why).is_equal("ItemTileLit")
		var banner: Label = plain.find_child("Banner", true, false) as Label
		var box: StyleBoxFlat = banner.get_theme_stylebox(&"normal") as StyleBoxFlat
		assert_that(box.bg_color).override_failure_message(why).is_equal(
			banner.get_theme_color(&"accent", &"AccentRenew")
		)
		assert_that(box.bg_color).is_not_equal(OLD_GREEN)
		assert_that(plain.size).override_failure_message(why).is_equal(size)
		# No override on the tile or its banner: the look is the theme's alone.
		assert_bool(plain.has_theme_stylebox_override(&"normal")).is_false()
		assert_bool(banner.has_theme_stylebox_override(&"normal")).is_false()
		# The open tab wears the pressed plate of the tab type.
		var open: Button = _sidebar.find_child("TabStructures", true, false) as Button
		assert_bool(open.button_pressed).is_true()
		assert_str(open.theme_type_variation).is_equal("SidebarTab")
		assert_bool(open.has_theme_stylebox_override(&"pressed")).is_false()
		assert_str(_sidebar.find_child("Backdrop", true, false).theme_type_variation).is_equal(
			"HudPlate"
		)


func test_the_derrick_league_wears_the_twins() -> void:
	await _open(&"android_6in")
	var world: World = Sw.world()
	world.faction_ids = [&"fossil", &"renew"]
	for type: int in world.type_faction.size():
		world.type_faction[type] = 0
	Sw.own(world, BASE)
	var done: int = (
		world.type_build_ticks[Sw.type_of(world, "power_plant")] * Production.PROGRESS_PER_TICK
	)
	Sw.enqueue(world, World.Tab.STRUCTURES, ["power_plant"], done)
	await _publish(world, 1)
	var tile: ItemTile = _tile("power_plant")
	assert_str(tile.theme_type_variation).is_equal("ItemTileLitFossil")
	var banner: Label = tile.find_child("Banner", true, false) as Label
	assert_str(banner.theme_type_variation).is_equal("ItemBannerFossil")
	var accent: Color = tile.get_theme_color(&"accent", &"AccentFossil")
	assert_that((banner.get_theme_stylebox(&"normal") as StyleBoxFlat).bg_color).is_equal(accent)
	assert_that((tile.get_theme_stylebox(&"normal") as StyleBoxFlat).border_color).is_equal(accent)
	for button: Button in _sidebar.find_children("Tab*", "Button", true, false):
		assert_str(button.theme_type_variation).is_equal("SidebarTabFossil")
	var open: Button = _sidebar.find_child("TabStructures", true, false) as Button
	assert_that((open.get_theme_stylebox(&"pressed") as StyleBoxFlat).border_color).is_equal(accent)
	# The next match is the other side's again.
	var renew: World = Sw.world()
	renew.faction_ids = [&"fossil", &"renew"]
	for type: int in renew.type_faction.size():
		renew.type_faction[type] = 1
	Sw.own(renew, BASE)
	_runner.snapshot = Sw.snapshot(renew, 1)
	_sidebar.refresh()
	await _settle()
	assert_str(open.theme_type_variation).is_equal("SidebarTab")
	assert_str(_tile("power_plant").theme_type_variation).is_equal("ItemTile")


## The content margins are those of the old tab plate: 8, 4, 8 and 8 dp.
func _assert_old_margins(box: StyleBoxFlat, why: String) -> void:
	assert_float(box.content_margin_left).override_failure_message(why).is_equal(8.0)
	assert_float(box.content_margin_top).override_failure_message(why).is_equal(4.0)
	assert_float(box.content_margin_right).override_failure_message(why).is_equal(8.0)
	assert_float(box.content_margin_bottom).override_failure_message(why).is_equal(8.0)


## `StyleBoxFlat_tab` of main at f56087505.
func _assert_old_rest(box: StyleBoxFlat, why: String) -> void:
	assert_that(box.bg_color).override_failure_message(why).is_equal(Color(0.11, 0.13, 0.15, 1))
	assert_that(box.border_color).override_failure_message(why).is_equal(Color(0.3, 0.3, 0.3, 1))
	for side: int in SIDES:
		assert_int(box.get_border_width(side as Side)).override_failure_message(why).is_equal(2)
	for corner: int in SQUARE:
		assert_int(box.get_corner_radius(corner as Corner)).override_failure_message(why).is_equal(
			6
		)
	_assert_old_margins(box, why)


## `StyleBoxFlat_tab_open` of main at f56087505.
func _assert_old_open(box: StyleBoxFlat, why: String) -> void:
	assert_that(box.bg_color).override_failure_message(why).is_equal(Color(0.22, 0.26, 0.31, 1))
	assert_that(box.border_color).override_failure_message(why).is_equal(Color(1, 1, 1, 1))
	assert_int(box.border_width_left).override_failure_message(why).is_equal(2)
	assert_int(box.border_width_top).override_failure_message(why).is_equal(2)
	assert_int(box.border_width_right).override_failure_message(why).is_equal(2)
	assert_int(box.border_width_bottom).override_failure_message(why).is_equal(6)
	assert_int(box.corner_radius_top_left).override_failure_message(why).is_equal(6)
	assert_int(box.corner_radius_top_right).override_failure_message(why).is_equal(6)
	assert_int(box.corner_radius_bottom_right).override_failure_message(why).is_equal(6)
	assert_int(box.corner_radius_bottom_left).override_failure_message(why).is_equal(6)
	_assert_old_margins(box, why)


## A Theme's own lookup stops at the type, a Control's goes down the variation's bases.
func _box(theme: Theme, state: StringName, type: StringName) -> StyleBox:
	var at: StringName = type
	while not theme.has_stylebox(state, at) and theme.get_type_variation_base(at) != &"":
		at = theme.get_type_variation_base(at)
	return theme.get_stylebox(state, at)


func _font(theme: Theme, type: StringName) -> Color:
	var at: StringName = type
	while not theme.has_color(&"font_color", at) and theme.get_type_variation_base(at) != &"":
		at = theme.get_type_variation_base(at)
	return theme.get_color(&"font_color", at)


func _theme() -> Theme:
	return THEME


func _tile(id: String) -> ItemTile:
	return _sidebar.find_child("Tile_" + id, true, false) as ItemTile


func _publish(world: World, serial: int = 0) -> void:
	_runner.snapshot = Sw.snapshot(world, serial)
	_sidebar.refresh()
	await _settle()


func _settle() -> void:
	await await_idle_frame()
	await await_idle_frame()


## A new main scene at a profile, the drawer open, a base on the map.
func _open(profile: StringName) -> void:
	var used: UiMetrics = UiProfiles.by_name(profile)
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
	UiScale.set_override(used)
	get_window().size = used.window_size
	await await_idle_frame()
	_main = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	_main.get_node("MatchRunner").paused = true
	add_child(_main)
	await await_idle_frame()
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = _main.get_node("MatchRunner").scenario
	_sidebar = _main.get_node("Hud").find_child("BuildSidebar", true, false)
	_sidebar.open()
	await await_idle_frame()
	_sidebar.runner = _runner
	var world: World = Sw.world()
	Sw.own(world, BASE)
	await _publish(world)
