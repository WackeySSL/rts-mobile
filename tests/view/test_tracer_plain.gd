extends GdUnitTestSuite
## The fighters' tracer without the dark outline (plan row P886, plan
## `docs/plans/2026-12-01-projectile-look.md` section 2 point 7, "fighter tracers lose the dark
## outline pass"): a SHOT of a weapon in
## `LifeSettings.tracer_plain` (`glint_gun`, `torchjet_gun`) is one bright line, #FFD84D blended
## towards white by `tracer_plain_white` so it holds on sand without its outline, where every other
## hitscan weapon (the rifles) keeps the outlined line of 1.5 dp over 3.5 dp. Pixels cannot be read
## headless, so the tests read the layer's line plan (`line_*`), which `_draw` paints one for one.
## The suite runs on Rig.battle(): a hitscan weapon `rifle` whose table slot is renamed in turn.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const Rig: GDScript = preload("res://tests/view/support/effects_rig.gd")
const DEFAULTS: LifeSettings = preload("res://data/life_settings.tres")
const TRACER: Color = Color("FFD84D")
const EDGE: Color = Color("1C2127")
const FIGHTERS: Array[StringName] = [&"glint_gun", &"torchjet_gun"]
const RIFLES: Array[StringName] = [&"rifle", &"facet_rifle", &"hoist_crew_gun", &"kite_crew_gun"]
const SHOOTER: Vector2i = Vector2i(10000, 20000)
const TARGET: Vector2i = Vector2i(14000, 23000)

var _now_ms: int = 0
var _runner: MatchRunner
var _layer: EffectsLayer


func before_test() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))  # 1 dp is 1.75 px.
	_now_ms = 0
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Rig.battle()
	_runner.start()
	_layer = auto_free(EffectsLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true
	_layer.clock = func() -> int: return int(LifeClock.tick_ms(_runner.snapshot.tick)) + _now_ms
	add_child(_layer)
	_layer.set_process(false)


func after_test() -> void:
	UiScale.clear_override()
	CommandQueue.clear()


func test_a_fighters_tracer_is_one_line_with_no_outline_pass() -> void:
	for weapon_id: StringName in FIGHTERS:
		_shot_as(weapon_id)
		assert_int(_layer.line_count()).override_failure_message(weapon_id).is_equal(1)
		var hot: Color = TRACER.lerp(Color.WHITE, DEFAULTS.tracer_plain_white)
		assert_that(_layer.line_color(0)).override_failure_message(weapon_id).is_equal(hot)
		assert_float(_layer.line_width(0)).is_equal_approx(1.5 * 1.75, 0.001)
		_expire()


func test_the_plain_line_is_the_one_bright_line_of_the_old_colour_pass() -> void:
	# The same width as the rifle's colour pass (the ends differ by the weapon's muzzle height);
	# only the outline pass goes, and the colour is whiter.
	_shot_as(&"rifle")
	var rifle_width: float = _layer.line_width(1)
	_expire()
	_shot_as(&"glint_gun")
	assert_float(_layer.line_width(0)).is_equal_approx(rifle_width, 0.001)
	# Brighter than the old yellow, so it holds without the outline: more blue, no less red.
	assert_float(_layer.line_color(0).b).is_greater(TRACER.b)
	assert_float(_layer.line_color(0).r).is_greater_equal(TRACER.r)


func test_the_plain_line_fades_linearly_over_the_tracer_life() -> void:
	_shot_as(&"torchjet_gun")
	assert_float(_layer.line_color(0).a).is_equal_approx(1.0, 0.001)
	_now_ms = 60  # Half of the 120 ms life.
	_layer._process(0.0)
	assert_int(_layer.line_count()).is_equal(1)
	assert_float(_layer.line_color(0).a).is_equal_approx(0.5, 0.01)
	_now_ms = 120
	_layer._process(0.0)
	assert_int(_layer.line_count()).is_equal(0)


func test_the_rifles_keep_the_outlined_line() -> void:
	# The decision of P886: a rifle's tracer is a 120 ms flicker at the foot of a squad. Its yellow
	# is 212 in luminance against 186 on sand: 26, which the dark outline lifts to 160. Without the
	# outline it would vanish on sand, so the rifles keep it (STYLE.md "Tracer").
	for weapon_id: StringName in RIFLES:
		(
			assert_bool(DEFAULTS.tracer_plain.has(weapon_id))
			. override_failure_message(weapon_id)
			. is_false()
		)
	_shot_as(&"rifle")
	assert_int(_layer.line_count()).is_equal(2)
	assert_that(_layer.line_color(0)).is_equal(EDGE)
	assert_that(_layer.line_color(1)).is_equal(TRACER)
	assert_float(_layer.line_width(0)).is_equal_approx(3.5 * 1.75, 0.001)


func test_the_plain_weapons_are_the_fighters_and_are_hitscan_in_the_data() -> void:
	assert_array(DEFAULTS.tracer_plain).contains_exactly_in_any_order(FIGHTERS)
	for weapon_id: StringName in FIGHTERS:
		var weapon: WeaponDef = load("res://data/weapons/%s.tres" % weapon_id) as WeaponDef
		assert_int(weapon.projectile_speed).override_failure_message(weapon_id).is_equal(0)
	assert_float(DEFAULTS.tracer_plain_white).is_between(0.2, 0.8)


## A hitscan SHOT delivered as `weapon_id`: the table slot of the rifle is renamed, so the layer
## reads the data row of that weapon. The sim's own columns are not touched.
func _shot_as(weapon_id: StringName) -> void:
	var rifle: int = _runner.snapshot.weapon_ids.find(&"rifle")
	if rifle < 0:
		rifle = _runner.snapshot.weapon_ids.find(&"glint_gun")
	if rifle < 0:
		rifle = _runner.snapshot.weapon_ids.find(&"torchjet_gun")
	assert_int(rifle).is_greater(-1)
	_runner.snapshot.weapon_ids[rifle] = weapon_id
	_runner.snapshot.events = Rig.shot(SHOOTER, TARGET, rifle)
	_runner.ticked.emit(_runner.snapshot.tick)
	_layer._process(0.0)


## Moves match time past every effect's life, so the next shot is alone in the plan.
func _expire() -> void:
	_runner.snapshot.tick += 60
	_now_ms = 0
	_layer._process(0.0)
