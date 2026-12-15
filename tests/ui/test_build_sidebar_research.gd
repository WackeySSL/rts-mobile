extends GdUnitTestSuite
## The Research tab of the build drawer (plan P248, ADR 0036 section 2, ADR 0032) in the main scene
## at the six sizes of ScreenSizes.ALL, over a match whose Derrick League lists the two shipped
## upgrades (`FactionDef.upgrades` lists them since P249): there is no tab while
## the faction has no upgrade; with some it is a fifth tab inside the drawer with its name or icon
## (the rule of `_fit_tabs`), its cards are whole inside the drawer with their names in at most
## two lines and never cut, a locked card names the centre on its sash, a researched card says
## "Done" and a queued one does not queue again. A tap sends QUEUE through the controller's sink.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const Sw: GDScript = preload("res://tests/ui/support/sidebar_world.gd")
const TouchEvents: GDScript = preload("res://tests/support/touch_events.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const HEAVY: String = "heavy_bombs"
const PLATED: String = "plated_hull"
const SURVEY: String = "survey_eye"
const CENTRE: String = "fossil_engineering"

var _window_size_before: Vector2i
var _main: Node2D
var _runner: MatchRunner
var _sidebar: BuildSidebar
var _sent: Array[Command] = []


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


func test_there_is_no_research_tab_while_the_faction_lists_no_upgrade() -> void:
	await _open(ScreenSizes.ALL[0], false, [])
	assert_bool(_tab().visible).is_false()
	await _open(ScreenSizes.ALL[0], false, [CENTRE])
	assert_bool(_tab().visible).is_false()
	await _open(ScreenSizes.ALL[0], true, [])
	assert_bool(_tab().visible).is_true()
	var icon: TextureRect = _tab().find_child("Icon", true, false) as TextureRect
	assert_str(icon.texture.resource_path).is_equal("res://assets/art/svg/icons/tab_research.svg")


func test_five_tabs_fit_the_drawer_at_every_size_and_the_open_tab_keeps_its_name() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(size, true, [])
		_assert_tabs(str(size))
		_tap(_tab())
		await _settle()
		assert_int(_sidebar.tab).override_failure_message(str(size)).is_equal(World.Tab.RESEARCH)
		assert_bool(_tab().find_child("Name", true, false).visible).is_true()
		_assert_tabs(str(size) + " open")


## Which names show with tab `open` open (letters of the tabs, a dot for an icon alone) on the
## profile: every name where the row has the room; only the open tab's where it has not; none on
## the 320 dp phone for Structures and Research, short of room (Flight fits). P605: a name keeps
## `TAB_NAME_PAD_DP` each side, which the portrait phone's row cannot hold for all five names, so it
## shows the open tab's alone.
func _expected_names(profile: StringName, open: int) -> String:
	match profile:
		&"web_phone_small", &"web_phone_portrait", &"notch_design":
			return {0: "S....", 3: "...F.", 4: "....R"}[open]
		&"phone_320":
			return {0: ".....", 3: "...F.", 4: "....."}[open]
		&"android_410", &"android_440", &"android_480":
			return "?"  # Whatever fits: the row's rounding decides (`_fit_tabs`).
	return "SIVFR"


func test_the_tabs_fit_every_profile_with_five_tabs() -> void:
	var profiles: Dictionary[StringName, UiMetrics] = {}
	profiles.merge(UiProfiles.all())
	profiles.merge(UiProfiles.portrait())
	profiles.merge(UiProfiles.notch_design())
	for dpi: int in [410, 440, 480]:  # The 914 x 411 dp phone at densities by android_6in's 420.
		profiles[StringName("android_%d" % dpi)] = _phone_dp(dpi)
	profiles[&"phone_320"] = _phone_320()  # 296 dp of safe width: the narrowest supported phone.
	for profile: StringName in profiles:
		var metrics: UiMetrics = profiles[profile]
		await _open(metrics.window_size, true, [], metrics)
		for open: int in [World.Tab.STRUCTURES, World.Tab.FLIGHT, World.Tab.RESEARCH]:
			_sidebar.select_tab(open)
			await _settle()
			var why: String = "%s tab %d" % [profile, open]
			var names: String = _assert_tabs(why)  # The row within its room is asserted there.
			var expected: String = _expected_names(profile, open)
			if expected != "?":
				(
					assert_str(names)
					. override_failure_message("%s: names %s, expected %s" % [why, names, expected])
					. is_equal(expected)
				)


func test_the_cards_are_whole_inside_the_drawer_with_their_names_whole_in_one_or_two_lines(
) -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _check_cards(size, null)
	var phones: Array[UiMetrics] = [UiProfiles.all()[&"web_phone_small"]]
	phones.append(UiProfiles.notch_design()[&"notch_design"])
	phones.append(UiProfiles.notch_design()[&"notch_design_portrait"])
	phones.append(_phone_320())
	for metrics: UiMetrics in phones:
		await _check_cards(metrics.window_size, metrics)


## The Research cards at one size: inside `Items`, the caption inside the card and never trimmed:
## two lines exactly where the name's one-line width exceeds the caption, else one.
func _check_cards(size: Vector2i, metrics: UiMetrics) -> void:
	await _open(size, true, [CENTRE], metrics)
	_sidebar.select_tab(World.Tab.RESEARCH)
	await _settle()
	var items: Rect2 = (_sidebar.find_child("Items", true, false) as Control).get_global_rect()
	var shown: Array[String] = []
	for node: Node in _sidebar.find_children("Tile_*", "ItemTile", true, false):
		var tile: ItemTile = node as ItemTile
		if not tile.is_visible_in_tree():
			continue
		shown.append(tile.name)
		var at: String = "%s %s: %s" % [size, tile.name, tile.get_global_rect()]
		(
			assert_bool(items.grow(0.5).encloses(tile.get_global_rect()))
			. override_failure_message(at + " outside " + str(items))
			. is_true()
		)
		var caption: Label = tile.find_child("Caption", true, false) as Label
		(
			assert_bool(tile.get_global_rect().grow(0.5).encloses(caption.get_global_rect()))
			. override_failure_message(at + " caption out")
			. is_true()
		)
		var font: Font = caption.get_theme_font(&"font")
		var one_line: float = (
			font
			. get_string_size(
				caption.text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				caption.get_theme_font_size(&"font_size")
			)
			. x
		)
		var lines: int = 2 if one_line > caption.size.x else 1
		assert_int(caption.get_line_count()).override_failure_message(at + " lines").is_equal(lines)
		assert_int(caption.get_visible_line_count()).override_failure_message(at).is_equal(lines)
		var tall: float = caption.get_line_height() * lines
		assert_float(caption.size.y).override_failure_message(at + " clipped").is_greater_equal(
			tall - 0.5
		)
	assert_array(shown).override_failure_message(str(size)).is_equal(
		["Tile_" + HEAVY, "Tile_" + PLATED]
	)


## P846 (ADR 0062 section 5): the shipped Ironward list has a third card, Survey Eye. With the
## Draft Shop but no space centre it is locked and its band names the Skyrig; the card is whole in
## the drawer at every size.
func test_the_satellite_card_is_locked_and_names_the_space_centre_at_every_size() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(size, true, [CENTRE], null, true)
		_sidebar.select_tab(World.Tab.RESEARCH)
		await _settle()
		var at: String = str(size)
		var items: Rect2 = (_sidebar.find_child("Items", true, false) as Control).get_global_rect()
		var tile: ItemTile = _tile(SURVEY)
		assert_object(tile).override_failure_message(at + " no third card").is_not_null()
		assert_bool(tile.is_visible_in_tree()).override_failure_message(at).is_true()
		assert_int(tile.state).override_failure_message(at).is_equal(ItemTile.State.LOCKED)
		assert_str(tile.word()).override_failure_message(at).is_equal("Skyrig")
		assert_int(_tile(HEAVY).state).override_failure_message(at).is_equal(
			ItemTile.State.AVAILABLE
		)
		(
			assert_bool(items.grow(0.5).encloses(tile.get_global_rect()))
			. override_failure_message(at + " card outside " + str(items))
			. is_true()
		)
		var caption: Label = tile.find_child("Caption", true, false) as Label
		assert_str(caption.text).override_failure_message(at).is_equal("Survey Eye")
		(
			assert_bool(tile.get_global_rect().grow(0.5).encloses(caption.get_global_rect()))
			. override_failure_message(at + " caption out")
			. is_true()
		)
		assert_int(caption.get_line_count()).override_failure_message(at + " lines").is_equal(1)


func test_a_locked_card_names_the_centre_and_a_researched_card_says_done() -> void:
	await _open(ScreenSizes.ALL[1], true, [])  # No centre yet.
	_sidebar.select_tab(World.Tab.RESEARCH)
	await _settle()
	assert_int(_tile(HEAVY).state).is_equal(ItemTile.State.LOCKED)
	assert_str(_tile(HEAVY).word()).is_equal("Draft Shop")
	await _open(ScreenSizes.ALL[1], true, [CENTRE])
	_sidebar.select_tab(World.Tab.RESEARCH)
	await _settle()
	assert_int(_tile(HEAVY).state).is_equal(ItemTile.State.AVAILABLE)
	assert_int(_tile(PLATED).state).is_equal(ItemTile.State.AVAILABLE)
	assert_str((_tile(HEAVY).find_child("Cost", true, false) as Label).text).is_equal("800")
	_runner.snapshot.upgrades[1] = 1  # The first upgrade of the match: Heavy Bombs.
	_sidebar.refresh()
	await _settle()
	assert_int(_tile(HEAVY).state).is_equal(ItemTile.State.RESEARCHED)
	assert_str(_tile(HEAVY).word()).is_equal("Done")
	var done: ItemTile = _tile(HEAVY)
	assert_bool((done.find_child("Cost", true, false) as Control).visible).is_false()
	var banner: Label = done.find_child("Banner", true, false) as Label
	assert_bool(banner.visible).is_true()
	assert_str(banner.text).is_equal("Done")
	var lock: TextureRect = done.find_child("Lock", true, false) as TextureRect
	assert_bool(lock.visible).is_true()
	assert_str(lock.texture.resource_path).ends_with("glyph_check.svg")
	var sash: ItemTile.Sash = done.find_child("Sash", true, false) as ItemTile.Sash
	assert_bool(sash.visible).is_true()
	assert_bool(sash.banded).is_false()
	assert_bool((sash.find_child("SashText", true, false) as Control).visible).is_false()
	assert_int(_tile(PLATED).state).is_equal(ItemTile.State.AVAILABLE)  # The other is not.
	_tap_tile(HEAVY)
	assert_array(_sent).is_empty()  # Done: no order, a shake.
	assert_int(_tile(HEAVY).shakes).is_equal(1)
	_runner.snapshot.upgrades[1] = 0  # The bit clears: an upgrade to research again.
	_sidebar.refresh()
	await _settle()
	assert_int(done.state).is_equal(ItemTile.State.AVAILABLE)
	assert_bool(banner.visible).is_false()
	assert_bool(sash.visible).is_false()
	assert_bool(lock.visible).is_false()
	assert_str(lock.texture.resource_path).ends_with("glyph_lock.svg")
	assert_bool((done.find_child("Cost", true, false) as Control).visible).is_true()


func test_a_tap_queues_one_upgrade_and_a_queued_card_does_not_queue_again() -> void:
	await _open(ScreenSizes.ALL[1], true, [CENTRE])
	_sidebar.select_tab(World.Tab.RESEARCH)
	await _settle()
	_tap_tile(PLATED)
	assert_int(_sent.size()).is_equal(1)
	assert_int(_sent[0].type).is_equal(Command.Type.QUEUE)
	assert_array(_sent[0].payload).is_equal([_runner.snapshot.type_ids.find(StringName(PLATED))])
	_sent.clear()
	var tile: ItemTile = _tile(PLATED)
	tile.show_state(ItemTile.State.AVAILABLE, 1, 0.3)  # In the queue, 30 % along.
	_tap_tile(PLATED)
	assert_array(_sent).is_empty()
	assert_int(tile.shakes).is_equal(1)


## The 914 x 411 dp phone sideways at `dpi` (window = dp x dpi / 160).
func _phone_dp(dpi: int) -> UiMetrics:
	var size: Vector2i = Vector2i(roundi(914.0 * dpi / 160.0), roundi(411.0 * dpi / 160.0))
	var stretch: float = minf(size.x / 1280.0, size.y / 720.0)
	return UiMetrics.create("Android", dpi, 1.0, stretch, size, Rect2i())


## A 320 dp wide phone held upright, as `test_command_bar_chips` builds it.
func _phone_320() -> UiMetrics:
	var size: Vector2i = Vector2i(320, 640)
	var stretch: float = minf(size.x / 720.0, size.y / 1280.0)
	return UiMetrics.create("Linux", 96, 1.0, stretch, size, Rect2i())


func _tab() -> Button:
	return _main.get_node("Hud").find_child("TabResearch", true, false) as Button


func _tile(id: String) -> ItemTile:
	return _sidebar.find_child("Tile_" + id, true, false) as ItemTile


func _tap(control: Control) -> void:
	var at: Vector2 = control.get_global_rect().get_center()
	TouchEvents.press(get_viewport(), 0, at)
	TouchEvents.release(get_viewport(), 0, at)


func _tap_tile(id: String) -> void:
	_tap(_tile(id))


func _settle() -> void:
	await await_idle_frame()
	await await_idle_frame()


## Every visible tab: at least 48 dp each way, in the holder and in the HUD safe rect (with its
## 12 dp margin); the row's least width within `_row_room`; the name (when shown) whole inside its
## tab; the close chevron at least 48 dp, in the safe rect, clear of the tabs and of every other
## HUD control. Returns which names show, as "S I V F R" letters (a dot for an icon alone).
func _assert_tabs(why: String) -> String:
	var drawer: Rect2 = _sidebar.get_global_rect()
	var safe: Rect2 = SafeAreaMargin.rect_inside(
		get_viewport().get_visible_rect(), SafeAreaMargin.DEFAULT_MARGIN_DP
	)
	var shown: int = 0
	var rects: Array[Rect2] = []
	var names: String = ""
	var row: Control = _sidebar.find_child("Tabs", true, false) as Control
	(
		assert_float(row.get_combined_minimum_size().x)
		. override_failure_message(
			"%s: row %s, room %s" % [why, row.get_combined_minimum_size().x, _sidebar._row_room()]
		)
		. is_less_equal(_sidebar._row_room() + 0.01)
	)
	for node: Node in _sidebar.find_children("Tab*", "Button", true, false):
		var tab: Button = node as Button
		if not tab.is_visible_in_tree():
			continue
		shown += 1
		var rect: Rect2 = tab.get_global_rect()
		rects.append(rect)
		var at: String = "%s: %s %s in %s, safe %s" % [why, tab.name, rect, drawer, safe]
		assert_float(rect.size.x).override_failure_message(at).is_greater_equal(
			UiScale.dp(48.0) - 0.5
		)
		assert_float(rect.size.y).override_failure_message(at).is_greater_equal(
			UiScale.dp(48.0) - 0.5
		)
		assert_bool(drawer.grow(0.5).encloses(rect)).override_failure_message(at).is_true()
		assert_bool(safe.grow(0.5).encloses(rect)).override_failure_message(at).is_true()
		var label: Label = tab.find_child("Name", true, false) as Label
		names += String(tab.name).substr(3, 1) if label.visible else "."
		if not label.visible:
			continue
		var font: Font = label.get_theme_font(&"font")
		var wide: float = (
			font
			. get_string_size(
				label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label.get_theme_font_size(&"font_size")
			)
			. x
		)
		(
			assert_bool(rect.grow(0.5).encloses(label.get_global_rect()))
			. override_failure_message(at)
			. is_true()
		)
		assert_float(wide).override_failure_message(at + " name").is_less_equal(label.size.x + 0.5)
		# P605: the name keeps its inner padding: the tab is wider than the name by at least the
		# padding each side, so a name never touches the plate's edge or the next tab's frame.
		var pad: float = 2.0 * UiScale.dp(BuildSidebar.TAB_NAME_PAD_DP)
		(
			assert_float(rect.size.x - wide)
			. override_failure_message(
				(
					"%s: %s is %s wide for a name of %s, padding %s"
					% [at, tab.name, rect.size.x, wide, pad]
				)
			)
			. is_greater_equal(pad - 0.5)
		)
	assert_int(shown).override_failure_message(why).is_equal(5)
	_assert_close(why, safe, rects)
	return names


## The close chevron: 48 dp, inside the safe rect, off every tab and every other HUD control.
func _assert_close(why: String, safe: Rect2, tabs: Array[Rect2]) -> void:
	var close: Control = _sidebar.find_child("Close", true, false) as Control
	var rect: Rect2 = close.get_global_rect()
	var at: String = "%s: close %s, safe %s" % [why, rect, safe]
	assert_bool(close.is_visible_in_tree()).override_failure_message(at).is_true()
	assert_float(rect.size.x).override_failure_message(at).is_greater_equal(UiScale.dp(48.0) - 0.5)
	assert_float(rect.size.y).override_failure_message(at).is_greater_equal(UiScale.dp(48.0) - 0.5)
	assert_bool(safe.grow(0.5).encloses(rect)).override_failure_message(at).is_true()
	for other: Rect2 in tabs:
		assert_bool(other.intersects(rect)).override_failure_message(at + " meets a tab").is_false()
	for node: Node in _main.get_node("Hud").find_children("*", "Control", true, false):
		var control: Control = node as Control
		if (
			_sidebar.is_ancestor_of(control)
			or control == _sidebar
			or not control.is_visible_in_tree()
		):
			continue
		if (
			control is EconomyPill
			or control is GroupColumn
			or control is RadarScope
			or control is CommandBar
			or control is StrikeButton
			or control is RevealBadge
			or control is BuildButton
			or control is AttackToast
			or control is Minimap
		):
			var meets: bool = control.get_global_rect().intersects(rect)
			(
				assert_bool(meets)
				. override_failure_message(
					"%s meets %s %s" % [at, control.name, control.get_global_rect()]
				)
				. is_false()
			)


## A new main scene at `size` (under `metrics` when given) whose sidebar reads a snapshot of a
## match where player 1's Derrick League lists the two upgrades (`upgrades`) or none; `own` are
## the ids of the buildings and units player 1 holds besides the airfield. `shipped` keeps the
## faction file's own list (three cards since P846) whatever `upgrades` says.
func _open(
	size: Vector2i,
	upgrades: bool,
	own: Array[String],
	metrics: UiMetrics = null,
	shipped: bool = false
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
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = _main.get_node("MatchRunner").scenario
	_sidebar = _main.get_node("Hud").find_child("BuildSidebar", true, false)
	_sidebar.open()
	await await_idle_frame()
	_sidebar.runner = _runner
	var controller: PlayerController = _main.get_node("PlayerController")
	_sent.clear()
	controller.command_sink = func(command: Command) -> void: _sent.append(command)
	var spawns: Array[SpawnDef] = [Rig.spawn(1, "fossil_airfield", 2, 2)]
	for at: int in own.size():
		spawns.append(Rig.spawn(1, own[at], 8 + 4 * at, 2))
	spawns.append(Rig.spawn(2, "renew_hq", 20, 20))
	var scenario: ScenarioDef = Rig.scenario(spawns)
	var fossil: FactionDef = (load("res://data/factions/fossil.tres") as FactionDef).duplicate()
	var listed: Array[UpgradeDef] = []
	if upgrades:
		listed.append(load("res://data/upgrades/%s.tres" % HEAVY) as UpgradeDef)
		listed.append(load("res://data/upgrades/%s.tres" % PLATED) as UpgradeDef)
	if not shipped:
		fossil.upgrades = listed
	var factions: Array[FactionDef] = [null, fossil, load("res://data/factions/renew.tres")]
	scenario.factions = factions
	_runner.snapshot = Sw.snapshot(World.from_scenario(scenario))
	_sidebar.refresh()
	await _settle()
