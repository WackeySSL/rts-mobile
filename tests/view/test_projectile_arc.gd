# gdlint: ignore=max-public-methods
extends GdUnitTestSuite
## The climb and arc of the projectiles (plan row P885b, `docs/plans/2026-12-01-projectile-look.md`
## section 2 point 5), headless: `ProjectileLayer` draws a shot `quad_height` px above its ground
## path by the share of its flight it has flown, tilts the body by the arc's slope, and puts a soft
## ground shadow of the effects page under it. Pixels cannot be read headless: the tests read the
## plan (`quad_*`, `ProjectileArc`) and the layer's source for what `_draw` paints. The sim hash is
## here too: the layers read the snapshot, so a match run with them has the hash of one without.

const DEFAULTS: LifeSettings = preload("res://data/life_settings.tres")
const SCRIPT_PATH: String = "res://game/view/ProjectileLayer.gd"
## The weapons of the snapshot written for these cases, by index.
const LOB: int = 0
const CLIMB: int = 1
const CLIMB_B: int = 2
const FLAT: int = 3
const WEAPONS: Array[StringName] = [&"artillery_gun", &"rocket", &"breaker_rocket", &"tank_cannon"]
const FROM: Vector2i = Vector2i(10000, 10000)
const ARTILLERY_LIFT: float = 18.0  ## SpriteLift's row of the artillery_gun, no sorted world.
const TANK_LIFT: float = 14.0
const ROCKET_LIFT: float = 13.0

