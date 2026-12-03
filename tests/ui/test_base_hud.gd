extends GdUnitTestSuite
## The base parts of the HUD (B37, Michael 2026-12-03): in a mission that gives the player no
## base (units only: Night Crew, Ford Run), the credits, the power and BUILD hide, in both
## orientations, and the economy pill is the menu button alone; they show again once the player
## owns a building or a unit that deploys into one, and stay. A base mission and a skirmish show
## them as before. `BaseHud.has_base` is the rule, `HudStateFeed.base_shown` the HUD's reading.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const RULES: String = "res://data/rules.tres"
const NO_BASE: String = "res://data/scenarios/mission_c1m2.tres"  ## Night Crew: units only.
const BASE: String = "res://data/scenarios/mission_c1m1.tres"  ## Cold Start: a building.
const SKIRMISH: String = "res://data/scenarios/skirmish_kestrel_flats.tres"

var _main: Node2D
var _runner: MatchRunner
var _feed: HudStateFeed
var _window_size_before: Vector2i


func before() -> void:
	_window_size_before = get_window().size


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()
	CommandQueue.clear()
	UiStateGuard.restore(get_window(), _window_size_before)  # The sizes `_open` set (B37 CI).


func test_a_base_is_a_building_or_a_unit_that_deploys_into_one_of_the_player() -> void:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = _scenario(
		[_spawn(1, "light_tank"), _spawn(2, "headquarters"), _spawn(1, "fossil_hq_vehicle")]
	)
	runner.start()
	var snap: MatchSnapshot = runner.snapshot
	assert_bool(BaseHud.has_base(snap, 1)).is_true()  # The HQ vehicle deploys into one.
	assert_bool(BaseHud.has_base(snap, 2)).is_true()  # A building.
	assert_bool(BaseHud.has_base(snap, 3)).is_false()  # Owns nothing.
	for row: int in snap.owner.size():
		if snap.type_ids[snap.type_index[row]] == &"fossil_hq_vehicle":
			snap.owner[row] = 2
	assert_bool(BaseHud.has_base(snap, 1)).is_false()  # A tank alone is no base.


func test_a_no_base_mission_hides_the_credits_the_power_and_build_in_both_orientations() -> void:
	for size: Vector2i in [ScreenSizes.LANDSCAPE[0], ScreenSizes.PORTRAIT[0]]:
		await _open(NO_BASE, size)
		var why: String = "size %s" % size
		assert_bool(_feed.base_shown).override_failure_message(why).is_false()
		assert_bool(_build().visible).override_failure_message(why).is_false()
		assert_bool(_pill_part("Line/CreditsTap").visible).override_failure_message(why).is_false()
		assert_bool(_pill_part("Line/PowerTap").visible).override_failure_message(why).is_false()
		assert_bool(_pill_part("Line/Divider").visible).override_failure_message(why).is_false()
		var menu: Control = _pill_part("Line/Menu")
		assert_bool(menu.visible).override_failure_message(why).is_true()  # The menu stays.
		assert_float(menu.size.x).is_greater_equal(UiScale.dp(48.0) - 0.5)
		# No gap: the pill is the menu button alone, no wider than its padding needs.
		var pill: Control = _main.get_node("Hud/EconomyPill") as Control
		(
			assert_float(pill.size.x)
			. override_failure_message("%s: pill %s" % [why, pill.size])
			. is_less(menu.size.x * 2.0)
		)


func test_a_base_mission_and_a_skirmish_show_them_as_before() -> void:
	for path: String in [BASE, SKIRMISH]:
		await _open(path, ScreenSizes.LANDSCAPE[0])
		assert_bool(_feed.base_shown).override_failure_message(path).is_true()
		assert_bool(_build().visible).override_failure_message(path).is_true()
		assert_bool(_pill_part("Line/CreditsTap").visible).override_failure_message(path).is_true()
		assert_bool(_pill_part("Line/PowerTap").visible).override_failure_message(path).is_true()


func test_a_base_gained_later_shows_them_at_once_and_they_stay() -> void:
	await _open(NO_BASE, ScreenSizes.LANDSCAPE[0])
	assert_bool(_build().visible).is_false()
	var snap: MatchSnapshot = _runner.snapshot
	var building: int = -1
	for row: int in snap.owner.size():
		if snap.type_foot_w[snap.type_index[row]] > 0:
			building = row
	assert_int(building).is_greater_equal(0)  # Night Crew has the enemy's buildings.
	var was: int = snap.owner[building]
	var emitted: Array[int] = [0]
	_feed.base_changed.connect(func() -> void: emitted[0] += 1)
	snap.owner[building] = 1  # A capture, as the view sees it: the seat owns a building.
	snap.tick += 1
	await await_idle_frame()
	assert_bool(_feed.base_shown).is_true()
	assert_bool(_build().visible).is_true()
	assert_bool(_pill_part("Line/CreditsTap").visible).is_true()
	assert_bool(_pill_part("Line/Divider").visible).is_true()
	snap.owner[building] = was  # Lost again: they stay for the rest of the match.
	snap.tick += 1
	await await_idle_frame()
	assert_bool(_feed.base_shown).is_true()
	assert_int(emitted[0]).is_equal(1)


# --- Helpers ---


func _open(path: String, size: Vector2i) -> void:
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
	get_window().size = size
	await await_idle_frame()
	_main = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	_runner = _main.get_node("MatchRunner") as MatchRunner
	_runner.scenario = load(path) as ScenarioDef
	_runner.paused = true
	add_child(_main)
	_feed = _main.get_node("Hud/HudStateFeed") as HudStateFeed
	await await_idle_frame()
	await await_idle_frame()


func _build() -> Control:
	return _main.get_node("Hud/BuildButton") as Control


func _pill_part(path: String) -> Control:
	return _main.get_node("Hud/EconomyPill/" + path) as Control


func _scenario(spawns: Array[SpawnDef]) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(24, 24)
	scenario.rules = load(RULES)
	scenario.spawns = spawns
	return scenario


func _spawn(owner: int, unit: String) -> SpawnDef:
	var spawn: SpawnDef = SpawnDef.new()
	spawn.owner = owner
	spawn.unit = load("res://data/units/%s.tres" % unit) as UnitDef
	spawn.count = 1
	spawn.origin_tile = Vector2i(4 + owner * 6, 4 + owner * 4)
	return spawn
