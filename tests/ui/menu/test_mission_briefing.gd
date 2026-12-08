extends GdUnitTestSuite
## The mission briefing (plan P709, ADR 0056 section 14) over the Missions screen on a crafted
## catalog, its scenario a skirmish map with the P701 rig's mission: the title, the sides ("You" /
## "Enemy" with the side words), the objectives told at the start (primary, the conditions, then
## BONUS; never a hidden one), the map picture, the areas outlined only for shown objectives; the
## best stars and time only once won; START starts once and Back returns to the list; at the six
## sizes on each phone's own dp START is the one primary button, 64 dp or more, inside the safe
## area.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const Fixture: GDScript = preload("res://tests/meta/support/mission_fixture.gd")
const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const SKIRMISH: String = DevRoutes.SKIRMISH_DERRICK
const TOLERANCE_PX: float = 0.5


class FakeFlow:
	extends Node
	var started: Array[StringName] = []
	var result: Error = OK  ## What start_mission answers (ERR_BUSY: the flow was busy).

	func start_mission(def: MissionDef) -> Error:
		started.append(def.id)
		if result != OK:  # A busy flow answers at once.
			return result
		await get_tree().process_frame
		return OK


var _window_size_before: Vector2i
var _dir: String = ""
var _menu: Control
var _stack: MenuStack
var _briefing: MissionBriefing
var _save: Node
var _progression: Node
var _flow: FakeFlow


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	UiStateGuard.restore(get_window(), _window_size_before)


func before_test() -> void:
	_dir = "user://test_mission_briefing_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	_save = (load(SAVE_SCRIPT) as GDScript).new()
	_save.call("set_path_override", _dir.path_join("save.cfg"))
	_progression = (load(SERVICE_SCRIPT) as GDScript).new()
	_progression.call("bind", _save, null, null, Fixture.catalog(6))
	_flow = FakeFlow.new()
	add_child(_flow)


func after_test() -> void:
	_close()
	UiStateGuard.restore(get_window(), _window_size_before)
	for node: Node in [_save, _progression, _flow]:
		if is_instance_valid(node):
			node.free()
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	DirAccess.remove_absolute(_dir)


## The title, the sides, the objectives in order (the hidden one left out) and the picture.
func test_the_briefing_shows_the_mission_and_its_objectives() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	assert_str((_briefing.find_child("Title", true, false) as Label).text).is_equal("COLD START")
	var sides: Array[String] = _texts(_briefing.find_child("Sides", true, false))
	assert_array(sides).is_equal(["You · IRONWARD", "Enemy · FACET"])
	var lines: Array[String] = _texts(_briefing.find_child("Objectives", true, false))
	(
		assert_array(lines)
		. is_equal(
			[
				"mission.test.kill",
				"mission.test.collect",
				"mission.test.keep",
				"BONUS · mission.test.visit",
			]
		)
	)
	assert_object(_briefing.find_child("MapPreview", true, false)).is_not_null()
	assert_object(_briefing.find_child("Best", true, false)).is_null()  # Not won yet.
	var commander: Label = _briefing.find_child("Commander", true, false)
	assert_str(commander.text).is_equal("Commander Ada Ferrow")
	assert_bool(_briefing.slot.has_band()).is_false()  # No ad here (ADR 0056 section 16).


## The map's labels (Michael's "ret"): a YOU and an ENEMY pin at the starts; a badge per place of
## each shown objective with an area, numbered in the list's order (collect 1; visit 2 on both its
## places), the hidden `hold` none, and objectives with no place none; the list carries the same
## numbers; the dashed line runs from YOU to badge 1.
func test_the_map_and_the_list_share_the_numbers() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var labels: BriefingMap = _briefing.find_child("BriefingMap", true, false)
	var tags: Array = labels.starts.map(func(start: Dictionary) -> String: return start["tag"])
	assert_array(tags).is_equal(["YOU", "ENEMY"])
	var numbers: Array = labels.places.map(func(place: Dictionary) -> int: return place["number"])
	assert_array(numbers).is_equal([1, 2, 2])
	var yard: Vector2 = Vector2(9, 9) + Vector2(3, 2) * 0.5
	assert_vector(labels.places[0]["cell"]).is_equal(yard)
	assert_int(labels.route_to).is_equal(0)
	# Nothing hides another: collect's 1 and visit's 2 share `yard`, so one steps aside.
	var font: Font = labels.get_theme_font(&"font", &"Label")
	var points: PackedVector2Array = labels.badge_points(
		font, labels.get_theme_font_size(&"font_size", &"Label")
	)
	var reach: float = UiScale.dp(BriefingMap.PIN_DP + BriefingMap.EDGE_DP) * 2.0 - TOLERANCE_PX
	for index: int in points.size():
		for other: int in range(index + 1, points.size()):
			assert_float(points[index].distance_to(points[other])).is_greater_equal(reach)
		assert_bool(labels.picture_rect().has_point(points[index])).is_true()
		for start: Dictionary in labels.starts:
			assert_float(points[index].distance_to(labels.to_px(start["cell"]))).is_greater_equal(
				reach
			)
	var rows: Array[Node] = (_briefing.find_child("Objectives", true, false) as Node).get_children()
	var shown: Array = []
	for row: Node in rows:
		var badge: NumberBadge = row.get_child(0) as NumberBadge
		shown.append(badge.number if badge.modulate.a > 0.0 else 0)
	assert_array(shown).is_equal([0, 1, 0, 2])  # kill, collect, keep, BONUS visit.


