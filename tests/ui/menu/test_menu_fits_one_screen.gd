extends GdUnitTestSuite
## The guard that no menu scrolls (plan 2026-12-07-no-scroll-menus, section 3; row NS4), the
## MenuScreen half: every menu screen of the case table (`support/menu_fit_cases.gd`) opened for
## real, the way `test_menu_six_sizes.gd` does it, at the smallest phone (640x360 and 360x640 dp,
## with and without a 32 dp cutout), the 6-inch phone with the notch design and the six sizes. The
## pause menu, the result screen and the dialogs are `tests/ui/test_modal_fits_one_screen.gd`.
## After two settled frames each screen is measured (`Cases.find`): no ScrollContainer with a range,
## every visible control inside the safe rect, buttons and sliders 48 dp, no clipped word without
## an ellipsis. The main menu runs without a banner and with a consenting fake AdService, at the
## fake's 50 dp and at the real adaptive 54 dp, and every button stays 16 dp from the banner.
## A listed `STILL_SCROLLS` case must still overflow (the ratchet); `ALLOWED_SCROLL` holds the one
## named exception. The states walk (every tab, every pager page, every How to play section and
## licence) starts working when rows NS6 and NS8 land: until then a screen has no tabs or pager and
## the walk of those two is a no-op that a fixture proves.
## The scans keep a new screen from escaping: a global class under game/ that reaches MenuScreen or
## ModalFrame, a route of MenuRoutesDefaults, and a CanvasLayer screen each need a case.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const Cases: GDScript = preload("res://tests/ui/menu/support/menu_fit_cases.gd")
const AdBandAsserts: GDScript = preload("res://tests/ui/support/ad_band_asserts.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_start_flow.gd")
const FakeRank: GDScript = preload("res://tests/ui/support/fake_rank_progression.gd")
const FakeRestoreFlow: GDScript = preload("res://tests/ui/support/fake_restore_flow.gd")
const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const MissionFixture: GDScript = preload("res://tests/meta/support/mission_fixture.gd")
const MissionRig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const MusicFixtures: GDScript = preload("res://tests/view/audio/support/music_fixtures.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const SKIRMISH: String = DevRoutes.SKIRMISH_DERRICK
const SETTLE_FRAMES: int = 2
## A banner that loads needs a few frames more than a plain screen.
const BANNER_FRAMES: int = 4
const MAP_ID: StringName = &"kestrel_flats"
const PRICE: String = "kr 19,00"
const MAIN_CASES: Array[StringName] = [&"main", &"main_banner", &"main_banner_54", &"play", &"more"]
const PLAY_CASES: Array[StringName] = [
	&"skirmish", &"skirmish_picker", &"missions", &"briefing", &"tutorial", &"tutorial_next"
]
const SETTINGS_CASES: Array[StringName] = [
	&"rank", &"settings", &"settings_dev", &"settings_battle", &"music_picker"
]
const TEXT_CASES: Array[StringName] = [
	&"how_to_play_list",
	&"how_to_play_section",
	&"licences_list",
	&"licence_text",
	&"privacy_policy"
]
const OTHER_CASES: Array[StringName] = [
	&"restore",
	&"consent_form",
	&"consent_form_options",
	&"deploy_card",
	&"fake_ad",
	&"fake_billing"
]


class FakeMissionFlow:
	extends Node

	func start_mission(_def: MissionDef) -> Error:
		return OK


class FakeDeployFlow:
	extends Node
	signal match_loading(setup: MatchSetup)
	signal match_start_finished(error: Error)

	func current_runner() -> MatchRunner:
		return null


var _window_size_before: Vector2i
var _quit_on_go_back_before: bool = true
var _menu: Control
var _stack: MenuStack
var _screen: MenuScreen
var _layer: CanvasLayer
var _rank: Node
var _flow: Node
var _save: Node
var _progression: Node
var _store: Node
var _ad_harness: AdServiceHarness
var _ads: Node
var _extra: Array[Node] = []


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_quit_on_go_back_before = get_tree().quit_on_go_back
	PrefsRig.begin()
	_rank = FakeRank.new()
	_flow = FakeFlow.new()
	_save = (load(SAVE_SCRIPT) as GDScript).new()
	_save.call("set_path_override", PrefsRig.dir().path_join("fits_one_screen_save.cfg"))
	_progression = (load(SERVICE_SCRIPT) as GDScript).new()
	_progression.call("bind", _save, null, null, MissionFixture.catalog(6))
	_ad_harness = AdServiceHarness.new()
	_ads = null
	_store = null


func after_test() -> void:
	get_tree().quit_on_go_back = _quit_on_go_back_before
	_close()
	UiStateGuard.restore(get_window(), _window_size_before)
	for node: Node in [_rank, _flow, _progression, _save, _ads, _store] + _extra:
		if is_instance_valid(node):
			node.free()
	_extra.clear()
	_ad_harness.dispose()
	PrefsRig.end()


# ---- The cases, in groups (a test per case would pass the 20 public methods gdlint allows). ----


func test_the_main_menu_without_a_banner_and_with_one_of_50_and_54_dp() -> void:
	await _run_all(MAIN_CASES)


func test_the_screens_under_play() -> void:
	await _run_all(PLAY_CASES)


func test_rank_settings_and_the_music_picker() -> void:
	await _run_all(SETTINGS_CASES)


func test_how_to_play_and_the_licences_with_every_section_and_text() -> void:
	await _run_all(TEXT_CASES)


func test_the_restore_screen_and_the_full_screen_layers() -> void:
	await _run_all(OTHER_CASES)


## Every MenuScreen and CanvasLayer case of the table is run by a group above, and no other.
func test_every_case_of_the_table_is_in_a_group() -> void:
	var wanted: Array[StringName] = Cases.ids(Cases.MENU) + Cases.ids(Cases.LAYER)
	var have: Array[StringName] = (
		MAIN_CASES + PLAY_CASES + SETTINGS_CASES + TEXT_CASES + OTHER_CASES
	)
	wanted.sort()
	have.sort()
	assert_array(have).is_equal(wanted)


# ---- The runner. ----


func _run_all(ids: Array[StringName]) -> void:
	for id: StringName in ids:
		await _run(id)


## The case at every profile (and, for How to play and Licences, every section and text), then the
## ratchet: a listed case must still overflow somewhere, any other must overflow nowhere.
func _run(id: StringName) -> void:
	var found: Array[String] = []
	var profiles: Dictionary[StringName, UiMetrics] = Cases.profiles()
	for profile_name: StringName in profiles:
		if _walks_entries(id) and not Cases.walk_profiles().has(profile_name):
			continue  # Every entry at the six floors; the other sizes hold the list.
		found.append_array(await _at(id, profile_name, profiles[profile_name]))
	_judge(id, found)


func _judge(id: StringName, found: Array[String]) -> void:
	assert_str(Cases.verdict(id, found)).is_empty()


func _at(id: StringName, profile_name: StringName, profile: UiMetrics) -> Array[String]:
	await _open(id, profile)
	var label: String = "%s @ %s" % [id, profile_name]
	var out: Array[String] = []
	if _walks_entries(id):
		out.append_array(await _entries(id, label))
	else:
		out.append_array(await _measure(id, label))
		out.append_array(await Cases.walk_states(_root(id), label, _visit.bind(id)))
	_close()
	UiScale.clear_override()
	return out


## How to play's sections and the licence texts: each entry opened from the list, measured, closed.
func _entries(id: StringName, label: String) -> Array[String]:
	var out: Array[String] = []
	if id == &"how_to_play_section":
		return await _help_tree(id, label)
	var licences: LicencesScreen = _screen as LicencesScreen
	for tab: int in LicencesScreen.TAB_WORDS.size():
		var tab_label: String = "%s tab %d" % [label, tab]
		(licences.tabs.get_child(tab) as BaseButton).pressed.emit()
		await Cases.frames(SETTLE_FRAMES)
		for index: int in licences.entries_of(tab).size():
			await _open_entry(licences, index)
			out.append_array(await _measure(id, "%s #%d" % [tab_label, index]))
			assert_bool(licences.text_scroll != null).override_failure_message(tab_label).is_true()
			assert_bool(_screen.on_back()).override_failure_message(tab_label).is_true()
			await Cases.frames(1)
	return out


## Opens entry `index` of the open tab: turns the pager to its page and presses its row.
func _open_entry(licences: LicencesScreen, index: int) -> void:
	var title: String = licences.entries_of(licences.tab)[index].title.to_upper()
	assert_bool(await _press_row(title)).override_failure_message(title).is_true()


## How to play: every group, every section of it and every page of the section's text (and of a
## list that has pages), each measured; Back climbs a level at a time.
func _help_tree(id: StringName, label: String) -> Array[String]:
	var out: Array[String] = []
	var help: HelpDef = (_screen as HowToPlayScreen).help
	for group: StringName in HelpDef.GROUPS:
		var group_label: String = "%s %s" % [label, group]
		assert_bool(await _press_row(HowToPlayScreen.GROUP_TITLES[group])).is_true()
		out.append_array(await _measure(id, group_label))
		out.append_array(await Cases.walk_states(_screen, group_label, _visit.bind(id)))
		for section: HelpSectionDef in help.sections_of(group):
			assert_bool(await _press_row(section.title.to_upper())).is_true()
			var name_in: String = "%s %s" % [group_label, section.id]
			out.append_array(await Cases.walk_states(_screen, name_in, _visit.bind(id)))
			assert_bool(_screen.on_back()).is_true()
			await Cases.frames(1)
		assert_bool(_screen.on_back()).is_true()
		await Cases.frames(1)
	return out


## Presses the row reading `word`, turning the list's pages back first and then on until it shows.
func _press_row(word: String) -> bool:
	var prev: Button = _screen.find_child("PagerPrev", true, false) as Button
	while prev.is_visible_in_tree() and not prev.disabled:
		prev.pressed.emit()
		await Cases.frames(1)
	var next: Button = _screen.find_child(Cases.PAGER_NEXT, true, false) as Button
	while true:
		for button: Button in _list_buttons():
			if button.text == word:
				button.pressed.emit()
				await Cases.frames(SETTLE_FRAMES)
				return true
		if not next.is_visible_in_tree() or next.disabled:
			return false
		next.pressed.emit()
		await Cases.frames(1)
	return false


func _visit(label: String, id: StringName) -> Array[String]:
	return await _measure(id, label)


func _no_problems(_label: String) -> Array[String]:
	return []


## The open case's problems after it has settled, each with `label`.
func _measure(id: StringName, label: String) -> Array[String]:
	await Cases.frames(BANNER_FRAMES if id.begins_with("main") else SETTLE_FRAMES)
	var root: Node = _root(id)
	var allowed: ScrollContainer = null
	if Cases.ALLOWED_SCROLL.has(id) and _screen is LicencesScreen:
		allowed = (_screen as LicencesScreen).text_scroll  # The text's own scroll, not the screen's
	var found: Array[String] = Cases.find(root, allowed)
	if _ads != null and id.begins_with("main_banner"):
		var strip: Control = AdBandAsserts.strip_of(_ads)
		assert_object(strip).override_failure_message(label + ": no banner strip").is_not_null()
		found.append_array(Cases.banner_problems(root, strip))
		# The fake strip is whole pixels and the notch design's insets are fractions of a dp, so the
		# rects differ by a pixel or two there; the lining-up is pinned at the other profiles.
		if not label.contains("notch_design"):
			_assert_band(label)
	var out: Array[String] = []
	for line: String in found:
		out.append("%s: %s" % [label, line])
	return out


## The start-page band lines up with the banner at the safe bottom (P430), over the footer.
func _assert_band(label: String) -> void:
	var band: AdBannerBand = _screen.slot.get_child(0) as AdBannerBand
	assert_object(band).override_failure_message(label).is_not_null()
	if band != null:
		AdBandAsserts.assert_lines_up(self, band, _ads, _screen.scroll, band.gap_dp(), label)


func _root(id: StringName) -> Node:
	return _layer if _is_layer(id) else _screen


func _is_layer(id: StringName) -> bool:
	return Cases.ids(Cases.LAYER).has(id)


func _walks_entries(id: StringName) -> bool:
	return id == &"how_to_play_section" or id == &"licence_text"


func _list_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for node: Node in _screen.column.find_children("*", "Button", true, false):
		if node.is_visible_in_tree() and not node.is_queued_for_deletion():
			out.append(node as Button)
	return out


# ---- The openers. ----


func _open(id: StringName, profile: UiMetrics) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	if _is_layer(id):
		await _open_layer(id)
		return
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	MenuBackdrop.attach(_stack)  # Every screen is checked with the picture under it.
	if id == &"tutorial":
		_stack.push(_main_menu(false, 0))  # The tutorial opens over the main menu.
		await await_idle_frame()
	elif not id.begins_with("main"):
		_stack.push(MenuScreen.new())
		await await_idle_frame()
	_screen = _make_screen(id)
	_stack.push(_screen)
	await Cases.frames(SETTLE_FRAMES)


func _make_screen(id: StringName) -> MenuScreen:
	var made: MenuScreen = null
	match id:
		&"main":
			made = _main_menu(false, 0)
		&"main_banner":
			made = _main_menu(true, 0)
		&"main_banner_54":
			made = _main_menu(true, Cases.ADAPTIVE_BANNER_DP)
		&"play", &"more":
			made = _level(id)
		&"skirmish":
			var maps: MapSelect = MapSelect.new()
			maps.progression = _rank
			maps.flow = _flow
			maps.catalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
			made = maps
		&"skirmish_picker":
			made = _skirmish_picker()
		&"missions":
			var missions: MissionsScreen = MissionsScreen.new()
			missions.progression = _progression
			missions.flow = _track(FakeMissionFlow.new())
			made = missions
		&"briefing":
			made = _briefing()
		&"rank":
			var rank: RankScreen = RankScreen.new()
			rank.progression = _progression
			made = rank
		&"settings", &"settings_dev", &"settings_battle":
			made = _settings(id == &"settings_dev", id == &"settings_battle")
		&"music_picker":
			var picker: MusicPickerScreen = MusicPickerScreen.new()
			picker.catalog = MusicFixtures.catalog(12)
			picker.in_match = func() -> bool: return false
			made = picker
		&"how_to_play_list", &"how_to_play_section":
			made = HowToPlayScreen.new()  # No help: the real data.
		&"privacy_policy":
			made = PrivacyPolicyScreen.new()
		&"licences_list", &"licence_text":
			made = LicencesScreen.new()  # No catalog: the build's own.
		_:
			made = _make_flow_screen(id)
	return made


## A picker of 12 values, the last two locked: the most one stepper's level could ever hold.
func _skirmish_picker() -> MenuScreen:
	var picker: SkirmishPicker = SkirmishPicker.new()
	picker.heading = "MAP"
	picker.help = "Select map"
	picker.current = &"v0"
	for index: int in 12:
		var note: String = "RANK %d" % (index - 8) if index > 9 else ""
		var option: SkirmishPicker.Option = SkirmishPicker.Option.make(
			StringName("v%d" % index), "VALUE %d" % index, note
		)
		option.info = "One line about this value."
		option.pips = index % 3 + 1
		picker.options.append(option)
	# The MAP picker's SIZE row (P698), with every size the data could offer.
	picker.choices_caption = "SIZE"
	for size: String in ["SMALL", "MEDIUM", "LARGE"]:
		picker.choices.append(SkirmishPicker.Option.make(StringName(size.to_lower()), size))
	picker.choice = &"medium"
	return picker


## The screens that talk to a flow: the tutorial's two and the restore screen.
func _make_flow_screen(id: StringName) -> MenuScreen:
	var made: MenuScreen = null
	match id:
		&"tutorial":
			var tutorial: TutorialScreen = TutorialScreen.new()
			tutorial.flow = _flow
			made = tutorial
		&"tutorial_next":
			var next: TutorialNext = TutorialNext.new()
			next.flow = _flow
			made = next
		&"restore":
			var restore: RestoreScreen = RestoreScreen.new()
			restore.flow = _track(FakeRestoreFlow.new())
			made = restore
		_:
			fail("no opener for " + id)
			made = MenuScreen.new()
	return made


## The main menu with Continue and Missions shown (the tallest column). `banner`: a consenting
## fake AdService whose banner is `banner_dp` tall (0: the fake's own 50 dp); false: no consent,
## so no banner.
func _main_menu(banner: bool, banner_dp: int) -> MainMenu:
	_ads = _ad_harness.make(banner)
	if banner:
		_ads.fake_auto_close = false  # The strip stays, so the band can be lined up with it.
		if banner_dp > 0:
			AdServiceHarness.fake(_ads).banner_height = banner_dp
	add_child(_ads)
	var routes: MenuRoutes = MenuRoutes.new()
	MenuRoutesDefaults.register(routes)
	var main: MainMenu = MainMenu.new()
	main.routes = routes
	main.ad_service = _ads
	main.resume_check = func() -> bool: return true
	main.take_notice = func() -> StringName: return &""
	return main


## PLAY and MORE with the real routes and the six missions of the fixture.
func _level(id: StringName) -> MenuLevel:
	var routes: MenuRoutes = MenuRoutes.new()
	MenuRoutesDefaults.register(routes)
	var level: MenuLevel = null
	if id == &"play":
		var play: PlayLevel = PlayLevel.new()
		play.progression = _progression
		level = play
	else:
		var more: MoreLevel = MoreLevel.new()
		more.progression = _progression
		level = more
	level.routes = routes
	return level


func _settings(dev: bool, battle: bool = false) -> SettingsScreen:
	_store = CountingPurchaseService.new()
	_store.call("answer", PRICE)
	var settings: SettingsScreen = SettingsScreen.new()
	var routes: MenuRoutes = MenuRoutes.new()
	MenuRoutesDefaults.register(routes)
	settings.routes = routes
	settings.dev_enabled = func() -> bool: return dev
	settings.in_match = func() -> bool: return battle  # Opened from the pause menu: no ACCOUNT.
	settings.ad_service = _store
	return settings


func _briefing() -> MissionBriefing:
	var briefing: MissionBriefing = MissionBriefing.new()
	briefing.def = (_progression.get("missions") as MissionBook).catalog.find(&"c1m1")
	briefing.flow = _track(FakeMissionFlow.new())
	briefing.progression = _progression
	var scenario: ScenarioDef = (load(SKIRMISH) as ScenarioDef).duplicate()
	scenario.mission = MissionRig.mission()
	briefing.scenario = scenario
	return briefing


## A layer screen of the table, added to the suite so it lays itself out for the open profile.
func _open_layer(id: StringName) -> void:
	var noop: Callable = func() -> void: pass
	match id:
		&"consent_form", &"consent_form_options":
			_layer = FakeConsentForm.build(id == &"consent_form_options", noop, noop, noop)
		&"fake_ad":
			_layer = FakeAdPlaceholders.build_fullscreen(noop)
		&"fake_billing":
			_layer = FakeBillingSheet.build(PRICE, noop, noop, noop)
		&"deploy_card":
			var deploy: DeployCard = DeployCard.new()
			_layer = deploy
			add_child(deploy)
			var flow: FakeDeployFlow = _track(FakeDeployFlow.new())
			add_child(flow)
			deploy.attach(flow)
			var setup: MatchSetup = MatchSetup.new()
			setup.map_id = MAP_ID
			flow.match_loading.emit(setup)
			await Cases.frames(SETTLE_FRAMES)
			return
		_:
			fail("no layer opener for " + id)
			return
	add_child(_layer)
	await Cases.frames(SETTLE_FRAMES)


## Frees `node` after the test.
func _track(node: Node) -> Node:
	_extra.append(node)
	return node


func _close() -> void:
	if _layer != null:
		if is_instance_valid(_layer):
			remove_child(_layer)
			_layer.free()
		_layer = null
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
	_screen = null
	for node: Node in [_ads, _store]:
		if is_instance_valid(node):
			node.free()
	_ads = null
	_store = null
