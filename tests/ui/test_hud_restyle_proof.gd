extends GdUnitTestSuite
## The UI restyle proof (plan row P619, ADR 0049 section 9): the battle HUD in the Treadline look
## (P609, P609b, P610, P611, P612, P618) at the device profiles, the smallest supported phone first
## (640 x 360 dp sideways and 360 x 640 dp upright, with and without its camera cutout), each walked
## through the HUD's states and turned in each (`support/hud_walk.gd`): battle, the build drawer,
## placement, the drawer again, the command bar, the pinned full map, the pause menu and resume, the
## strike aim, and the economy card. In every state, turned or not:
## - every part that shows (the pill, the radar scope, BUILD and its Ready chip, the command bar,
##   the group column, the full map, the strike button and its banner, the aim's and the ghost's
##   check mark and X, the drawer, the pause menu's buttons, the economy card) is inside the safe
##   rect and overlaps no other part;
## - every visible control that takes a touch is at least 48 dp on its short side.
## The suite records each part's result per profile and orientation and prints the table ("P619
## SCAN"), which the proof doc (`docs/proof/p619-ui-restyle-proof.md`) quotes. The six window
## sizes of ADR 0015 are `test_hud_walk`'s; the guide card's scan is the coach-mark sweep's.

const HudWalk: GDScript = preload("res://tests/ui/support/hud_walk.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const TOLERANCE_PX: float = 0.5
## Each profile and its twin held the other way: the walk turns from one to the other.
const PAIRS: Array[Array] = [
	[&"smallest", &"smallest_portrait"],
	[&"smallest_cut", &"smallest_cut_portrait"],
	[&"android_6in", &"android_6in_portrait"],
	[&"web_phone_small", &"web_phone_portrait"],
	[&"web_tablet", &"web_tablet_portrait"],
	[&"desktop", &"desktop_portrait"],
	[&"notch_design", &"notch_design_portrait"],
	[&"review_phone", &"review_phone_portrait"],
]
## Out of the battle walk's gate until their fix rows land (the lead, 2026-12-14; not a
## known-failures list: each row puts its profiles back here). The proof doc reports them.
## - `smallest_cut` (576 x 360 dp safe): the pinned full map overlaps the pill. Row P619a folds a
##   pinned map with no room beside the pill, as an unpinned one folds.
## - `android_6in`, `notch_design` and `review_phone` (about 915 dp wide) sideways: the drawer
##   opens and the pill narrows (the clock and the count step out: 548 - 8 - 48 - 64 = 428 dp left
##   beside the panel, they need 453), which the walk's "the pill keeps its rect" (P120e) fails.
##   Row P618b keeps the pill's corner, not its width. Their aim walk and economy card stay in the
##   gate.
const BATTLE_OUT: Array[StringName] = [
	&"smallest_cut", &"android_6in", &"notch_design", &"review_phone"
]
## The parts of the table: a HUD node name, or "Drawer", "PauseMenu" (its buttons) and
## "EconomyCard".
const ELEMENTS: Array[String] = [
	"EconomyPill",
	"RadarScope",
	"BuildButton",
	"ReadyChip",
	"CommandBar",
	"GroupColumn",
	"RadarMap",
	"StrikeButton",
	"StrikeConfirm",
	"StrikeCancel",
	"PlaceConfirm",
	"PlaceCancel",
	"Drawer",
	"PauseMenu",
	"EconomyCard",
]

var _window_size_before: Vector2i
var _main: Node2D
## Profile name -> element -> "seen" counts and the problems found ("" when none).
var _seen: Dictionary = {}
var _problems: Array[String] = []
var _profile: StringName = &""
var _upright: StringName = &""


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	_seen.clear()
	_problems.clear()


## The override and the zone are static state: leaving one behind changes every later suite.
func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()
	HudLayout.bottom_zone_dp = 0.0
	HudLayout.menu_top_px = INF


func test_the_battle_walk_holds_at_every_profile_both_ways() -> void:
	for pair: Array in _battle_pairs():
		await _walk(pair, HudWalk.walk_battle)
	_report("battle walk")
	for element: String in [
		"EconomyPill", "RadarScope", "BuildButton", "CommandBar", "GroupColumn", "Drawer"
	]:
		for pair: Array in _battle_pairs():
			for name: StringName in pair:
				var why: String = "%s never seen at %s" % [element, name]
				assert_bool(_was_seen(name, element)).override_failure_message(why).is_true()
	assert_array(_problems).is_empty()


func test_the_strike_aim_holds_at_every_profile() -> void:
	for pair: Array in PAIRS:
		await _walk(pair, HudWalk.walk_aim)
	_report("aim walk")
	for pair: Array in PAIRS:
		for element: String in ["StrikeButton", "StrikeConfirm", "StrikeCancel"]:
			var why: String = "%s never seen at %s" % [element, pair[0]]
			assert_bool(_was_seen(pair[0], element)).override_failure_message(why).is_true()
	assert_array(_problems).is_empty()


## The economy card (P609b's look) opens under the pill from a tap on the credits, at every
## profile both ways: it shows, inside the safe rect, clear of every other part.
func test_the_economy_card_holds_at_every_profile_both_ways() -> void:
	for pair: Array in PAIRS:
		for index: int in 2:
			var metrics: UiMetrics = _metrics(pair[index])
			_profile = pair[index]
			_main = auto_free(await HudWalk.open(self, Vector2i.ZERO, metrics))
			await HudWalk.frames(self)
			await HudWalk.tap(self, HudWalk.hud(_main, "CreditsTap"))
			await HudWalk.frames(self)
			var card: Control = HudWalk.hud(_main, "EconomyCard")
			var why: String = "%s: the economy card does not show" % _profile
			assert_bool(card.is_visible_in_tree()).override_failure_message(why).is_true()
			_record("economy card", _main)
			_main.free()
			await await_idle_frame()
	_report("economy card")
	assert_array(_problems).is_empty()


func _battle_pairs() -> Array[Array]:
	var pairs: Array[Array] = []
	for pair: Array in PAIRS:
		if not BATTLE_OUT.has(pair[0]):
			pairs.append(pair)
	return pairs


func _walk(pair: Array, walk: Callable) -> void:
	_profile = pair[0]
	_upright = pair[1]
	_main = auto_free(await HudWalk.open(self, Vector2i.ZERO, _metrics(pair[0]), _metrics(pair[1])))
	await walk.call(self, _main, _check)
	_main.free()
	await await_idle_frame()


func _check(label: String, main: Node2D) -> void:
	HudWalk.check_layout(self, main, "%s %s" % [_profile, label])
	_record(label, main)


## Records every part that shows in this state under the profile held now (the walk's turned
## states are the twin's), with what the scan found: outside the safe rect, an overlap, a target
## under 48 dp.
func _record(label: String, main: Node2D) -> void:
	var held: StringName = _upright if label.ends_with(" turned") else _profile
	var safe: Rect2 = UiScale.safe_rect_base().grow(TOLERANCE_PX)
	var rects: Dictionary[String, Rect2] = _rects(main)
	for element: String in rects:
		_mark(held, element)
		if not safe.encloses(rects[element]):
			_problems.append(
				"%s %s: %s %s outside %s" % [held, label, element, rects[element], safe]
			)
	var names: Array = rects.keys()
	for first: int in names.size():
		for second: int in range(first + 1, names.size()):
			var a: String = names[first]
			var b: String = names[second]
			if HudWalk.exempt(a, b, main) or a == "PauseMenu" or b == "PauseMenu":
				continue
			if rects[a].grow(-TOLERANCE_PX).intersects(rects[b]):
				_problems.append("%s %s: %s overlaps %s" % [held, label, a, b])
	for small: String in HudWalk.small_targets(main, "%s %s" % [held, label]):
		_problems.append(small)


func _rects(main: Node2D) -> Dictionary[String, Rect2]:
	var rects: Dictionary[String, Rect2] = {}
	for part: String in HudWalk.PARTS:
		var node: Control = HudWalk.hud(main, part)
		if node != null and node.is_visible_in_tree():
			rects[part] = node.get_global_rect()
	if (HudWalk.hud(main, "BuildSidebar") as BuildSidebar).is_open():
		rects["Drawer"] = HudWalk.drawer_rect(main)
	var menu: Control = HudWalk.hud(main, "PauseMenu")
	if menu.visible:
		var box: Rect2 = Rect2()
		for node: Node in menu.find_children("*", "BaseButton", true, false):
			if not (node as Control).is_visible_in_tree():
				continue
			var rect: Rect2 = (node as Control).get_global_rect()
			box = rect if not box.has_area() else box.merge(rect)
		rects["PauseMenu"] = box
	var card: Control = HudWalk.hud(main, "EconomyCard")
	if card != null and card.is_visible_in_tree():
		rects["EconomyCard"] = card.get_global_rect()
	return rects


func _mark(profile: StringName, element: String) -> void:
	if not _seen.has(profile):
		_seen[profile] = {}
	_seen[profile][element] = int(_seen[profile].get(element, 0)) + 1


func _was_seen(profile: StringName, element: String) -> bool:
	return _seen.has(profile) and int(_seen[profile].get(element, 0)) > 0


## Prints the table (the walk's pairs; a pair it did not walk prints "-" throughout): one line per
## profile, each element "ok" (seen, no problem), "FAIL" (a problem
## names it) or "-" (not shown in this walk).
func _report(walk: String) -> void:
	for pair: Array in PAIRS:
		for name: StringName in pair:
			var cells: Array[String] = []
			for element: String in ELEMENTS:
				var failed: bool = false
				for problem: String in _problems:
					if problem.begins_with(String(name) + " ") and problem.contains(element):
						failed = true
				var cell: String = "-"
				if _was_seen(name, element):
					cell = "FAIL" if failed else "ok"
				cells.append("%s=%s" % [element, cell])
			print("P619 SCAN %s | %s | %s" % [walk, name, " ".join(cells)])
	for problem: String in _problems:
		print("P619 PROBLEM %s" % problem)


func _metrics(profile_name: StringName) -> UiMetrics:
	var review: Dictionary[StringName, UiMetrics] = UiProfiles.review_phone()
	if review.has(profile_name):
		return review[profile_name]
	return UiProfiles.by_name(profile_name)