## A tag moves aside before a badge does (Michael's look, 2026-12-01): at the six sizes each tag
## stays inside the map and covers no other tag.
func test_the_tags_stay_on_the_map_and_apart() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		var label: String = str(size)
		await _open(size)
		var labels: BriefingMap = _briefing.find_child("BriefingMap", true, false)
		var plates: Array[Rect2] = labels.tag_plates(
			labels.get_theme_font(&"font", &"Label"),
			labels.get_theme_font_size(&"font_size", &"Label")
		)
		assert_int(plates.size()).override_failure_message(label).is_equal(2)
		for plate: Rect2 in plates:
			var bounds: Rect2 = Rect2(Vector2.ZERO, labels.size)
			assert_bool(bounds.encloses(plate)).override_failure_message(label).is_true()
		assert_bool(plates[0].intersects(plates[1])).override_failure_message(label).is_false()
		_close()
		await await_idle_frame()


## A tag whose right side would cover a badge's place goes left, and the badge keeps its place;
## with the place on the left the tag stays right; with both sides blocked it stays inside.
func test_a_tag_moves_aside_before_a_badge() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var labels: BriefingMap = auto_free(BriefingMap.new())
	_briefing.add_child(labels)
	labels.set_anchors_preset(Control.PRESET_TOP_LEFT)  # A free size for the test's map.
	labels.size = Vector2(400, 400)
	labels.cells = Vector2i(40, 40)  # 10 px a tile.
	labels.starts = [{"cell": Vector2(20, 20), "colour": Color.WHITE, "tag": "ENEMY"}]
	var font: Font = labels.get_theme_font(&"font", &"Label")
	var font_size: int = labels.get_theme_font_size(&"font_size", &"Label")
	var pin: Vector2 = labels.to_px(Vector2(20, 20))
	for side: int in [1, -1]:
		var cell: Vector2 = Vector2(20 + side * 8, 20)  # 80 px beside the pin.
		labels.places = [{"cell": cell, "number": 1}]
		var plate: Rect2 = labels.tag_plates(font, font_size)[0]
		var home: Vector2 = labels.to_px(cell)
		assert_float(signf(plate.get_center().x - pin.x)).is_equal(float(-side))
		assert_vector(labels.badge_points(font, font_size)[0]).is_equal(home)
	labels.places = [{"cell": Vector2(28, 20), "number": 1}, {"cell": Vector2(12, 20), "number": 2}]
	var blocked: Rect2 = labels.tag_plates(font, font_size)[0]
	assert_float(blocked.position.x).is_greater(pin.x)  # Neither side clear: right, as before.
	var stepped: Vector2 = labels.badge_points(font, font_size)[0]  # So badge 1 steps off it.
	assert_vector(stepped).is_not_equal(labels.to_px(Vector2(28, 20)))
	var width: float = UiScale.dp(BriefingMap.PIN_DP + BriefingMap.EDGE_DP) * 2.0
	assert_float(stepped.distance_to(labels.to_px(Vector2(28, 20)))).is_less(width)  # A nudge.
	assert_float(stepped.distance_to(stepped.clamp(blocked.position, blocked.end))).is_greater(0.0)
	# Two tags side by side: the second takes the side the first leaves free.
	labels.places = []
	labels.starts.append({"cell": Vector2(20, 21), "colour": Color.WHITE, "tag": "YOU"})
	var pair: Array[Rect2] = labels.tag_plates(font, font_size)
	assert_float(pair[1].end.x).is_less(labels.to_px(Vector2(20, 21)).x)
	# At the right edge with a place on the left: the left side all the same, inside the map.
	labels.starts.resize(1)
	labels.starts[0]["cell"] = Vector2(39, 20)
	labels.places = [{"cell": Vector2(31, 20), "number": 1}]
	assert_float(labels.tag_plates(font, font_size)[0].end.x).is_less(
		labels.to_px(Vector2(39, 20)).x
	)


