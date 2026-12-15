extends GdUnitTestSuite
## P773 (plan docs/plans/2026-11-29-realistic-fx.md, row P773): a blast's fireball, the FIREBALL
## branch (mode 8) of the FX uber shader. Every burst (a vehicle's death, a flyer's crash, a mine
## blast, a splash's burst) plans one FIREBALL quad into `layer.flashes` over P765's smoke: it
## swells from `fireball_size.x` to `.y` of the burst's width over `fireball_life_ms`, its centre
## `fireball_rise` of its diameter above the ground point, and reduced effects drop it. The twin
## (FxShade.fireball) is white-hot in its core at birth, red near its end and black outside its
## ball; the shader is held to the twin by tests/render/render_fx_passthrough.gd (CI).

const Rig: GDScript = preload("res://tests/view/support/effects_rig.gd")
const LIFE: String = "res://data/life_settings.tres"
const AT: Vector2i = Vector2i(12500, 9500)

var _now_ms: int = 0
var _runner: MatchRunner
var _layer: EffectsLayer


func before_test() -> void:
	_now_ms = 0
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Rig.battle()
	_runner.start()
	_layer = auto_free(EffectsLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true  # The effects are the subject, not the fog.
	_layer.clock = func() -> int: return int(LifeClock.tick_ms(_runner.snapshot.tick)) + _now_ms
	_layer.life = (load(LIFE) as LifeSettings).duplicate()
	add_child(_layer)
	_layer.set_process(false)


func after_test() -> void:
	CommandQueue.clear()


func test_the_fireball_rows_are_the_pinned_data_and_the_defaults() -> void:
	var settings: LifeSettings = load(LIFE) as LifeSettings
	var fresh: LifeSettings = LifeSettings.new()
	assert_int(settings.fireball_life_ms).is_equal(600)
	assert_int(settings.fireball_hold_ms).is_equal(120)
	assert_that(settings.fireball_size).is_equal(Vector2(0.35, 0.8))
	assert_float(settings.fireball_rise).is_equal(0.45)
	assert_float(settings.fireball_alpha).is_equal(1.0)
	assert_float(settings.fireball_cool).is_equal(0.9)
	assert_int(fresh.fireball_life_ms).is_equal(settings.fireball_life_ms)
	assert_int(fresh.fireball_hold_ms).is_equal(settings.fireball_hold_ms)
	assert_that(fresh.fireball_size).is_equal(settings.fireball_size)
	assert_float(fresh.fireball_rise).is_equal(settings.fireball_rise)
	assert_float(fresh.fireball_alpha).is_equal(settings.fireball_alpha)
	assert_float(fresh.fireball_cool).is_equal(settings.fireball_cool)


func test_mode_8_is_coded_in_the_top_of_the_red_byte_and_read_back() -> void:
	var code: Color = FxShade.encode(FxShade.Mode.FIREBALL, 0.5, 77, 0.9)
	assert_int(code.r8).is_equal(255)
	assert_int(FxShade.mode_of(code)).is_equal(FxShade.Mode.FIREBALL)
	assert_int(code.b8).is_equal(77)
	for mode: int in [FxShade.Mode.FLAME, FxShade.Mode.JET, FxShade.Mode.GLOW_TINT]:
		assert_int(FxShade.mode_of(FxShade.encode(mode, 0.0, 0, 1.0))).is_equal(mode)


func test_the_twin_is_white_hot_at_birth_red_late_and_black_outside_the_ball() -> void:
	var look: LifeSettings = load(LIFE) as LifeSettings
	var centre: Vector2 = Vector2(0.5, 0.5)
	var young: Vector3 = FxShade.fireball(_code(0.0, 40), centre, 1000.0, look)
	var old: Vector3 = FxShade.fireball(_code(0.9, 40), centre, 1000.0, look)
	assert_float(young.z).is_greater(0.5)  # Near white: the blue channel is lit.
	assert_float(young.x).is_greater_equal(young.z)
	assert_float(old.x).is_greater(old.z + 0.3)  # Cooled to red.
	assert_float(old.x + old.y + old.z).is_less(young.x + young.y + young.z)
	for seed_byte: int in [0, 40, 201]:
		for corner: Vector2 in [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0)]:
			var out: Vector3 = FxShade.fireball(_code(0.0, seed_byte), corner, 777.0, look)
			assert_float(out.length()).is_equal(0.0)


