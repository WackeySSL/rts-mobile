extends RefCounted
## The case table and the measuring of the "no menu scrolls" guard (plan 2026-12-07-no-scroll-menus,
## section 3; row NS4). Not a test suite. Two suites read it:
## `tests/ui/menu/test_menu_fits_one_screen.gd` (the MenuScreen cases, the screen-list scans and
## the CanvasLayer screens) and `tests/ui/test_modal_fits_one_screen.gd` (the pause menu, the
## result screen and the confirm dialogs, which build the battle scene).
##
## A case has an `id`, a `kind` (`MENU`, `MODAL` or `LAYER`), the global `classes` it covers and
## the `routes` of `MenuRoutesDefaults` it opens. Its opener lives in the suite of its kind (it
## needs the suite's frames and fakes). A screen that no case covers fails the scan, so a new
## screen cannot escape the guard.
##
## What counts as overflow (`find`, after the screen has settled):
## 1. a visible `ScrollContainer` whose child is taller or wider than the view, or whose bar has a
##    range (the one named exception, `ALLOWED_SCROLL`, has its own rules);
## 2. a visible control outside `UiScale.safe_rect_base()` (a control that fills the whole
##    viewport, the backdrop and the frames, is the screen's own and is left out);
## 3. a visible button or slider under 48 dp in either direction;
## 4. a visible label that clips its text and has no ellipsis (a word cut with nothing to show it).
## `banner_problems` adds the banner rule: every visible button stays 16 dp from the banner strip.

const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")

const TOLERANCE_PX: float = 0.5
const TOUCH_DP: float = 48.0
## The admob-policy floor between a button and the banner (dp).
const BANNER_GAP_DP: float = 16.0
## The narrowest an allowed scroll's visible bar may be (dp).
const ALLOWED_BAR_DP: float = 8.0
## The banner's real adaptive height on a 360 dp tall phone is about 54 dp; the fake draws 50.
const ADAPTIVE_BANNER_DP: int = 54
## A screen that fills the whole viewport is chrome (the backdrop, the frame), not content.
const FILL_TOLERANCE_PX: float = 1.0

const MENU: StringName = &"menu"
const MODAL: StringName = &"modal"
const LAYER: StringName = &"layer"

## How a tab bar and a pager are found on a screen (rows NS6 and NS8 build them): a node whose
## script's global class is TABS_CLASS (or that carries the meta `menu_tabs`) holds one toggle
## button per tab; a button named PAGER_NEXT steps to the next page and is disabled or hidden on
## the last. The row that builds either renames these in the same change.
const TABS_CLASS: StringName = &"MenuTabs"
const TABS_META: StringName = &"menu_tabs"
const PAGER_NEXT: String = "PagerNext"
const MAX_PAGES: int = 200