## A place between two pins: its badge moves up or down a little, not past a pin; a place at
## the map's top edge with a pin under it stays inside the picture.
func test_a_squeezed_badge_moves_a_little_and_stays_on_the_map() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var labels: BriefingMap = auto_free(BriefingMap.new())
	_briefing.add_child(labels)
	labels.set_anchors_preset(Control.PRESET_TOP_LEFT)
	labels.size = Vector2(400, 400)
	labels.cells = Vector2i(40, 40)  # 10 px a tile.
	var font: Font = labels.get_theme_font(&"font", &"Label")
	var font_size: int = labels.get_theme_font_size(&"font_size", &"Label")
	var radius: float = UiScale.dp(BriefingMap.PIN_DP + BriefingMap.EDGE_DP)
	labels.starts = [
		{"cell": Vector2(17, 20), "colour": Color.WHITE, "tag": "A"},
		{"cell": Vector2(23, 20), "colour": Color.WHITE, "tag": "B"},
	]
	labels.places = [{"cell": Vector2(20, 20), "number": 1}]
	var at: Vector2 = labels.badge_points(font, font_size)[0]
	assert_float(absf(at.x - labels.to_px(Vector2(20, 20)).x)).is_less(radius)
	# A place at the top edge with a pin just under it: up would be nearer, but off the map.
	labels.starts = [{"cell": Vector2(20, 4), "colour": Color.WHITE, "tag": "A"}]
	labels.places = [{"cell": Vector2(20, 0.5), "number": 1}]
	at = labels.badge_points(font, font_size)[0]
	assert_bool(labels.picture_rect().grow(-radius + TOLERANCE_PX).has_point(at)).is_true()


## The skirmish's map preview is untouched by the briefing's labels: the same pixels as before.
func test_the_skirmish_preview_is_unchanged() -> void:
	var expected: Dictionary[String, int] = {
		DevRoutes.SKIRMISH_DERRICK: 294433588,
		DevRoutes.SKIRMISH_LUMEN: 1383613635,
	}
	for path: String in expected:
		var image: Image = MapPreview.build(load(path) as ScenarioDef)
		assert_int(hash(image.get_data())).override_failure_message(path).is_equal(expected[path])


## The outlined areas are those a shown objective names; an area only a hidden objective names is
## not drawn (the fog of the mission's plan).
func test_only_the_shown_objectives_areas_are_outlined() -> void:
	var rules: MissionRulesDef = Rig.mission()
	assert_array(MissionBriefing.shown_areas(rules)).contains_exactly([&"home", &"yard"])
	for objective: MissionObjectiveDef in rules.objectives:
		if objective.id == &"visit":
			objective.areas = [&"home"]
		elif objective.id == &"collect":
			objective.area = &""  # Now only the hidden `hold` names `yard`.
			objective.areas = [&"yard"]  # Not a VISIT: MissionLoad keeps no areas for it.
	assert_array(MissionBriefing.shown_areas(rules)).contains_exactly([&"home"])


## The picture itself: with only the hidden `hold` naming `yard`, the yard's border texel is not
## the outline's colour and `home`'s is; the skirmish's kept picture is untouched by the outlines.
func test_the_picture_outlines_only_the_shown_areas() -> void:
	var rules: MissionRulesDef = Rig.mission()
	for objective: MissionObjectiveDef in rules.objectives:
		if objective.id == &"visit":
			objective.areas = [&"home"]
		elif objective.id == &"collect":
			objective.area = &""
	await _open(ScreenSizes.LANDSCAPE[0], rules)
	var preview: TextureRect = _briefing.find_child("MapPreview", true, false)
	var image: Image = preview.texture.get_image()
	for area: MissionAreaDef in rules.areas:
		var texel: Color = image.get_pixelv(area.origin_tile * MapPreview.PX_PER_CELL)
		var outlined: bool = _near(texel, MissionMarkers.COLOUR)
		assert_bool(outlined).override_failure_message(String(area.id)).is_equal(area.id == &"home")
	var kept: Image = MapPreview.image_for(SKIRMISH)
	var before: PackedByteArray = kept.get_data()
	var areas: Array[Rect2i] = [Rect2i(Vector2i(4, 4), Vector2i(3, 3))]
	MapPreview.with_areas(kept, areas)
	assert_bool(MapPreview.image_for(SKIRMISH).get_data() == before).is_true()