var _runner: MatchRunner
var _layer: ProjectileLayer


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = _duel(&"light_tank")
	_runner.start()
	_layer = auto_free(ProjectileLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true  # The arc is the subject, not the fog (test_fog_hiding.gd).
	add_child(_layer)
	_layer.set_process(false)  # Frames come only from _frame().
	var names: Array[StringName] = WEAPONS.duplicate()
	_runner.snapshot.weapon_ids = names


func after_test() -> void:
	CommandQueue.clear()


# --- the fraction of the flight ---------------------------------------------------------------


func test_the_fraction_is_the_ticks_flown_over_the_whole_flight_read_from_ticks_still_to_fly(
) -> void:
	var aim: Vector2i = FROM + Vector2i(0, 6000)
	_launch(0, 5, LOB, FROM, aim, 10)  # The launch tick: proj_ticks is the whole flight.
	assert_int(_layer.active_count()).is_equal(0)  # Not drawn yet (no heading).
	for flown: int in range(1, 10):  # The last tick the shell is still in the pool is 9 flown.
		_fly(0, 5, LOB, FROM, aim, 10, flown, 1.0)
		var note: String = "flown %d" % flown
		(
			assert_float(_layer.arc().fraction(0, 10 - flown, 1.0))
			. override_failure_message(note)
			. is_equal_approx(flown / 10.0, 0.0001)
		)
		# A tick's way in: the previous tick's share, then the tick's own.
		assert_float(_layer.arc().fraction(0, 10 - flown, 0.0)).is_equal_approx(
			(flown - 1) / 10.0, 0.0001
		)
		assert_float(_layer.arc().fraction(0, 10 - flown, 0.5)).is_equal_approx(
			(flown - 0.5) / 10.0, 0.0001
		)
		var peak: float = _layer.arc().peak(0)
		assert_float(_layer.quad_height(0)).override_failure_message(note).is_equal_approx(
			ProjectileArc.height_at(flown / 10.0, peak, 0.0), 0.001
		)


func test_the_fraction_runs_from_nothing_to_all_over_a_real_flight_of_the_sim() -> void:
	_runner.scenario = _duel(&"artillery")
	_runner.start()
	_layer.runner = _runner
	var launched: int = -1
	var total: int = 0
	var seen: Array[float] = []
	var heights: Array[float] = []
	for _tick: int in 120:
		_runner.run_ticks(1)
		var snap: MatchSnapshot = _runner.snapshot
		_layer._process(0.0)
		if launched < 0:
			for slot: int in snap.proj_id.size():
				if snap.proj_id[slot] != 0 and snap.proj_id[slot] != snap.prev_proj_id[slot]:
					launched = slot
					total = snap.proj_ticks[slot]
			continue
		if snap.proj_id[launched] == 0:
			break  # It landed: the slot is free.
		assert_int(_layer.active_count()).is_equal(1)
		seen.append(_layer.arc().fraction(launched, snap.proj_ticks[launched], 1.0))
		heights.append(_layer.quad_height(0))
	assert_int(launched).is_greater_equal(0)
	assert_int(total).is_greater(2)
	assert_int(seen.size()).is_equal(total - 1)  # Every tick from 1 flown to total - 1.
	assert_float(seen[0]).is_equal_approx(1.0 / total, 0.0001)
	assert_float(seen[seen.size() - 1]).is_equal_approx((total - 1.0) / total, 0.0001)
	for at: int in range(1, seen.size()):
		assert_float(seen[at]).is_greater(seen[at - 1])
	assert_float(heights.max()).is_greater(5.0)  # A real lob stands above its path.


func test_a_reused_slot_starts_over_with_its_new_flight_and_range() -> void:
	_launch(0, 5, LOB, FROM, FROM + Vector2i(0, 14000), 10)
	_fly(0, 5, LOB, FROM, FROM + Vector2i(0, 14000), 10, 5, 1.0)
	assert_float(_layer.arc().peak(0)).is_equal_approx(70.0, 0.001)  # Capped.
	# Another projectile takes the slot: a shorter flight over a short range.
	var aim: Vector2i = FROM + Vector2i(0, 3000)
	_launch(0, 6, LOB, FROM, aim, 4)
	var range_px: float = IsoProjection.ground_to_px(FROM.x, FROM.y).distance_to(
		IsoProjection.ground_to_px(aim.x, aim.y)
	)
	assert_float(_layer.arc().peak(0)).is_equal_approx(0.2 * range_px, 0.01)
	_fly(0, 6, LOB, FROM, aim, 4, 1, 1.0)
	assert_float(_layer.arc().fraction(0, 3, 1.0)).is_equal_approx(0.25, 0.0001)
	assert_float(_layer.quad_height(0)).is_equal_approx(
		ProjectileArc.height_at(0.25, 0.2 * range_px, 0.0), 0.001
	)


func test_a_slot_first_met_in_flight_is_flat_until_it_is_reused() -> void:
	var aim: Vector2i = FROM + Vector2i(0, 6000)
	_fly(0, 7, LOB, FROM, aim, 10, 5, 1.0)  # No launch tick seen: nothing says how far it flew.
	assert_int(_layer.active_count()).is_equal(1)
	assert_float(_layer.quad_height(0)).is_equal(0.0)
	assert_float(_layer.quad_shadow_size(0).x).is_equal(0.0)
	_launch(0, 8, LOB, FROM, aim, 10)
	_fly(0, 8, LOB, FROM, aim, 10, 5, 1.0)
	assert_float(_layer.quad_height(0)).is_greater(10.0)


# --- the profiles -----------------------------------------------------------------------------


func test_the_lob_rises_to_its_peak_at_the_middle_and_falls_to_nothing() -> void:
	for peak: float in [20.0, 70.0]:
		assert_float(ProjectileArc.height_at(0.0, peak, 0.0)).is_equal(0.0)
		assert_float(ProjectileArc.height_at(1.0, peak, 0.0)).is_equal(0.0)
		assert_float(ProjectileArc.height_at(0.5, peak, 0.0)).is_equal_approx(peak, 0.0001)
		var last: float = 0.0
		for step: int in range(1, 51):  # Up to the middle: strictly higher each time.
			var high: float = ProjectileArc.height_at(step / 100.0, peak, 0.0)
			assert_float(high).is_greater(last)
			last = high
		for step: int in range(51, 101):  # Then strictly lower, and the same as the way up.
			var high: float = ProjectileArc.height_at(step / 100.0, peak, 0.0)
			if step < 100:
				assert_float(high).is_less(last)
			else:
				assert_float(high).is_equal(0.0)
			assert_float(high).is_equal_approx(
				ProjectileArc.height_at(1.0 - step / 100.0, peak, 0.0), 0.0001
			)
			last = high


func test_the_layers_lob_is_highest_at_the_middle_of_a_real_length_flight() -> void:
	var aim: Vector2i = FROM + Vector2i(0, 8000)
	_launch(0, 5, LOB, FROM, aim, 30)
	var heights: Array[float] = []
	for flown: int in range(1, 30):
		_fly(0, 5, LOB, FROM, aim, 30, flown, 1.0)
		heights.append(_layer.quad_height(0))
	assert_int(heights.find(heights.max())).is_equal(14)  # 15 flown of 30, the middle.
	for at: int in range(1, 15):
		assert_float(heights[at]).is_greater(heights[at - 1])
	for at: int in range(15, 29):
		assert_float(heights[at]).is_less(heights[at - 1])
	assert_float(heights[28]).is_less(0.15 * heights[14])  # Nearly down at the last tick drawn.


func test_the_lobs_peak_scales_with_the_range_up_to_the_cap() -> void:
	var peaks: Array[float] = []
	for tiles: int in [2, 4, 6, 8, 12, 20]:
		var aim: Vector2i = FROM + Vector2i(0, tiles * 1000)
		_launch(0, 100 + tiles, LOB, FROM, aim, 10)
		peaks.append(_layer.arc().peak(0))
		var range_px: float = IsoProjection.ground_to_px(FROM.x, FROM.y).distance_to(
			IsoProjection.ground_to_px(aim.x, aim.y)
		)
		assert_float(peaks[peaks.size() - 1]).is_equal_approx(minf(70.0, 0.2 * range_px), 0.01)
	assert_float(peaks[1] / peaks[0]).is_equal_approx(2.0, 0.01)  # Twice the range, twice the peak.
	assert_float(peaks[2] / peaks[0]).is_equal_approx(3.0, 0.01)
	assert_float(peaks[3]).is_greater(peaks[2])
	assert_float(peaks[4]).is_equal_approx(70.0, 0.001)  # The cap, and no more past it.
	assert_float(peaks[5]).is_equal_approx(70.0, 0.001)


func test_the_missile_climbs_for_a_quarter_second_then_sinks_gently_to_nothing() -> void:
	var climb: float = DEFAULTS.proj_arc_height[&"climb"].z * Sim.TICK_RATE / 1000.0 / 20.0
	assert_float(climb).is_equal_approx(0.1875, 0.0001)  # A quarter second of a 20 tick flight.
	var peak: float = 18.0
	assert_float(ProjectileArc.height_at(0.0, peak, climb)).is_equal(0.0)
	assert_float(ProjectileArc.height_at(climb, peak, climb)).is_equal_approx(peak, 0.0001)
	assert_float(ProjectileArc.height_at(1.0, peak, climb)).is_equal(0.0)
	var last: float = 0.0
	for step: int in range(1, 101):  # Up for the climb, never above the peak.
		var at: float = climb * step / 100.0
		var high: float = ProjectileArc.height_at(at, peak, climb)
		assert_float(high).is_greater(last)
		last = high
	for step: int in range(1, 101):  # Then down, never up again, flat at both ends of the sinking.
		var at: float = climb + (1.0 - climb) * step / 100.0
		var high: float = ProjectileArc.height_at(at, peak, climb)
		assert_float(high).is_less(last)
		last = high
	# Gentle: right after the top it falls slower than a straight line down would, and the last
	# tick of a 20 tick flight is within a few percent of the ground.
	assert_float(ProjectileArc.height_at(climb + 0.05, peak, climb)).is_greater(0.95 * peak)
	assert_float(ProjectileArc.height_at(0.95, peak, climb)).is_less(0.02 * peak)


func test_the_layers_missile_peaks_in_its_first_quarter_second_and_comes_down_by_the_end() -> void:
	var aim: Vector2i = FROM + Vector2i(5500, 0)
	_launch(0, 5, CLIMB_B, FROM, aim, 20)
	var heights: Array[float] = []
	for flown: int in range(1, 20):
		_fly(0, 5, CLIMB_B, FROM, aim, 20, flown, 1.0)
		heights.append(_layer.quad_height(0))
	var top: int = heights.find(heights.max())
	assert_int(top).is_between(2, 4)  # 3 to 5 ticks flown: about 0.25 s at 15 ticks a second.
	for at: int in range(1, top + 1):
		assert_float(heights[at]).is_greater(heights[at - 1])
	for at: int in range(top + 1, heights.size()):
		assert_float(heights[at]).is_less(heights[at - 1])
	assert_float(heights[heights.size() - 1]).is_less(0.05 * heights.max())
	var range_px: float = IsoProjection.ground_to_px(FROM.x, FROM.y).distance_to(
		IsoProjection.ground_to_px(aim.x, aim.y)
	)
	assert_float(heights.max()).is_less_equal(minf(20.0, 0.09 * range_px) + 0.001)


func test_a_direct_fire_shell_flies_flat_with_no_shadow_and_no_tilt() -> void:
	var aim: Vector2i = FROM + Vector2i(4000, 1000)
	_launch(0, 5, FLAT, FROM, aim, 8)
	for flown: int in range(1, 8):
		_fly(0, 5, FLAT, FROM, aim, 8, flown, 0.0)
		assert_float(_layer.quad_height(0)).is_equal(0.0)
		assert_float(_layer.quad_shadow_size(0).x).is_equal(0.0)
		var from: Vector2i = _at(FROM, aim, 8, flown - 1)
		var to: Vector2i = _at(FROM, aim, 8, flown)
		assert_float(_layer.quad_angle(0)).is_equal_approx(
			IsoProjection.screen_angle(float(to.x - from.x), float(to.y - from.y)), 0.0001
		)
		assert_vector(_layer.quad_position(0)).is_equal_approx(
			IsoProjection.ground_to_px(from.x, from.y) - Vector2(0.0, TANK_LIFT),
			Vector2(0.001, 0.001)
		)
		assert_vector(_layer.quad_shadow_position(0)).is_equal_approx(
			IsoProjection.ground_to_px(from.x, from.y), Vector2(0.001, 0.001)
		)


func test_every_arc_weapon_of_the_data_names_a_profile_with_a_row_and_a_shadow() -> void:
	var arcs: Dictionary[StringName, StringName] = {
		&"artillery_gun": &"lob",
		&"arcline_gun": &"lob",
		&"breaker_rocket": &"climb",
		&"rocket": &"climb",
	}
	assert_dict(DEFAULTS.proj_arc).is_equal(arcs)
	for profile: StringName in [&"lob", &"climb"]:
		var row: Vector3 = DEFAULTS.proj_arc_height[profile]
		assert_float(row.x).is_greater(0.0)
		assert_float(row.y).is_greater(0.0)
		assert_float(DEFAULTS.proj_shadow[profile].x).is_greater(0.0)
		assert_float(DEFAULTS.proj_shadow[profile].y).is_between(0.0, 1.0)
	assert_float(DEFAULTS.proj_arc_height[&"lob"].z).is_equal(0.0)  # A parabola.
	assert_float(DEFAULTS.proj_arc_height[&"climb"].z).is_equal(250.0)  # A quarter second.
	for weapon: StringName in [&"tank_cannon", &"heavy_cannon", &"turret_gun", &"redoubt_gun"]:
		assert_bool(DEFAULTS.proj_arc.has(weapon)).is_false()  # Direct fire: flat.
	for weapon: StringName in [&"burst_stack_gun", &"sky_needle_gun"]:
		assert_bool(DEFAULTS.proj_arc.has(weapon)).is_false()


# --- the tilt and the exhaust -----------------------------------------------------------------


func test_a_rising_body_tips_nose_up_and_a_falling_one_nose_down_within_the_data_cap() -> void:
	var aim: Vector2i = FROM + Vector2i(8000, 0)
	_launch(0, 5, LOB, FROM, aim, 30)
	var cap: float = deg_to_rad(DEFAULTS.proj_pitch_max)
	var tilts: Array[float] = []
	for flown: int in [2, 15, 28]:
		_fly(0, 5, LOB, FROM, aim, 30, flown, 0.0)
		var from: Vector2i = _at(FROM, aim, 30, flown - 1)
		var to: Vector2i = _at(FROM, aim, 30, flown)
		tilts.append(
			(
				_layer.quad_angle(0)
				- IsoProjection.screen_angle(float(to.x - from.x), float(to.y - from.y))
			)
		)
	assert_float(tilts[0]).is_less(-0.05)  # East, climbing: the nose points up the screen.
	assert_float(tilts[1]).is_equal_approx(0.0, 0.05)  # The top of the lob is level.
	assert_float(tilts[2]).is_greater(0.05)  # Falling: nose down.
	for tilt: float in tilts:
		assert_float(absf(tilt)).is_less_equal(cap + 0.0001)


func test_the_exhaust_stays_on_the_tail_of_a_lifted_and_tilted_body_within_a_pixel() -> void:
	var page: FxPage = FxPage.shared()
	var image: Image = page.texture().get_image()
	for weapon: int in [CLIMB, CLIMB_B]:
		var kind: StringName = &"wildcatter_rocket" if weapon == CLIMB else &"breaker_missile"
		for degrees: float in [0.0, 90.0, 180.0, 45.0]:
			var move: Vector2i = Vector2i(
				roundi(5500.0 * cos(deg_to_rad(degrees))), roundi(5500.0 * sin(deg_to_rad(degrees)))
			)
			var aim: Vector2i = FROM + move
			_launch(0, 5, weapon, FROM, aim, 20)
			_fly(0, 5, weapon, FROM, aim, 20, 2, 0.5)  # Climbing.
			var note: String = "%s at %.0f degrees" % [kind, degrees]
			assert_float(_layer.quad_height(0)).override_failure_message(note).is_greater(3.0)
			assert_int(_layer.exhaust_count()).is_equal(1)
			var frame: int = _layer.quad_frame(0)
			var region: Rect2i = Rect2i(page.proj_region(kind, frame))
			var scale: float = _layer.quad_size(0).x / float(region.size.x)
			var drawn_turn: float = _turn_of(frame) + _layer.quad_angle(0)  # The body as drawn.
			var axis: Vector2 = Vector2.from_angle(_turn_of(frame))
			var middle: Vector2 = Vector2(region.size) * 0.5
			var reach: float = 0.0
			for y: int in region.size.y:
				for x: int in region.size.x:
					if image.get_pixel(region.position.x + x, region.position.y + y).a > 0.5:
						reach = minf(reach, (Vector2(x + 0.5, y + 0.5) - middle).dot(axis) * scale)
			var tail: Vector2 = (
				_layer.quad_position(0) + Vector2.from_angle(drawn_turn + PI) * -reach
			)
			(
				assert_float(_layer.exhaust().nozzle(0).distance_to(tail))
				. override_failure_message(
					(
						note
						+ (
							": nozzle %s, tail of the drawn body %s"
							% [_layer.exhaust().nozzle(0), tail]
						)
					)
				)
				. is_less(1.0)
			)


# --- the shadow --------------------------------------------------------------------------------


func test_the_shadow_sits_on_the_ground_path_point_and_the_body_above_it() -> void:
	var aim: Vector2i = FROM + Vector2i(0, 8000)
	_launch(0, 5, LOB, FROM, aim, 30)
	_fly(0, 5, LOB, FROM, aim, 30, 15, 1.0)  # Mid flight: the highest the body stands.
	var ground: Vector2 = IsoProjection.ground_to_px(
		_at(FROM, aim, 30, 15).x, _at(FROM, aim, 30, 15).y
	)
	var high: float = _layer.quad_height(0)
	assert_float(high).is_equal_approx(_layer.arc().peak(0), 0.01)
	assert_vector(_layer.quad_shadow_position(0)).is_equal_approx(ground, Vector2(0.001, 0.001))
	# No muzzle lift and no height in the shadow; both in the body (half the lift left at t = 0.5).
	assert_vector(_layer.quad_position(0)).is_equal_approx(
		ground - Vector2(0.0, ARTILLERY_LIFT * 0.5 + high), Vector2(0.001, 0.001)
	)
	assert_float(_layer.quad_position(0).x).is_equal(_layer.quad_shadow_position(0).x)
	# At the peak the shadow has shrunk and faded by the data's share; a 2:1 ellipse.
	var share: float = 1.0 - DEFAULTS.proj_shadow_fade
	var row: Vector2 = DEFAULTS.proj_shadow[&"lob"]
	assert_float(_layer.quad_shadow_size(0).x).is_equal_approx(row.x * share, 0.001)
	assert_float(_layer.quad_shadow_size(0).y).is_equal_approx(row.x * share * 0.5, 0.001)
	assert_float(_layer.quad_shadow_alpha(0)).is_equal_approx(row.y * share, 0.001)
	# Near the ground it is bigger and darker than at the top.
	_fly(0, 5, LOB, FROM, aim, 30, 2, 1.0)
	assert_float(_layer.quad_shadow_size(0).x).is_greater(row.x * share)
	assert_float(_layer.quad_shadow_alpha(0)).is_greater(row.y * share)
	assert_float(_layer.quad_shadow_size(0).x).is_less(row.x + 0.001)
	# Every missile and artillery weapon has one, and a cannon's shell none.
	aim = FROM + Vector2i(0, 6000)
	for weapon: int in [LOB, CLIMB, CLIMB_B, FLAT]:
		_launch(0, 10 + weapon, weapon, FROM, aim, 12)
		_fly(0, 10 + weapon, weapon, FROM, aim, 12, 3, 0.5)
		var wide: float = _layer.quad_shadow_size(0).x
		assert_bool(wide > 0.0).override_failure_message("weapon %d" % weapon).is_equal(
			weapon != FLAT
		)


func test_an_arc_shot_leaves_the_muzzle_and_lands_on_its_shadow_by_a_linear_lift() -> void:
	for weapon: int in [LOB, CLIMB, CLIMB_B]:
		var lift: float = [ARTILLERY_LIFT, ROCKET_LIFT, ROCKET_LIFT][weapon]
		var aim: Vector2i = FROM + Vector2i(0, 6000)
		_launch(0, 20 + weapon, weapon, FROM, aim, 12)
		var note: String = "weapon %d" % weapon
		# t = 0: out of the muzzle at its lift, as before, with no height yet.
		_fly(0, 20 + weapon, weapon, FROM, aim, 12, 1, 0.0)
		var gap: float = _layer.quad_shadow_position(0).y - _layer.quad_position(0).y
		assert_float(gap).override_failure_message(note).is_equal_approx(lift, 0.001)
		# Between: the lift shrinks linearly, the arc adds its height.
		for flown: int in range(1, 12):
			_fly(0, 20 + weapon, weapon, FROM, aim, 12, flown, 1.0)
			var t: float = flown / 12.0
			gap = _layer.quad_shadow_position(0).y - _layer.quad_position(0).y
			assert_float(gap).override_failure_message("%s t %.2f" % [note, t]).is_equal_approx(
				lift * (1.0 - t) + _layer.quad_height(0), 0.001
			)
		# t = 1 (the impact tick, which the layer never draws): on its shadow, to the pixel.
		_fly(0, 20 + weapon, weapon, FROM, aim, 12, 12, 1.0)
		assert_vector(_layer.quad_position(0)).override_failure_message(note).is_equal_approx(
			_layer.quad_shadow_position(0), Vector2(1.0, 1.0)
		)


func test_reduced_effects_drop_the_shadow_and_keep_the_arc() -> void:
	var aim: Vector2i = FROM + Vector2i(0, 8000)
	_launch(0, 5, LOB, FROM, aim, 30)
	_fly(0, 5, LOB, FROM, aim, 30, 15, 1.0)
	var full_height: float = _layer.quad_height(0)
	assert_float(_layer.quad_shadow_size(0).x).is_greater(0.0)
	var look: LifeSettings = DEFAULTS.duplicate() as LifeSettings
	look.reduced = true
	_layer.life = look
	_fly(0, 5, LOB, FROM, aim, 30, 15, 1.0)
	assert_float(_layer.quad_height(0)).is_equal_approx(full_height, 0.0001)
	assert_float(_layer.quad_shadow_size(0).x).is_equal(0.0)
	assert_float(_layer.quad_shadow_alpha(0)).is_equal(0.0)


func test_the_shadow_is_a_soft_dark_region_of_the_same_page_painted_before_every_body() -> void:
	var page: FxPage = FxPage.shared()
	var region: Rect2 = page.region(FxPage.effects_key(&"shadow"))
	assert_vector(region.size).is_equal(Vector2(FxShadowCell.SIDE, FxShadowCell.SIDE))
	assert_vector(_layer._shadow_on_page.position).is_equal(region.position)
	var image: Image = page.texture().get_image()
	var centre: Color = image.get_pixelv(Vector2i(region.position) + Vector2i(16, 16))
	var rim: Color = image.get_pixelv(Vector2i(region.position) + Vector2i(1, 1))
	assert_float(centre.a).is_greater(0.8)
	assert_float(centre.r + centre.g + centre.b).is_less(0.05)  # Black.
	assert_float(rim.a).is_less(0.01)
	# The soft fall off: alpha never rises towards the rim along a row.
	var last: float = 2.0
	for x: int in range(16, 32):
		var alpha: float = FxShadowCell.alpha_of(x, 16)
		assert_float(alpha).is_less_equal(last)
		last = alpha
	# In _draw, the page texture and the shadow's rect come before the first body's rect.
	var source: String = FileAccess.get_file_as_string(SCRIPT_PATH)
	var draw: String = source.substr(source.find("func _draw()"))
	draw = draw.substr(0, draw.find("\n\n\n"))
	assert_int(draw.find("_shadow_on_page")).is_greater(0)
	assert_int(draw.find("_shadow_on_page")).is_less(draw.find("_rects[kind]"))
	assert_int(draw.count("_page.texture()")).is_equal(1)
	assert_int(source.count("= load(")).is_equal(0)
	assert_int(source.count("Texture2D = ")).is_equal(1)


func test_draw_paints_a_shadow_for_each_arc_quad_and_none_for_a_flat_one() -> void:
	await await_idle_frame()
	var aim: Vector2i = FROM + Vector2i(0, 6000)
	_launch(0, 5, LOB, FROM, aim, 12)
	_launch(1, 6, FLAT, FROM, aim, 12)
	_launch(2, 7, CLIMB, FROM, aim, 12)
	for slot: int in 3:
		var weapon: int = [LOB, FLAT, CLIMB][slot]
		_fly(slot, 5 + slot, weapon, FROM, aim, 12, 4, 0.0)
	assert_int(_layer.active_count()).is_equal(3)
	await await_idle_frame()
	assert_int(_layer.drawn_count()).is_equal(1)  # Only the climbing missile has a body (P886).
	assert_int(_layer.shells.count()).is_equal(2)  # The two shells are streaks.
	assert_int(_layer.drawn_shadows()).is_equal(2)


# --- the sim is untouched ---------------------------------------------------------------------


func test_a_match_with_the_layers_watching_has_the_state_hash_of_one_without() -> void:
	var watched: MatchRunner = auto_free(MatchRunner.new())
	watched.scenario = _duel(&"artillery")
	watched.start()
	var layer: ProjectileLayer = auto_free(ProjectileLayer.new())
	layer.runner = watched
	layer.reveal_enemies = true
	add_child(layer)
	var bare: MatchRunner = auto_free(MatchRunner.new())
	bare.scenario = _duel(&"artillery")
	bare.start()
	var shots: int = 0
	for _tick: int in 90:
		watched.run_ticks(1)
		bare.run_ticks(1)
		layer._process(0.016)
		shots += layer.active_count()
		assert_int(watched.world.state_hash()).is_equal(bare.world.state_hash())
	assert_int(shots).is_greater(0)  # The arcs really were planned while it ran.
	assert_int(watched.world.state_hash()).is_not_equal(0)


## `slot` holds a new projectile `id` of `weapon` launched at `from` for `aim`, `ticks` to fly: the
## launch tick, in which the sim writes the slot with its whole flight.
func _launch(slot: int, id: int, weapon: int, from: Vector2i, aim: Vector2i, ticks: int) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.proj_id[slot] = id
	snap.prev_proj_id[slot] = 0
	snap.proj_owner[slot] = 1
	snap.proj_weapon[slot] = weapon
	snap.proj_x[slot] = from.x
	snap.proj_y[slot] = from.y
	snap.prev_proj_x[slot] = from.x
	snap.prev_proj_y[slot] = from.y
	snap.proj_aim_x[slot] = aim.x
	snap.proj_aim_y[slot] = aim.y
	snap.proj_ticks[slot] = ticks
	_runner._micro_ticks = 0
	_layer._process(0.0)


## The tick that leaves the slot with `total - flown` ticks to fly, `alpha` into the frame: the
## shell moved a straight `flown / total` of the way from `from` to `aim`, and was a step behind.
func _fly(
	slot: int,
	id: int,
	weapon: int,
	from: Vector2i,
	aim: Vector2i,
	total: int,
	flown: int,
	alpha: float
) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var before: Vector2i = _at(from, aim, total, flown - 1)
	var after: Vector2i = _at(from, aim, total, flown)
	snap.proj_id[slot] = id
	snap.prev_proj_id[slot] = id
	snap.proj_weapon[slot] = weapon
	snap.prev_proj_x[slot] = before.x
	snap.prev_proj_y[slot] = before.y
	snap.proj_x[slot] = after.x
	snap.proj_y[slot] = after.y
	snap.proj_aim_x[slot] = aim.x
	snap.proj_aim_y[slot] = aim.y
	snap.proj_ticks[slot] = total - flown
	_runner._micro_ticks = roundi(alpha * MatchRunner.MICRO_TICKS_PER_TICK)
	_layer._process(0.0)


## The point `flown` of `total` steps of the way from `from` to `aim`.
func _at(from: Vector2i, aim: Vector2i, total: int, flown: int) -> Vector2i:
	return from + (aim - from) * flown / total


## The screen angle that frame `frame` was baked for: its grid heading, projected.
func _turn_of(frame: int) -> float:
	var grid: float = deg_to_rad(float(frame - 6) * 22.5)
	return IsoProjection.screen_angle(cos(grid), sin(grid))


## One unit of `unit` for each side, five tiles apart: the artillery's shell flies at the other.
func _duel(unit: StringName) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	var spawns: Array[SpawnDef] = []
	for side: int in 2:
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = side + 1
		spawn.unit = load("res://data/units/%s.tres" % (unit if side == 0 else &"light_tank"))
		spawn.count = 1
		spawn.origin_tile = Vector2i(10, 10 + 5 * side)
		spawns.append(spawn)
	scenario.spawns = spawns
	return scenario
