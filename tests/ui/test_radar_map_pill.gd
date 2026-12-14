extends GdUnitTestSuite
## The full map beside the pill (plan P120c, ADR 0025 sections 2 and 7; P619a), in the main scene
## on the short landscape screens: where the open map stands in the pill's row, the pill narrows to
## end a gap short of it, pinned or not, in the aim or not, and takes its width back when the map
## folds; the map folds only where even the pill's least width leaves no gap (the pin kept).
## Player 1 owns a Deep Bore. The map's other places are test_radar_map's.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const BuildingRig: GDScript = preload("res://tests/view/support/building_rig.gd")
const TouchEvents: GDScript = preload("res://tests/support/touch_events.gd")
const RadarRig: GDScript = preload("res://tests/ui/support/radar_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const STRIKE_SPAWNS: Array[Array] = [
	[1, "fossil_strike", 6, 6],
	[1, "light_tank", 14, 14],
	[2, "renew_hq", 20, 20],
	[1, "fossil_radar", 2, 12],  # P842: the full map opens only while a radar works.
	[1, "power_plant", 2, 15],
]
const BORE: int = 1  ## The Deep Bore of STRIKE_SPAWNS.
const TOLERANCE_PX: float = 1.5

var _window_size_before: Vector2i
var _main: Node2D
var _runner: MatchRunner
var _aim: StrikeAim
var _feed: HudStateFeed
var _state: HudState
var _map: RadarMap


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	HudLayout.bottom_zone_dp = 0.0
	CommandQueue.clear()


func before_test() -> void:
	MenuRig.begin()


## Where the open map stands in the pill's row with no room beside the pill (P619a, Michael
## 2026-12-14, "B mens kortet er åbent"), the pill narrows: its readings step out and it ends a gap
## short of the map, its corner and height kept. Pinned through an aim on the narrow and the tiny
## short screens and the 640 x 360 dp phone with its cutout the map stays open (on the tiny screen
## it folded at the aim's start before), the pin kept; folded, the pill takes its width back. On
## the phone the pill is narrower beside the map (from 294 dp to 224).
func test_a_pinned_map_with_no_room_beside_the_pill_narrows_the_pill_through_the_aim() -> void:
	var spawns: Array[SpawnDef] = []
	for entry: Array in STRIKE_SPAWNS:
		spawns.append(BuildingRig.spawn(entry[0], entry[1], entry[2], entry[3]))
	var phone: UiMetrics = UiProfiles.by_name(&"smallest_cut")
	var screens: Array[UiMetrics] = [
		RadarRig.narrow_short_landscape(), RadarRig.tiny_short_landscape(), phone
	]
	for screen: UiMetrics in screens:
		await _open(screen.window_size, screen, BuildingRig.scenario(spawns))
		_feed.set_process(false)
		var why: String = str(screen.window_size)
		var before: Rect2 = _rect("EconomyPill")
		_state.open(HudState.Unfold.RADAR)
		_state.pinned = true
		await _settle()
		var snap: MatchSnapshot = _runner.snapshot
		snap.ready_tick[snap.index_of(BORE)] = snap.tick + 1
		_aim.refresh()
		assert_bool(_aim.begin()).override_failure_message(why).is_true()
		await _settle()
		await _settle()
		assert_bool(_state.is_open(HudState.Unfold.RADAR)).override_failure_message(why).is_true()
		assert_bool(_state.pinned).override_failure_message(why).is_true()
		assert_bool(_aim.active).override_failure_message(why).is_true()
		_assert_gives_way(before, why, screen == phone)
		_state.close(HudState.Unfold.RADAR)
		await _settle()
		await _settle()
		_assert_back(before, why)
		_state.pinned = false


## Unpinned and outside an aim alike: on the 640 x 360 dp phone with its cutout the map opens beside
## a narrowed pill, and when it folds by itself (`radar_close_ms`) the pill takes its width back.
func test_an_unpinned_map_narrows_the_pill_until_it_folds() -> void:
	var spawns: Array[SpawnDef] = []
	for entry: Array in STRIKE_SPAWNS:
		spawns.append(BuildingRig.spawn(entry[0], entry[1], entry[2], entry[3]))
	var screen: UiMetrics = UiProfiles.by_name(&"smallest_cut")
	await _open(screen.window_size, screen, BuildingRig.scenario(spawns))
	_feed.set_process(false)
	var before: Rect2 = _rect("EconomyPill")
	_state.open(HudState.Unfold.RADAR)
	await _settle()
	await _settle()
	assert_bool(_state.is_open(HudState.Unfold.RADAR)).is_true()
	assert_bool(_state.pinned).is_false()
	_assert_gives_way(before, "unpinned", true)
	_state.advance(float(_state.settings.radar_close_ms))  # Untouched: it folds.
	await _settle()
	await _settle()
	assert_bool(_state.is_open(HudState.Unfold.RADAR)).is_false()
	_assert_back(before, "folded")