## Once won: the best stars lit and "2/3", and the best time.
func test_the_best_stars_and_time_show_once_won() -> void:
	var progress: MissionProgress = (_progression.get("missions") as MissionBook).progress()
	progress.record_win(&"c1m1", 2, 252 * Sim.TICK_RATE, 0, 0)
	_save.call("set_section", MissionProgress.SECTION, progress.to_section())
	await _open(ScreenSizes.LANDSCAPE[0])
	var best: Array[String] = _texts(_briefing.find_child("Best", true, false))
	assert_array(best).is_equal(["2/3", "Best time 4:12"])


## START starts the mission once and reads STARTING meanwhile; Back is held then. The back link
## returns to the Missions screen.
func test_start_once_and_back_to_the_list() -> void:
	await _open(ScreenSizes.PORTRAIT[1])
	var start: Button = _briefing.find_child("StartButton", true, false)
	assert_str(start.text).is_equal("START MISSION")
	start.pressed.emit()
	start.pressed.emit()
	assert_bool(_briefing.on_back()).is_true()
	assert_bool(start.disabled).is_true()
	await await_idle_frame()
	assert_array(_flow.started).is_equal([&"c1m1"])
	_close()
	await _open(ScreenSizes.PORTRAIT[1])
	_briefing.back_link.pressed.emit()
	for _frame: int in range(3):
		await await_idle_frame()
	assert_object(_stack.current() as MissionsScreen).is_not_null()


## A flow that answers ERR_BUSY: START is enabled again with its words back, and Back is free.
func test_a_refused_start_gives_start_and_back_again() -> void:
	await _open(ScreenSizes.PORTRAIT[1])
	_flow.result = ERR_BUSY
	var start: Button = _briefing.find_child("StartButton", true, false)
	await (
		assert_error(func() -> void: start.pressed.emit())
		. is_push_warning("MissionBriefing: mission c1m1 did not start (Busy)")
	)
	assert_array(_flow.started).is_equal([&"c1m1"])
	assert_bool(start.disabled).is_false()
	assert_str(start.text).is_equal("START MISSION")
	assert_bool(_briefing.on_back()).is_false()


## At the six sizes on each phone's dp: START is the only MenuPrimary, at least 64 dp tall, and
## stands inside the safe area, in the footer bar beside the back link, so a long briefing that
## scrolls never hides it.
func test_start_is_the_one_primary_and_in_view_at_six_sizes() -> void:
	var profiles: Array[UiMetrics] = []
	for size: Vector2i in ScreenSizes.ALL:
		profiles.append(_profile(size))
	profiles.append_array(UiProfiles.notch_design().values())  # Insets: the safe rect matters.
	for profile: UiMetrics in profiles:
		await _open_with(profile)
		var label: String = "%s %s" % [profile.window_size, profile.safe_area]
		var primaries: Array[Node] = _briefing.find_children("*", "Button", true, false).filter(
			func(node: Node) -> bool: return (node as Button).theme_type_variation == &"MenuPrimary"
		)
		assert_int(primaries.size()).override_failure_message(label).is_equal(1)
		var start: Button = _briefing.find_child("StartButton", true, false)
		var rect: Rect2 = start.get_global_rect()
		var full: Rect2 = _briefing.get_viewport().get_visible_rect()
		var safe: Rect2 = UiScale.safe_rect_base().intersection(full).grow(TOLERANCE_PX)
		assert_bool(safe.encloses(rect)).override_failure_message("%s %s" % [label, rect]).is_true()
		assert_float(rect.size.y).override_failure_message(label).is_greater_equal(
			UiScale.dp(MissionBriefing.START_DP.y) - TOLERANCE_PX
		)
		# No label wrapped to a column of letters: each shown one is wider than its widest word.
		for node: Node in _briefing.find_children("*", "Label", true, false):
			var line: Label = node as Label
			if not line.is_visible_in_tree() or line.text.length() < 4:
				continue
			var font: Font = line.get_theme_font("font")
			var font_size: int = line.get_theme_font_size("font_size")
			var widest: float = 0.0
			for word: String in line.text.split(" "):
				widest = maxf(widest, font.get_string_size(word, 0, -1.0, font_size).x)
			(
				assert_float(line.size.x)
				. override_failure_message("%s '%s'" % [label, line.text])
				. is_greater_equal(widest - TOLERANCE_PX)
			)
		# Sideways the picture fills the room between the title block and the footer (at least
		# 70 % of it); upright it is never under its least side.
		var picture: Rect2 = (
			(_briefing.find_child("MapPreview", true, false) as Control).get_global_rect()
		)
		var body_top: float = (_briefing._body as Control).get_global_rect().position.y
		var room: float = _briefing.footer.get_global_rect().position.y - body_top
		if profile.window_size.x > profile.window_size.y:
			(
				assert_float(picture.size.y)
				. override_failure_message("%s picture %s room %s" % [label, picture.size.y, room])
				. is_greater_equal(room * 0.7)
			)
		assert_float(picture.size.y).is_greater_equal(
			UiScale.dp(MissionBriefing.PREVIEW_DP) - TOLERANCE_PX
		)
		# In the footer bar, beside the back link: in view however far the words scroll.
		(
			assert_bool(_briefing.footer.is_ancestor_of(start))
			. override_failure_message(label)
			. is_true()
		)
		_close()