## The case table. `classes` are global class names, `routes` are `MenuRoutes` ids.
const CASES: Array[Dictionary] = [
	{"id": &"main", "kind": MENU, "classes": [&"MainMenu"], "routes": []},
	{"id": &"main_banner", "kind": MENU, "classes": [&"MainMenu"], "routes": []},
	{"id": &"main_banner_54", "kind": MENU, "classes": [&"MainMenu"], "routes": []},
	{"id": &"play", "kind": MENU, "classes": [&"MenuLevel", &"PlayLevel"], "routes": [&"play"]},
	{"id": &"more", "kind": MENU, "classes": [&"MoreLevel"], "routes": [&"more"]},
	{"id": &"skirmish", "kind": MENU, "classes": [&"MapSelect"], "routes": [&"skirmish"]},
	{"id": &"skirmish_picker", "kind": MENU, "classes": [&"SkirmishPicker"], "routes": []},
	{"id": &"missions", "kind": MENU, "classes": [&"MissionsScreen"], "routes": [&"missions"]},
	{"id": &"briefing", "kind": MENU, "classes": [&"MissionBriefing"], "routes": []},
	{"id": &"rank", "kind": MENU, "classes": [&"RankScreen"], "routes": [&"rank"]},
	{"id": &"settings", "kind": MENU, "classes": [&"SettingsScreen"], "routes": [&"settings"]},
	{"id": &"settings_dev", "kind": MENU, "classes": [&"SettingsScreen"], "routes": []},
	{"id": &"settings_battle", "kind": MENU, "classes": [&"SettingsScreen"], "routes": []},
	{"id": &"music_picker", "kind": MENU, "classes": [&"MusicPickerScreen"], "routes": []},
	{"id": &"tutorial", "kind": MENU, "classes": [&"TutorialScreen"], "routes": [&"tutorial"]},
	{
		"id": &"tutorial_next",
		"kind": MENU,
		"classes": [&"TutorialNext"],
		"routes": [&"tutorial_next"]
	},
	{
		"id": &"how_to_play_list",
		"kind": MENU,
		"classes": [&"HowToPlayScreen"],
		"routes": [&"how_to_play"]
	},
	{"id": &"how_to_play_section", "kind": MENU, "classes": [&"HowToPlayScreen"], "routes": []},
	{"id": &"licences_list", "kind": MENU, "classes": [&"LicencesScreen"], "routes": [&"licences"]},
	{"id": &"licence_text", "kind": MENU, "classes": [&"LicencesScreen"], "routes": []},
	{"id": &"restore", "kind": MENU, "classes": [&"RestoreScreen"], "routes": [&"continue"]},
	{"id": &"consent_form", "kind": LAYER, "classes": [&"FakeConsentForm"], "routes": []},
	{"id": &"deploy_card", "kind": LAYER, "classes": [&"DeployCard"], "routes": []},
	{"id": &"fake_ad", "kind": LAYER, "classes": [&"FakeAdPlaceholders"], "routes": []},
	{"id": &"fake_billing", "kind": LAYER, "classes": [&"FakeBillingSheet"], "routes": []},
	{"id": &"pause", "kind": MODAL, "classes": [&"PauseMenu"], "routes": []},
	{"id": &"pause_mission", "kind": MODAL, "classes": [&"PauseMenu"], "routes": []},
	{"id": &"result_skirmish", "kind": MODAL, "classes": [&"ResultScreen"], "routes": []},
	{"id": &"result_skirmish_offer", "kind": MODAL, "classes": [&"ResultScreen"], "routes": []},
	{"id": &"result_mission", "kind": MODAL, "classes": [&"ResultScreen"], "routes": []},
	{"id": &"result_worst", "kind": MODAL, "classes": [&"ResultScreen"], "routes": []},
	{"id": &"result_lost", "kind": MODAL, "classes": [&"ResultScreen"], "routes": []},
	{"id": &"confirm", "kind": MODAL, "classes": [&"ConfirmDialog"], "routes": []},
	{"id": &"quit_question", "kind": MODAL, "classes": [&"ConfirmDialog"], "routes": []},
]

## Our full-screen CanvasLayers that are not MenuScreens: class name -> script. Each needs a case,
## and every script under `game/ads/` and `game/ui/menu/` that extends CanvasLayer is listed here.
const OTHER_SCREENS: Dictionary[StringName, String] = {
	&"FakeConsentForm": "res://game/ads/FakeConsentForm.gd",
	&"FakeAdPlaceholders": "res://game/ads/FakeAdPlaceholders.gd",
	&"FakeBillingSheet": "res://game/ads/FakeBillingSheet.gd",
	&"DeployCard": "res://game/ui/menu/DeployCard.gd",
}
const LAYER_DIRS: Array[String] = ["res://game/ads", "res://game/ui/menu"]

## Developer-only paths, exempt from the class scan (a class here is never a player's menu). The
## battle HUD is not scanned: it is neither a MenuScreen nor a ModalFrame.
const EXEMPT: Dictionary[String, String] = {
	"res://scenes/dev/": "developer scenes (art gallery, sandbox maps), never in a release build",
	"res://game/ui/dev_menu.gd": "the developer menu, shown only in a debug or dev_menu build",
	"res://game/ui/DevRoutes.gd": "developer routes into a match",
	"res://game/ui/PerfHud.gd": "the performance overlay of the perf arena",
	"res://game/ui/PerfCard.gd": "the performance card of the perf arena",
	"res://game/ui/touch_probe.gd": "the touch probe of the phone preview, developer only",
	"res://tools/": "tools that are never exported",
}

## Case id -> the row that makes it fit. A listed case must still overflow; the first one that no
## longer does fails its test with "remove <case> from STILL_SCROLLS". Each screen row removes its
## own entries, and NS23 pins the list empty.
const STILL_SCROLLS: Dictionary[StringName, StringName] = {
	&"missions": &"NS14",
	&"briefing": &"NS15",
	&"rank": &"NS16",
	&"tutorial": &"NS19",
	&"how_to_play_list": &"NS17",
	&"how_to_play_section": &"NS17",
	&"licences_list": &"NS18",
	&"licence_text": &"NS18",
	&"pause": &"NS20",
	&"pause_mission": &"NS20",
	# The sell question of the command bar is wider than the upright phone (NS20 owns the dialogs).
	&"confirm": &"NS20b",
	&"result_skirmish_offer": &"NS21",
	&"result_mission": &"NS21",
	&"result_worst": &"NS21",
}

