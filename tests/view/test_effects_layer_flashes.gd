extends GdUnitTestSuite
## P888 (plan docs/plans/2026-12-01-projectile-look.md section 2 point 8): the muzzle flash, the
## missile's launch puff and the impact flash of EffectsLayer. The flashes are coded quads of the
## FX uber shader, a GLOW halo and a JET core each, planned in `layer.flashes` and painted into the
## FxUber item beside the missiles' exhaust; the launch puff is a `smoke` flipbook quad of the
## layer's normal pass; the old FLASH sprite stays for a claim and for reduced effects. The times
## of the curve are pinned in test_effects_layer_curves.gd, the fog in test_fog_hiding.gd.

const Rig: GDScript = preload("res://tests/view/support/effects_rig.gd")
const SourceScan: GDScript = preload("res://tests/view/support/source_scan.gd")
const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const LAYER_PATH: String = "res://game/view/EffectsLayer.gd"
const UNITS_DIR: String = "res://data/units/"
## The old flash sprite of the effects atlas: reduced effects keep it.
const FLASH: Rect2 = Rect2(144, 0, 32, 32)
const TOL: Vector2 = Vector2(0.001, 0.001)
const AT: Vector2i = Vector2i(10000, 20000)
const FAR: Vector2i = Vector2i(10000, 24000)  # Four tiles south, past every reach.

var _now_ms: int = 0
var _runner: MatchRunner
var _layer: EffectsLayer