func test_nothing_reaches_the_quads_sides_whatever_the_seed_age_or_time() -> void:
	# r = 1 at a side's midpoint: the billow may not be cut off there by the quad's straight edge.
	var look: LifeSettings = load(LIFE) as LifeSettings
	var sides: Array[Vector2] = [
		Vector2(0.0, 0.5), Vector2(1.0, 0.5), Vector2(0.5, 0.0), Vector2(0.5, 1.0)
	]
	for seed_byte: int in [0, 77, 140, 201, 255]:
		for age: float in [0.0, 0.3, 0.9]:
			for ms: float in [0.0, 1337.0, 123456.0, 299999.0]:
				for side: Vector2 in sides:
					var out: Vector3 = FxShade.fireball(_code(age, seed_byte), side, ms, look)
					var note: String = "seed %d age %.1f ms %d at %s" % [seed_byte, age, ms, side]
					assert_float(out.length()).override_failure_message(note).is_equal(0.0)
	# Inside, near the side, the ball still shows: the mask only takes the last eighth of r.
	var near: Vector3 = FxShade.fireball(_code(0.0, 77), Vector2(0.2, 0.5), 123456.0, look)
	assert_float(near.length()).is_greater(0.0)


func test_the_twin_shades_a_fireball_code_as_added_light() -> void:
	var code: Color = _code(0.2, 9)
	var got: Color = FxShade.shade_local(code, Color.WHITE, Vector2(0.5, 0.5), 0.0)
	var rgb: Vector3 = FxShade.fireball(code, Vector2(0.5, 0.5), 0.0)
	assert_float(got.a).is_equal(0.0)  # Additive: premultiplied, no coverage.
	assert_float(got.r).is_equal_approx(rgb.x * float(code.a8) / 255.0, 0.0001)
	assert_float(got.g).is_equal_approx(rgb.y * float(code.a8) / 255.0, 0.0001)


func test_the_smooth_noise_meets_the_texels_and_is_flat_at_them() -> void:
	var side: float = float(FxNoise.SIDE)
	for cell: Vector2i in [Vector2i(0, 0), Vector2i(5, 9), Vector2i(127, 64)]:
		var x: float = (cell.x + 0.5) / side
		var y: float = (cell.y + 0.5) / side
		var note: String = "texel %s" % cell
		var at: float = FxNoise.smooth_value(x, y)
		assert_float(at).override_failure_message(note).is_equal_approx(
			FxNoise.texel(cell.x, cell.y), 0.0001
		)
		# Flat at the texel: a tenth of a texel on, the fade is 0.028 where the linear weight is 0.1.
		var step: float = 0.1 / side
		var smooth: float = absf(FxNoise.smooth_value(x + step, y) - at)
		var linear: float = absf(FxNoise.value(x + step, y) - FxNoise.value(x, y))
		assert_bool(smooth <= linear * 0.3 + 0.00001).override_failure_message(note).is_true()
		# Halfway between two texels both noises are their mean.
		var mid: float = (cell.x + 1.0) / side
		assert_float(FxNoise.smooth_value(mid, y)).override_failure_message(note).is_equal_approx(
			FxNoise.value(mid, y), 0.0001
		)


func test_a_death_burst_plans_one_fireball_that_swells_and_rises_from_the_ground() -> void:
	var life: LifeSettings = _layer.life
	var ground: Vector2 = IsoProjection.ground_to_px(AT.x, AT.y)
	_tick_with(Rig.died(AT, _type(&"light_tank")))
	for age_ms: int in [0, 120, 300, 599]:
		_at(age_ms)
		var note: String = "age %d ms" % age_ms
		var index: int = _fireball()
		assert_int(index).override_failure_message(note).is_not_equal(-1)
		var age: float = float(age_ms) / float(life.fireball_life_ms)
		var size: Vector2 = life.fireball_size
		var diameter: float = EffectsLayer.BURST_PX * lerpf(size.x, size.y, age)
		var rect: Rect2 = _layer.flashes.rect(index)
		assert_float(rect.size.x).override_failure_message(note).is_equal_approx(diameter, 0.01)
		assert_float(rect.get_center().length()).override_failure_message(note).is_less(0.01)
		var centre: Vector2 = ground - Vector2(0.0, diameter * life.fireball_rise)
		var origin: Vector2 = _layer.flashes.origin(index)
		assert_float(origin.distance_to(centre)).override_failure_message(note).is_less(0.5)
		var code: Color = _layer.flashes.code(index)
		assert_int(code.g8).override_failure_message(note).is_equal(roundi(age * 255.0))
		var alpha: float = EffectsLayer.hold_then_fade(
			age_ms, life.fireball_hold_ms, life.fireball_life_ms
		)
		assert_int(code.a8).override_failure_message(note).is_equal(roundi(alpha * 255.0))
	_at(life.fireball_life_ms)
	assert_int(_fireball()).is_equal(-1)  # Its life is over; the smoke plays on.
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()