## The menu at `size` (its phone's dp), the Missions screen and over it the briefing of `c1m1`
## with the skirmish map and the rig's mission.
## Two tabs (NS15): MAP & GOALS open first with the map, the title, the hook and the objectives;
## BRIEFING with the sides, the commander and the paged text, which carries the briefing and the
## chapter's title and hook (moved from the Missions screen). The pager shows only on BRIEFING and
## only while its text has two pages or more, and turns that text.
func test_the_two_tabs_split_the_briefing() -> void:
	await _open_with(UiProfiles.smallest_phone()[&"smallest"])
	var words: Array[String] = []
	for button: Node in _briefing.tabs.get_children():
		words.append((button as Button).tooltip_text)
	assert_array(words).is_equal(["MAP & GOALS", "BRIEFING"])
	assert_int(_briefing.tabs.selected).is_equal(0)
	var goals: Control = _briefing.panes[0]
	var brief: Control = _briefing.panes[1]
	for part: String in ["MapPreview", "Title", "Hook", "Objectives"]:
		assert_bool(goals.is_ancestor_of(goals.find_child(part, true, false))).is_true()
	for part: String in ["Sides", "Commander", "BriefText"]:
		assert_bool(brief.is_ancestor_of(brief.find_child(part, true, false))).is_true()
	assert_bool(goals.visible and not brief.visible).is_true()
	assert_bool(_briefing.pager.visible).is_false()
	_briefing.tabs.select(1)
	await await_idle_frame()
	assert_bool(brief.visible and not goals.visible).is_true()
	var text: PagedText = _briefing.brief_text
	assert_bool(_briefing.pager.visible).is_equal(text.pages() > 1)
	var shown: Array[String] = []
	for page: int in text.pages():
		for label: Label in text.body_labels():
			if label.visible:
				shown.append(label.text)
		_briefing.pager_next.pressed.emit()
	var chapter_hook: String = tr(MissionText.chapter_key(1, "hook"))
	assert_bool(" ".join(shown).contains(chapter_hook.left(20))).is_true()
	_briefing.tabs.select(0)
	assert_bool(_briefing.pager.visible).is_false()


## An objective line is 24 dp (the plan's budget): the list's badge is drawn 24 dp across, the
## map's stays 32.
func test_an_objective_line_is_24_dp() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	for row: Node in (_briefing.find_child("Objectives", true, false) as Node).get_children():
		var badge: NumberBadge = row.get_child(0) as NumberBadge
		assert_float(badge.size.y).is_equal_approx(UiScale.dp(24.0), 0.5)
		assert_float((row as Control).size.y).is_less_equal(UiScale.dp(24.0) + 0.5)


func _open(size: Vector2i, rules: MissionRulesDef = null) -> void:
	await _open_with(_profile(size), rules)


func _open_with(profile: UiMetrics, rules: MissionRulesDef = null) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_stack.push(MenuScreen.new())
	var list: MissionsScreen = MissionsScreen.new()
	list.progression = _progression
	list.flow = _flow
	_stack.push(list)
	_briefing = MissionBriefing.new()
	_briefing.def = (_progression.get("missions") as MissionBook).catalog.find(&"c1m1")
	_briefing.flow = _flow
	_briefing.progression = _progression
	var scenario: ScenarioDef = (load(SKIRMISH) as ScenarioDef).duplicate()
	scenario.mission = rules if rules != null else Rig.mission()
	_briefing.scenario = scenario
	_stack.push(_briefing)
	for _frame: int in range(4):
		await await_idle_frame()


static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.02


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


## The visible labels under `node`, in tree order.
func _texts(node: Node) -> Array[String]:
	var out: Array[String] = []
	for child: Node in node.find_children("*", "Label", true, false):
		if (child as Label).visible:
			out.append((child as Label).text)
	return out


func _profile(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	return null
