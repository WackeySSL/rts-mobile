extends GdUnitTestSuite
## FxRing's flipbook kinds (plan P751, ADR 0059): every kind starts with one frame per look, so
## today's look is unchanged (the quad's frame is the look, as before); a one-shot flipbook plays
## its frames over the puff's life and clamps at the last; a looped one steps every `frame_ms` from
## the phase `LifeClock.pick(look, PHASE_SALT, frames)` and wraps; a look keeps its own frames;
## each quad gives its age fraction and seed, a compact keeps the seed, and the same match time
## plans the same quads. Headless: the plan, not pixels.

const KINDS: Array[StringName] = [&"smoke", &"fire"]
const SMOKE: int = 0
const FIRE: int = 1
const STYLE: int = 0
const LIFE_MS: float = 1000.0
const LOOK: int = 0x2A5B3C1D

var _ring: FxRing


func before_test() -> void:
	_ring = FxRing.new()
	_ring.setup(KINDS, 2)
	_ring.set_style(STYLE, SMOKE, LIFE_MS, 0.0, 0.0, Vector2.ONE, 1.0, 0.0)
	_ring.set_style(1, FIRE, LIFE_MS, 0.0, 0.0, Vector2.ONE, 1.0, 0.0)
	_ring.size_to(8)


## `count` regions of 32 px, one after the other: a flipbook's frames, look by look.
func _regions(count: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for i: int in count:
		out.append(Rect2(i * 32.0, 0.0, 32.0, 32.0))
	return out


## The frame of the one puff's quad at `age_ms`.
func _frame_at(age_ms: float) -> int:
	_ring.plan(age_ms)
	assert_int(_ring.quad_count()).is_equal(1)
	return _ring.quad_frame(0)


func test_a_kind_nobody_animates_shows_the_look_as_before() -> void:
	for look: int in [0, 1, 2, 5, LOOK]:
		_ring.clear()
		_ring.add(STYLE, Vector2.ZERO, 0.0, look)
		for age: float in [0.0, 400.0, 999.0]:
			assert_int(_frame_at(age)).is_equal(look % LifeRegions.FRAMES[&"smoke"])


func test_a_one_shot_flipbook_plays_once_over_the_life_and_clamps_at_the_last_frame() -> void:
	_ring.set_animation(SMOKE, _regions(4), 4, 0.0, false)
	_ring.add(STYLE, Vector2.ZERO, 0.0, LOOK)
	var expected: Dictionary = {0.0: 0, 249.0: 0, 250.0: 1, 600.0: 2, 750.0: 3, 999.9: 3}
	for age: float in expected:
		assert_int(_frame_at(age)).override_failure_message(str(age)).is_equal(expected[age])


func test_a_looped_flipbook_steps_from_its_phase_and_wraps() -> void:
	_ring.set_animation(SMOKE, _regions(4), 4, 100.0, true)
	_ring.add(STYLE, Vector2.ZERO, 0.0, LOOK)
	var phase: int = LifeClock.pick(LOOK, FxRing.PHASE_SALT, 4)
	for step: int in 9:
		var age: float = step * 100.0 + 50.0
		assert_int(_frame_at(age)).override_failure_message(str(age)).is_equal((phase + step) % 4)


func test_two_seeds_start_a_loop_at_their_own_phases() -> void:
	_ring.set_animation(SMOKE, _regions(8), 8, 100.0, true)
	var phases: Dictionary = {}
	for look: int in 16:
		_ring.clear()
		_ring.add(STYLE, Vector2.ZERO, 0.0, look * 7919)
		phases[_frame_at(0.0)] = true
		assert_int(_frame_at(0.0)).is_equal(LifeClock.pick(look * 7919, FxRing.PHASE_SALT, 8))
	assert_int(phases.size()).is_greater(1)  # Not every puff in step.


func test_each_look_keeps_its_own_frames() -> void:
	_ring.set_animation(FIRE, _regions(6), 3, 0.0, false)  # Two looks of three frames.
	_ring.add(1, Vector2.ZERO, 0.0, 1)  # Look 1.
	assert_int(_frame_at(0.0)).is_equal(3)
	assert_int(_frame_at(999.0)).is_equal(5)
	_ring.clear()
	_ring.add(1, Vector2.ZERO, 0.0, 2)  # Look 2 of two: look 0.
	assert_int(_frame_at(500.0)).is_equal(1)


func test_a_quad_gives_its_age_fraction_and_seed_and_a_compact_keeps_the_seed() -> void:
	_ring.add(STYLE, Vector2.ZERO, 0.0, 11)
	_ring.add(STYLE, Vector2.ZERO, 600.0, LOOK)
	_ring.plan(900.0)
	assert_float(_ring.quad_age(0)).is_equal_approx(0.9, 0.0001)
	assert_int(_ring.quad_seed(0)).is_equal(11)
	assert_float(_ring.quad_age(1)).is_equal_approx(0.3, 0.0001)
	assert_int(_ring.quad_seed(1)).is_equal(LOOK)
	_ring.compact(1200.0)  # The first has lived out.
	assert_int(_ring.count()).is_equal(1)
	_ring.plan(1200.0)
	assert_int(_ring.quad_seed(0)).is_equal(LOOK)
	assert_float(_ring.quad_age(0)).is_equal_approx(0.6, 0.0001)


func test_the_same_match_time_plans_the_same_quads() -> void:
	_ring.set_animation(SMOKE, _regions(4), 4, 70.0, true)
	for i: int in 6:
		_ring.add(STYLE, Vector2(i * 10.0, 0.0), i * 90.0, LOOK + i)
	var first: Array = _snapshot(733.3)
	for again: int in 3:
		assert_array(_snapshot(733.3)).is_equal(first)


func _snapshot(now_ms: float) -> Array:
	_ring.plan(now_ms)
	var out: Array = []
	for i: int in _ring.quad_count():
		out.append([_ring.quad_rect(i), _ring.quad_frame(i), _ring.quad_age(i), _ring.quad_seed(i)])
	return out