## The one named exception (Michael, 2026-12-07, answer 5b): the licence texts may scroll, with a
## visible bar. NS18 adds `licence_text` here and takes it off STILL_SCROLLS. It never holds more.
const ALLOWED_SCROLL: Dictionary[StringName, StringName] = {}
const ALLOWED_KEYS: Array[StringName] = [&"licence_text"]


## The ratchet's verdict on a case that was measured at every profile: "" when it holds. A listed
## case (STILL_SCROLLS) must have overflowed somewhere; any other must have overflowed nowhere.
static func verdict(id: StringName, found: Array[String]) -> String:
	if STILL_SCROLLS.has(id):
		if found.is_empty():
			return (
				"it fits at every profile: remove %s from STILL_SCROLLS (row %s)"
				% [id, STILL_SCROLLS[id]]
			)
		return ""
	if found.is_empty():
		return ""
	var shown: Array[String] = found.slice(0, 12)
	return "%s overflows (%d findings):\n%s" % [id, found.size(), "\n".join(shown)]


## The ids of the cases of `kind`, in table order.
static func ids(kind: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for row: Dictionary in CASES:
		if row["kind"] == kind:
			out.append(row["id"])
	return out


## The profiles every case runs at: the smallest phone's four (both ways, with and without the
## cutout), the 6-inch phone with the design's notch (both ways) and the six sizes of ScreenSizes
## (a tablet may not overflow either). Never a web profile: they are below the floor.
static func profiles() -> Dictionary[StringName, UiMetrics]:
	var out: Dictionary[StringName, UiMetrics] = walk_profiles()
	for size: Vector2i in ScreenSizes.ALL:
		var found: StringName = _named_with_window(size)
		out[found] = UiProfiles.by_name(found)
	return out


## The six profiles of the states walk: the floors, with and without cutout and notch.
static func walk_profiles() -> Dictionary[StringName, UiMetrics]:
	var out: Dictionary[StringName, UiMetrics] = {}
	for group: Dictionary[StringName, UiMetrics] in [
		UiProfiles.smallest_phone(), UiProfiles.notch_design()
	]:
		for profile_name: StringName in group:
			out[profile_name] = group[profile_name]
	return out


static func _named_with_window(size: Vector2i) -> StringName:
	for group: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in group:
			if group[profile_name].window_size == size:
				return profile_name
	return &""


## Frames, from the main loop (a static helper has no suite to ask).
static func frames(count: int) -> void:
	for _step: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


## What overflows under `root`, as lines for a failure message; empty when it fits. `allowed`
## is the one ScrollContainer that may scroll (see `allowed_problems`), or null.
static func find(root: Node, allowed: ScrollContainer = null) -> Array[String]:
	var out: Array[String] = []
	var safe: Rect2 = UiScale.safe_rect_base().grow(TOLERANCE_PX)
	var view: Rect2 = root.get_viewport().get_visible_rect()
	var floor_px: float = UiScale.dp(TOUCH_DP) - TOLERANCE_PX
	for control: Control in _visible_controls(root):
		var rect: Rect2 = control.get_global_rect()
		var name_in: String = str(root.get_path_to(control))
		var inside_allowed: bool = allowed != null and allowed.is_ancestor_of(control)
		if control is ScrollContainer:
			if control == allowed:
				out.append_array(allowed_problems(control as ScrollContainer, name_in))
			else:
				out.append_array(_scroll_problems(control as ScrollContainer, name_in))
		# A rotated control (the backdrop's scrim) has an unrotated rect that says nothing.
		var turned: bool = not is_zero_approx(control.rotation)
		if not turned and not _fills(rect, view) and not inside_allowed and not safe.encloses(rect):
			out.append("%s %s is outside the safe rect %s" % [name_in, rect, safe])
		if control is BaseButton or control is Slider:
			if rect.size.x < floor_px or rect.size.y < floor_px:
				out.append("%s is %s px, under 48 dp (%.1f px)" % [name_in, rect.size, floor_px])
		if control is Label and _clips_without_ellipsis(control as Label):
			out.append("%s clips %s with no ellipsis" % [name_in, (control as Label).text])
	return out


## The banner rule: every visible button of `root` stands at least 16 dp above the banner `strip`.
static func banner_problems(root: Node, strip: Control) -> Array[String]:
	var out: Array[String] = []
	if strip == null or not strip.is_visible_in_tree():
		return out
	var top: float = strip.get_global_rect().position.y
	var wanted: float = UiScale.dp(BANNER_GAP_DP) - 0.01
	for control: Control in _visible_controls(root):
		if not control is BaseButton:
			continue
		var air: float = top - control.get_global_rect().end.y
		if air < wanted:
			out.append("%s is %.1f px over the banner, wants %.1f" % [control.name, air, wanted])
	return out


## The rules of the one allowed scroll (licence texts): vertical only, its bar always shown and at
## least 8 dp wide. Everything outside it is held by `find` as on every other screen.
static func allowed_problems(scroll: ScrollContainer, label: String) -> Array[String]:
	var out: Array[String] = []
	var child: Control = _first_control(scroll)
	if child != null and child.get_combined_minimum_size().x > scroll.size.x + TOLERANCE_PX:
		out.append(
			(
				"%s scrolls sideways: content %s in %s"
				% [label, child.get_combined_minimum_size(), scroll.size]
			)
		)
	var across: HScrollBar = scroll.get_h_scroll_bar()
	if across.max_value > across.page + TOLERANCE_PX:
		out.append(
			"%s has a horizontal range %.1f of %.1f" % [label, across.max_value, across.page]
		)
	if scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_SHOW_ALWAYS:
		out.append("%s: the vertical bar is not SHOW_ALWAYS" % label)
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	if not bar.is_visible_in_tree():
		out.append("%s: the vertical bar is not shown" % label)
	elif bar.size.x < UiScale.dp(ALLOWED_BAR_DP) - TOLERANCE_PX:
		out.append("%s: the bar is %.1f px wide, under 8 dp" % [label, bar.size.x])
	return out


## The states a screen can be walked through without knowing it: each tab of every tab bar, every
## value of every `MenuStepper`, and every page of every pager (the first button named PAGER_NEXT,
## pressed until it is spent). `visit` is a coroutine taking a label and returning the problems of
## the state it stands in. A paged walk also fails when a button appears on two pages: each item is
## on exactly one page. Returns every problem found; a screen with no tabs, stepper or pager has
## nothing to walk and returns [].
static func walk_states(screen: Node, label: String, visit: Callable) -> Array[String]:
	var out: Array[String] = []
	for tabs: Node in _tab_bars(screen):
		for tab: Node in tabs.get_children():
			var button: BaseButton = tab as BaseButton
			if button == null or not button.visible or button.disabled:
				continue
			if button.toggle_mode:
				button.button_pressed = true
			button.pressed.emit()
			await frames(2)
			out.append_array(await visit.call("%s tab %s" % [label, button.name]))
	for node: Node in screen.find_children("*", "MenuStepper", true, false):
		out.append_array(await _walk_stepper(node as MenuStepper, label, visit))
	var next: BaseButton = screen.find_child(PAGER_NEXT, true, false) as BaseButton
	if next != null:
		out.append_array(await _walk_pages(screen, next, label, visit))
	return out


## Every value of one stepper, stepped to with its next arrow and round to where it began.
static func _walk_stepper(stepper: MenuStepper, label: String, visit: Callable) -> Array[String]:
	var out: Array[String] = []
	for index: int in stepper.count:
		stepper.next.pressed.emit()
		await frames(2)
		out.append_array(await visit.call("%s %s %d" % [label, stepper.caption.text, index + 1]))
	return out


static func _walk_pages(
	screen: Node, next: BaseButton, label: String, visit: Callable
) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary[String, int] = {}
	var page: int = 0
	while page < MAX_PAGES:
		for text: String in _button_texts(screen):
			if seen.has(text) and seen[text] != page:
				out.append("%s: item %s is on pages %d and %d" % [label, text, seen[text], page])
			seen[text] = page
		out.append_array(await visit.call("%s page %d" % [label, page]))
		if not next.is_visible_in_tree() or next.disabled:
			break
		next.pressed.emit()
		await frames(2)
		page += 1
	return out


static func _button_texts(screen: Node) -> Array[String]:
	var out: Array[String] = []
	var column: Node = screen.get("column") as Node
	var root: Node = column if column != null else screen
	for node: Node in root.find_children("*", "Button", true, false):
		var button: Button = node as Button
		var is_item: bool = button.name != PAGER_NEXT and not _is_tab_bar(button.get_parent())
		if button.is_visible_in_tree() and is_item and not button.text.is_empty():
			# A button the screen named is told by its name (many rows read ON); any other by its word.
			var named: bool = not String(button.name).begins_with("@")
			out.append(String(button.name) if named else button.text)
	return out


static func _tab_bars(screen: Node) -> Array[Node]:
	var out: Array[Node] = []
	for node: Node in screen.find_children("*", "", true, false):
		if _is_tab_bar(node):
			out.append(node)
	return out


static func _is_tab_bar(node: Node) -> bool:
	var script: Script = node.get_script() as Script
	var named: bool = script != null and script.get_global_name() == TABS_CLASS
	return named or node.has_meta(TABS_META)


static func _visible_controls(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	for node: Node in root.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if control.is_visible_in_tree() and not control.is_queued_for_deletion():
			out.append(control)
	return out


static func _first_control(node: Node) -> Control:
	for child: Node in node.get_children():
		if child is Control:
			return child as Control
	return null


## A control that is as big as the viewport is the screen's own chrome, not content.
static func _fills(rect: Rect2, view: Rect2) -> bool:
	return (
		rect.position.distance_to(view.position) <= FILL_TOLERANCE_PX
		and rect.size.distance_to(view.size) <= FILL_TOLERANCE_PX
	)


static func _scroll_problems(scroll: ScrollContainer, label: String) -> Array[String]:
	var out: Array[String] = []
	var child: Control = _first_control(scroll)
	if child != null:
		var need: Vector2 = child.get_combined_minimum_size()
		if need.y > scroll.size.y + TOLERANCE_PX or need.x > scroll.size.x + TOLERANCE_PX:
			out.append("%s scrolls: content %s in a view %s" % [label, need, scroll.size])
	for bar: ScrollBar in [scroll.get_v_scroll_bar(), scroll.get_h_scroll_bar()]:
		if bar.max_value > bar.page + TOLERANCE_PX:
			out.append("%s has a scroll range %.1f of %.1f" % [label, bar.max_value, bar.page])
	return out


## A label that clips (clip_text, no ellipsis) and shows less than its text.
static func _clips_without_ellipsis(label: Label) -> bool:
	if not label.clip_text or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
		return false
	if label.get_visible_line_count() < label.get_line_count():
		return true
	if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		return false
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	var wide: float = (
		font.get_string_size(label.text, label.horizontal_alignment, -1.0, font_size).x
	)
	return wide > label.size.x + TOLERANCE_PX


## The class names in `chain` reach one of `bases`: `classes` maps a class to its base.
static func reaches(
	class_of: StringName, parents: Dictionary[StringName, StringName], bases: Array[StringName]
) -> bool:
	var at: StringName = parents.get(class_of, &"")
	var guard: int = 0
	while at != &"" and guard < 64:
		if bases.has(at):
			return true
		at = parents.get(at, &"")
		guard += 1
	return false


## The global classes under `res://game/` that reach MenuScreen or ModalFrame, that no case covers
## and that no EXEMPT path excuses: "Class (path)". `list` is `get_global_class_list()`'s rows.
static func uncovered_classes(list: Array[Dictionary], cases: Array[Dictionary]) -> Array[String]:
	var parents: Dictionary[StringName, StringName] = {}
	for row: Dictionary in list:
		parents[StringName(row["class"])] = StringName(row["base"])
	var covered: Array[StringName] = []
	for row: Dictionary in cases:
		for covered_class: StringName in row["classes"]:
			covered.append(covered_class)
	var bases: Array[StringName] = [&"MenuScreen", &"ModalFrame"]
	var out: Array[String] = []
	for row: Dictionary in list:
		var class_name_of: StringName = StringName(row["class"])
		var path: String = String(row["path"])
		if not path.begins_with("res://game/") or bases.has(class_name_of):
			continue
		if reaches(class_name_of, parents, bases) and not covered.has(class_name_of):
			if not is_exempt(path):
				out.append("%s (%s)" % [class_name_of, path])
	return out


static func is_exempt(path: String) -> bool:
	for prefix: String in EXEMPT:
		if path.begins_with(prefix):
			return true
	return false


## The routes in `routes` that no case lists: the ids.
static func uncovered_routes(routes: Array[StringName], cases: Array[Dictionary]) -> Array[String]:
	var covered: Array[StringName] = []
	for row: Dictionary in cases:
		for route: StringName in row["routes"]:
			covered.append(route)
	var out: Array[String] = []
	for route: StringName in routes:
		if not covered.has(route):
			out.append(String(route))
	return out


## The CanvasLayer scripts among `sources` (path -> text) that `listed` (class -> path) lacks.
static func unlisted_layers(
	sources: Dictionary[String, String], listed: Dictionary[StringName, String]
) -> Array[String]:
	var out: Array[String] = []
	var extends_layer: RegEx = RegEx.create_from_string(r"(?m)^extends\s+CanvasLayer\b")
	for path: String in sources:
		if extends_layer.search(sources[path]) != null and not listed.values().has(path):
			out.append(path)
	return out