func test_the_sizes_and_times_come_from_the_settings() -> void:
	_layer.life.fireball_life_ms = 1000
	_layer.life.fireball_size = Vector2(1.0, 2.0)
	_layer.life.fireball_rise = 0.0
	_layer.life.fireball_alpha = 0.5
	var ground: Vector2 = IsoProjection.ground_to_px(AT.x, AT.y)
	_tick_with(Rig.died(AT, _type(&"light_tank")))
	_at(500)
	var index: int = _fireball()
	assert_float(_layer.flashes.rect(index).size.x).is_equal_approx(
		EffectsLayer.BURST_PX * 1.5, 0.01
	)
	assert_float(_layer.flashes.origin(index).distance_to(ground)).is_less(0.5)
	var alpha: float = EffectsLayer.hold_then_fade(500, _layer.life.fireball_hold_ms, 1000) * 0.5
	assert_int(_layer.flashes.code(index).a8).is_equal(roundi(alpha * 255.0))
	_at(900)
	assert_int(_fireball()).is_not_equal(-1)  # Still alive past the default 600 ms.


func test_every_blast_kind_has_a_fireball() -> void:
	_runner.snapshot.weapon_blast_milli = PackedInt32Array([1000])
	_tick_with(PackedInt32Array([World.Event.MINE_BLAST, 1, AT.x, AT.y, 0, 2, 0, 0]))
	assert_int(_fireball()).is_not_equal(-1)
	assert_float(_layer.flashes.rect(_fireball()).size.x).is_equal_approx(
		2.0 * IsoProjection.ellipse_px(1000).x * _layer.life.fireball_size.x, 0.01
	)
	_later()
	_tick_with(Rig.impact(AT, _weapon(&"tank_cannon"), 3, 7, 1500))  # A splash's burst.
	assert_int(_fireball()).is_not_equal(-1)
	_later()
	_tick_with(Rig.impact(AT, _weapon(&"tank_cannon"), 3, 7))  # No splash: dust, no burst.
	assert_int(_fireball()).is_equal(-1)
	_later()
	_tick_with(PackedInt32Array())
	_layer.burst_at(Vector2(321.0, 123.0))  # A flyer's crash.
	_layer._process(0.0)
	assert_int(_fireball()).is_not_equal(-1)


func test_reduced_effects_keep_the_smoke_and_drop_the_fireball() -> void:
	_layer.life.reduced = true
	_tick_with(Rig.died(AT, _type(&"light_tank")))
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()
	assert_int(_fireball()).is_equal(-1)


## The index of the plan's fireball quad, -1 when there is none (at most one per burst here).
func _fireball() -> int:
	var found: int = -1
	for index: int in _layer.flashes.count():
		if FxShade.mode_of(_layer.flashes.code(index)) == FxShade.Mode.FIREBALL:
			assert_int(found).is_equal(-1)
			found = index
	return found


func _code(age: float, seed_byte: int) -> Color:
	return FxShade.encode(FxShade.Mode.FIREBALL, age, seed_byte, 1.0)


## Four seconds of match time on: the effects before are gone.
func _later() -> void:
	_runner.snapshot.tick += 60
	_now_ms = 0


func _tick_with(events: PackedInt32Array) -> void:
	_runner.snapshot.events = events
	_runner.ticked.emit(_runner.snapshot.tick)
	_layer._process(0.0)


func _at(age: int) -> void:
	_now_ms = age
	_layer._process(0.0)


func _weapon(weapon_id: StringName) -> int:
	return _runner.snapshot.weapon_ids.find(weapon_id)


func _type(type_id: StringName) -> int:
	return _runner.snapshot.type_ids.find(type_id)