## The map folds only where even the pill's least width (its content without the readings) leaves
## no gap: a pill whose least is widened by hand to 370 dp folds the pinned map, the pin kept, and
## the pill is as wide as it asks again.
func test_the_map_folds_only_where_the_pills_least_width_leaves_no_gap() -> void:
	var spawns: Array[SpawnDef] = []
	for entry: Array in STRIKE_SPAWNS:
		spawns.append(BuildingRig.spawn(entry[0], entry[1], entry[2], entry[3]))
	var screen: UiMetrics = RadarRig.narrow_short_landscape()
	await _open(screen.window_size, screen, BuildingRig.scenario(spawns))
	_feed.set_process(false)
	_state.open(HudState.Unfold.RADAR)
	_state.pinned = true
	await _settle()
	var snap: MatchSnapshot = _runner.snapshot
	snap.ready_tick[snap.index_of(BORE)] = snap.tick + 1
	_aim.refresh()
	assert_bool(_aim.begin()).is_true()
	await _settle()
	assert_bool(_state.is_open(HudState.Unfold.RADAR)).is_true()
	var pill: Control = _hud("EconomyPill") as Control
	pill.custom_minimum_size.x = UiScale.dp(370.0)
	await _settle()
	await _settle()
	assert_bool(_state.is_open(HudState.Unfold.RADAR)).is_false()
	assert_bool(_state.pinned).is_true()
	assert_float(pill.size.x).is_greater_equal(UiScale.dp(370.0) - TOLERANCE_PX)
	_state.pinned = false


## The pill ends a gap short of the open map, in its corner at its height; `narrower`: narrower than
## `before` too (it gave way).
func _assert_gives_way(before: Rect2, why: String, narrower: bool) -> void:
	var pill: Rect2 = _rect("EconomyPill")
	var map: Rect2 = _map.get_global_rect()
	var says: String = "%s: pill %s (before %s), map %s" % [why, pill, before, map]
	assert_bool(map.position.y < pill.end.y).override_failure_message(says).is_true()
	assert_float(map.position.x - pill.end.x).override_failure_message(says).is_greater_equal(
		UiScale.dp(8.0) - TOLERANCE_PX
	)
	if narrower:
		assert_float(pill.size.x).override_failure_message(says).is_less(before.size.x - 1.0)
	assert_vector(pill.position).override_failure_message(says).is_equal_approx(
		before.position, Vector2.ONE * TOLERANCE_PX
	)
	assert_float(pill.size.y).override_failure_message(says).is_equal_approx(
		before.size.y, TOLERANCE_PX
	)


## The pill's rect is `before` again.
func _assert_back(before: Rect2, why: String) -> void:
	var pill: Rect2 = _rect("EconomyPill")
	var says: String = "%s: pill %s, before %s" % [why, pill, before]
	assert_vector(pill.position).override_failure_message(says).is_equal_approx(
		before.position, Vector2.ONE * TOLERANCE_PX
	)
	assert_vector(pill.size).override_failure_message(says).is_equal_approx(
		before.size, Vector2.ONE * TOLERANCE_PX
	)


func _hud(node_name: String) -> Node:
	return _main.get_node("Hud").find_child(node_name, true, false)


func _rect(node_name: String) -> Rect2:
	return (_hud(node_name) as Control).get_global_rect()


func _settle() -> void:
	await await_idle_frame()
	await await_idle_frame()


## A new main scene at `size`, under `metrics`, the match paused, the map ready.
func _open(size: Vector2i, metrics: UiMetrics, scenario: ScenarioDef) -> void:
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
	UiScale.set_override(metrics)
	get_window().size = size
	await await_idle_frame()
	_main = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	_runner = _main.get_node("MatchRunner")
	_runner.scenario = scenario
	_runner.paused = true
	add_child(_main)
	await await_idle_frame()
	_aim = _main.get_node("StrikeAim")
	_feed = _hud("HudStateFeed") as HudStateFeed
	_state = _feed.state
	_map = _hud("RadarMap") as RadarMap
	await _settle()