func before_test() -> void:
	var scenario: ScenarioDef = Rig.duel()
	for path: String in FileScan.list_files(UNITS_DIR, ".tres"):
		var unit: UnitDef = load(path) as UnitDef
		if unit.weapon != null and not scenario.roster.has(unit):
			scenario.roster.append(unit)
	_now_ms = 0
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = scenario
	_runner.start()
	_layer = auto_free(EffectsLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true
	_layer.clock = func() -> int: return int(LifeClock.tick_ms(_runner.snapshot.tick)) + _now_ms
	add_child(_layer)
	_layer.set_process(false)


func after_test() -> void:
	CommandQueue.clear()


func test_a_muzzle_flash_is_a_glow_halo_and_a_hot_jet_core_in_the_uber_item() -> void:
	_tick_with(Rig.shot(AT, FAR, _weapon(&"tank_cannon")))
	var flashes: FlashPlan = _layer.flashes
	assert_int(flashes.count()).is_equal(2)
	assert_int(FxShade.mode_of(flashes.code(0))).is_equal(FxShade.Mode.GLOW)
	assert_int(FxShade.mode_of(flashes.code(1))).is_equal(FxShade.Mode.JET)
	assert_int(flashes.code(1).g8).is_equal(0)  # Age 0: the ramp's hottest, white-yellow.
	assert_int(flashes.code(0).b8).is_not_equal(flashes.code(1).b8)  # Their noise differs.
	var side: float = 32.0
	var core: Rect2 = flashes.rect(1)
	assert_float(core.size.x).is_equal_approx(side * _layer.life.muzzle_core.x, 0.001)
	assert_float(core.size.y).is_equal_approx(side * _layer.life.muzzle_core.y, 0.001)
	assert_float(core.position.x).is_equal(0.0)  # A jet's base is on its origin, the barrel tip.
	assert_float(core.get_center().y).is_equal_approx(0.0, 0.001)
	await await_idle_frame()
	assert_int(flashes.drawn()).is_equal(2)  # Painted into the item of the layer.


func test_the_looks_and_rows_are_the_pinned_data() -> void:
	var settings: LifeSettings = load("res://data/life_settings.tres") as LifeSettings
	assert_that(settings.muzzle_halo).is_equal(Vector3(1.6, 0.8, 0.25))
	assert_that(settings.muzzle_core).is_equal(Vector3(0.7, 0.6, 1.0))
	assert_float(settings.muzzle_back_px[&"tank_cannon"]).is_equal(15.0)
	assert_that(settings.impact_flash_halo).is_equal(Vector2(1.0, 0.8))
	assert_that(settings.impact_flash_core).is_equal(Vector2(0.5, 1.0))
	assert_that(settings.launch_tint).is_equal(Color(0.58, 0.6, 0.62))
	assert_float(settings.launch_px[&"breaker_rocket"]).is_equal(19.0)
	assert_float(settings.launch_px[&"rocket"]).is_equal(18.0)
	assert_int(settings.launch_px.size()).is_equal(2)
	assert_that(LifeSettings.new().muzzle_halo).is_equal(settings.muzzle_halo)  # Defaults = file.
	assert_that(LifeSettings.new().impact_flash_core).is_equal(settings.impact_flash_core)


func test_the_cores_base_is_on_the_barrel_tip_of_each_weapon() -> void:
	# The tip is the old star's reach (`muzzle_px`) less `muzzle_back_px`, along the heading, at
	# the weapon's muzzle height: within 1 px.
	for weapon_id: StringName in [&"tank_cannon", &"breaker_rocket", &"arcline_gun", &"rifle"]:
		_runner.snapshot.tick += 60
		_now_ms = 0
		_tick_with(Rig.shot(AT, FAR, _weapon(weapon_id)))
		var lift: Vector2 = Vector2(0.0, -SpriteLift.MUZZLE_PX[weapon_id])
		var from_px: Vector2 = IsoProjection.ground_to_px(AT.x, AT.y) + lift
		var to_px: Vector2 = IsoProjection.ground_to_px(FAR.x, FAR.y) + lift
		var along: Vector2 = (to_px - from_px).normalized()
		var reach: float = _layer.muzzle_px[weapon_id] - Rig.muzzle_back(_layer, weapon_id)
		var tip: Vector2 = from_px + along * reach
		var note: String = String(weapon_id)
		var core: Vector2 = _layer.flashes.origin(1)
		assert_float(core.distance_to(tip)).override_failure_message(note).is_less(1.0)
		assert_float(_layer.flashes.turn(1)).is_equal_approx(along.angle(), 0.0001)
		assert_float(_layer.flashes.rect(1).position.x).is_equal(0.0)  # A jet starts at its origin.


func test_the_launch_puff_is_grey_and_stands_just_behind_the_tip() -> void:
	_tick_with(Rig.shot(AT, FAR, _weapon(&"breaker_rocket")))
	var lift: Vector2 = Vector2(0.0, -SpriteLift.MUZZLE_PX[&"breaker_rocket"])
	var from_px: Vector2 = IsoProjection.ground_to_px(AT.x, AT.y) + lift
	var to_px: Vector2 = IsoProjection.ground_to_px(FAR.x, FAR.y) + lift
	var along: Vector2 = (to_px - from_px).normalized()
	var tip: Vector2 = _layer.flashes.origin(1)
	var base: Vector2 = tip - along * _layer.life.launch_back_px
	assert_vector(Rig.base_of(_layer, 0)).is_equal_approx(base, TOL)
	var tint: Color = _layer.life.launch_tint
	assert_float(maxf(tint.r, maxf(tint.g, tint.b)) - minf(tint.r, minf(tint.g, tint.b))).is_less(
		0.08
	)  # Neutral: no colour cast.
	assert_str(SourceScan.function(LAYER_PATH, "_draw")).contains("launch_tint")


func test_the_item_paints_the_exhaust_first_and_then_the_flashes() -> void:
	var code: String = SourceScan.function(LAYER_PATH, "_paint_coded")
	var exhaust: int = code.find("projectiles.paint_exhaust(item)")
	var flashes: int = code.find("flashes.paint(item")
	assert_int(exhaust).is_greater_equal(0)  # P883's call is kept.
	assert_int(flashes).is_greater(exhaust)
	# The old FLASH quad of a shot is gone: the shot's flash is `Kind.MUZZLE`.
	var shot: String = SourceScan.function(LAYER_PATH, "_add_shot")
	assert_str(shot).contains("Kind.MUZZLE")
	assert_str(shot).not_contains("Kind.FLASH")


func test_only_the_two_missiles_have_a_launch_puff() -> void:
	var settings: LifeSettings = _layer.life
	var missiles: Array = settings.proj_kind.keys()
	var puffed: Array = settings.launch_px.keys()
	missiles.sort()
	puffed.sort()
	assert_array(puffed).is_equal(missiles)  # The rows are the weapons with a missile body.
	assert_array(puffed).contains_exactly_in_any_order([&"breaker_rocket", &"rocket"])
	for weapon_id: StringName in [&"breaker_rocket", &"rocket"]:
		_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
		_now_ms = 0
		_tick_with(Rig.shot(AT, FAR, _weapon(weapon_id)))
		assert_int(_layer.quad_count()).override_failure_message(String(weapon_id)).is_equal(1)
		assert_bool(_layer.quad_flipbook(0) == &"smoke").is_true()
		assert_int(_layer.flashes.count()).is_equal(2)  # The flash is there too.
	for weapon_id: StringName in [&"tank_cannon", &"redoubt_gun", &"arcline_gun", &"rifle"]:
		_runner.snapshot.tick += 60
		_now_ms = 0
		_tick_with(Rig.shot(AT, FAR, _weapon(weapon_id)))
		assert_int(_layer.quad_count()).override_failure_message(String(weapon_id)).is_equal(0)
		assert_int(_layer.flashes.count()).is_equal(2)


func test_the_launch_puff_sits_on_the_muzzle_and_plays_the_smoke_strip_over_its_life() -> void:
	var rocket: int = _weapon(&"rocket")
	_tick_with(Rig.shot(AT, FAR, rocket))
	var settings: LifeSettings = _layer.life
	assert_int(_layer.lifetime_ms(EffectsLayer.Kind.LAUNCH)).is_equal(settings.launch_life_ms)
	# The late frames are as wide as the data says: a quad is that over the strip's fill.
	assert_float(Rig.target_width(_layer, 0)).is_equal_approx(settings.launch_px[&"rocket"], 0.001)
	var cases: Array = [[0, 1.0, 0], [100, 1.0, 3], [300, 0.5, 9], [499, 0.0, 15]]
	for case: Array in cases:
		_at(case[0])
		assert_int(_layer.quad_count()).is_equal(1)
		assert_float(_layer.quad_alpha(0)).is_equal_approx(case[1], 0.01)
		assert_int(_layer.quad_frame(0)).is_equal(case[2])
	_at(settings.launch_life_ms)
	assert_int(_layer.quad_count()).is_equal(0)
	assert_int(_layer.flashes.count()).is_equal(0)  # The flash went long before.


func test_an_impact_adds_a_bright_flash_and_keeps_its_dust() -> void:
	_tick_with(Rig.impact(AT, _weapon(&"tank_cannon")))
	assert_int(_layer.quad_count()).is_equal(1)  # The dust, as before.
	assert_bool(Rig.is_dust(_layer, 0)).is_true()
	assert_float(Rig.target_width(_layer, 0)).is_equal_approx(80.0, 0.001)
	var ground: Vector2 = IsoProjection.ground_to_px(AT.x, AT.y)
	assert_vector(Rig.base_of(_layer, 0)).is_equal_approx(ground, TOL)
	var flashes: FlashPlan = _layer.flashes
	assert_int(flashes.count()).is_equal(2)
	assert_int(FxShade.mode_of(flashes.code(0))).is_equal(FxShade.Mode.GLOW)
	assert_int(FxShade.mode_of(flashes.code(1))).is_equal(FxShade.Mode.GLOW)  # Radial: no jet.
	# Sized from the data: the dust's width times `impact_flash_scale`, the halo and core shares of it.
	var side: float = 80.0 * _layer.life.impact_flash_scale
	assert_float(flashes.rect(0).size.x).is_equal_approx(
		side * _layer.life.impact_flash_halo.x, 0.001
	)
	assert_float(flashes.rect(1).size.x).is_equal_approx(
		side * _layer.life.impact_flash_core.x, 0.001
	)
	assert_vector(flashes.origin(0)).is_equal_approx(ground, TOL)  # On the landing point.
	assert_vector(flashes.origin(1)).is_equal_approx(ground, TOL)
	# A rocket's dust is wider, so is its flash; a splash is as wide as its circle if that is more.
	_runner.snapshot.tick += 60
	_now_ms = 0
	_tick_with(Rig.impact(AT, _weapon(&"rocket")))
	assert_float(_layer.flashes.rect(0).size.x).is_equal_approx(112.0 * 0.35, 0.001)
	_runner.snapshot.tick += 60
	_now_ms = 0
	_tick_with(Rig.impact(AT, _weapon(&"tank_cannon"), 3, 7, 3000))
	var circle: float = 2.0 * IsoProjection.ellipse_px(3000).x
	assert_float(circle).is_greater(80.0)
	assert_float(_layer.flashes.rect(0).size.x).is_equal_approx(circle * 0.35, 0.001)


func test_reduced_effects_keep_the_old_flash_sprite_and_drop_the_rest() -> void:
	_layer.life = _layer.life.duplicate() as LifeSettings
	_layer.life.reduced = true
	_tick_with(Rig.shot(AT, FAR, _weapon(&"breaker_rocket")))
	assert_int(_layer.flashes.count()).is_equal(0)  # No material: no coded quad.
	assert_int(_layer.quad_count()).is_equal(1)  # The sprite flash, no launch puff.
	assert_that(_layer.quad_region(0)).is_equal(FLASH)
	assert_float(_layer.quad_rect(0).size.x).is_equal_approx(24.0, 0.001)
	assert_float(_layer.quad_alpha(0)).is_equal(1.0)
	_at(70)  # The sprite fades as the flash always did: 40 ms hold, gone at 100.
	assert_float(_layer.quad_alpha(0)).is_equal_approx(0.5, 0.0001)
	_at(100)
	assert_int(_layer.quad_count()).is_equal(0)
	_runner.snapshot.tick += 60
	_now_ms = 0
	_tick_with(Rig.impact(AT, _weapon(&"tank_cannon")))
	assert_int(_layer.flashes.count()).is_equal(0)  # No impact flash.
	assert_int(_layer.quad_count()).is_equal(1)  # The dust stays.
	assert_bool(Rig.is_dust(_layer, 0)).is_true()
	assert_int(_layer.active_count()).is_equal(1)  # And no ring slot goes to a dropped flash.
	await await_idle_frame()
	assert_int(_layer.flashes.drawn()).is_equal(0)


func test_the_coded_plan_holds_the_ring_and_no_more() -> void:
	_layer.capacity = 3
	for index: int in 8:
		_tick_with(
			Rig.shot(
				Vector2i(2000 * index, 1000), Vector2i(2000 * index, 9000), _weapon(&"tank_cannon")
			)
		)
		assert_int(_layer.flashes.count()).is_equal(2 * mini(index + 1, 3))
	assert_int(_layer.active_count()).is_equal(3)


func _weapon(weapon_id: StringName) -> int:
	var index: int = _runner.snapshot.weapon_ids.find(weapon_id)
	assert_int(index).override_failure_message(String(weapon_id)).is_greater_equal(0)
	return index


## Delivers `events` as the events of a tick, the way the runner does, then plans a frame.
func _tick_with(events: PackedInt32Array) -> void:
	_runner.snapshot.events = events
	_runner.ticked.emit(_runner.snapshot.tick)
	_layer._process(0.0)


## The effects of the last tick `age` ms after they were born, planned.
func _at(age: int) -> void:
	_now_ms = age
	_layer._process(0.0)
