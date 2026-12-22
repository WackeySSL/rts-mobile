extends "res://tests/view/support/damage_fx_suite.gd"
## The particles of damaged buildings (plan P148, ADR 0029 section 6; P754): the burning points
## that `LifeClock.pick` names, what each stage and each type of point emits (SKADET only smokes,
## but a gas point also burns a jet (B26); KRITISK falls back to the damage points on a sheet with
## no `burn2`), who emits
## (a site, a hidden enemy, a source out of view do not; a blackout does not stop it), the ring.
## Fixture: support/damage_fx_suite.gd (Barracks 1 to 4 on a crafted sheet). The kinds of puff in
## the ring and its draw order are in test_damage_fx_kinds.gd.

const Anchor: GDScript = preload("res://tests/view/support/coded_anchor.gd")
const IDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8]
const SPAWNS: Array = [
	[1, 4, 4], [1, 12, 4], [1, 20, 4], [1, 4, 12], [1, 12, 12], [1, 20, 12], [1, 4, 20], [1, 12, 20]
]
## The point (an emitter index, 1 to 4) that burns first for ids 1 to 8, pinned: the same on every
## device and run (`1 + LifeClock.pick(id, 0x70000000, 4)`). Between them they burn the `damage`
## point (id 8), both gas points and the spark.
const PINNED: Array[int] = [2, 4, 3, 4, 3, 2, 4, 1]
const SECOND: float = 15.0
const ALPHAS: Array[float] = [0.0, 0.5, 0.9, 0.99, 1.0]
const FLAMES: Array[String] = ["fire", "fire_big", "jet"]
const GLOWS: Array[String] = ["glow_weak", "glow_strong", "glow_jet"]


func before_test() -> void:
	_open(SPAWNS)


func test_the_burning_point_is_the_pick_of_the_id_and_three_buildings_burn_the_pinned_points(
) -> void:
	for index: int in IDS.size():
		var id: int = IDS[index]
		assert_int(_first_point(id)).override_failure_message("id %d" % id).is_equal(PINNED[index])
	for point: int in [1, 2, 3, 4]:  # Between them the eight burn every point.
		assert_bool(PINNED.has(point)).is_true()


func test_at_skadet_one_point_only_smokes_whatever_its_type() -> void:
	# P754 (Michael, 2026-11-29): SKADET is grey smoke only, no fire, glow or sparks; B26 (Michael,
	# 2026-12-01): a gas point also burns its jet and the weak glow of it.
	var gas: Array = ["glow_jet", "jet", "smoke"]
	var want: Dictionary = {1: ["smoke"], 2: gas, 3: gas, 4: ["smoke"]}
	for id: int in IDS:
		_air.damage().clear()
		_only(id)
		_hp(id, 60)
		_only(id)
		_run(START, START + 45)
		var burning: int = _first_point(id)
		(
			assert_array(_styles_at(_spot(id, burning)))
			. override_failure_message("id %d point %d" % [id, burning])
			. is_equal(want[burning])
		)
		assert_int(_air.damage().ring.count()).is_greater(0)
		for puff: Array in _puffs():  # Nothing from any other point.
			assert_vector(puff[1]).is_equal(_spot(id, burning))


func test_at_kritisk_up_to_three_points_burn_from_the_first_with_soot_a_big_fire_and_sparks(
) -> void:
	for id: int in IDS:
		_air.damage().clear()
		_only(id)
		_hp(id, 20)
		_only(id)
		_run(START, START + 60)
		var first: int = _first_point(id)
		for step: int in 4:
			var index: int = 1 + (first - 1 + step) % 4
			var burns: bool = step < 3
			var kind: String = POINT_NAMES[index]
			var styles: Array = _styles_at(_spot(id, index))
			(
				assert_bool(styles.has("soot"))
				. override_failure_message("%d/%d" % [id, index])
				. is_equal(burns)
			)
			(
				assert_bool(styles.has("spark"))
				. override_failure_message("%d/%d" % [id, index])
				. is_equal(burns)
			)
			assert_bool(styles.has("fire_big")).is_equal(burns and kind != "dmg_spark")
			assert_bool(styles.has("glow_strong")).is_equal(burns and kind != "dmg_spark")
			(
				assert_bool(styles.has("jet"))
				. override_failure_message("a jet only at SKADET")
				. is_false()
			)
			assert_bool(styles.has("smoke")).is_false()


func test_skadet_spawns_no_flame_spark_or_strong_glow_and_a_jet_only_at_a_gas_point() -> void:
	for id: int in IDS:
		_air.damage().clear()
		_only(id)
		_hp(id, 60)
		_only(id)
		_run(START, START + 60)
		var burning: int = _first_point(id)
		for puff: Array in _puffs():
			var style: int = puff[0]
			var gas: bool = burning == 2 or burning == 3
			var allowed: Array[int] = [DamageFx.Style.SMOKE]
			if gas:
				allowed.append_array([DamageFx.Style.JET, DamageFx.Style.GLOW_JET])
			assert_array(allowed).override_failure_message("id %d" % id).contains([style])


func test_an_intact_building_a_site_and_a_hidden_enemy_emit_nothing() -> void:
	_hp(1, 100)
	_run(START, START + 45)
	assert_int(_air.damage().ring.count()).is_equal(0)
	_hp(1, 20)  # A site never burns, whatever its hp.
	_runner.snapshot.build_left[_runner.snapshot.index_of(1)] = 500
	_only(2)
	_runner.snapshot.build_left[_runner.snapshot.index_of(2)] = 500
	_only(3)
	_runner.snapshot.build_left[_runner.snapshot.index_of(3)] = 500
	_runner.snapshot.build_left[_runner.snapshot.index_of(4)] = 500
	_run(START, START + 45)
	assert_int(_air.damage().ring.count()).is_equal(0)
	# An enemy building the player does not see.
	_open([[1, 4, 4], [2, 12, 4]], [QUIET, 0, 0, 0, 0], false)
	_camera.position = _centre(2)
	Buildings.see(_runner.snapshot, 1, [])
	_hp(2, 20)
	_run(START, START + 45)
	assert_int(_air.damage().ring.count()).is_equal(0)
	var tiles: Array[Vector2i] = []
	for y: int in 32:
		for x: int in 32:
			tiles.append(Vector2i(x, y))
	Buildings.see(_runner.snapshot, 1, tiles)
	_run(START + 45, START + 90)
	assert_int(_air.damage().ring.count()).is_greater(0)


func test_a_source_outside_the_view_grown_by_a_tile_emits_nothing_and_a_blackout_does_not_stop_it(
) -> void:
	_only(1)
	_hp(1, 20)
	_only(1)
	var spot: Vector2 = _spot(1, _first_point(1))
	var margin: float = BuildingLayer.ANIM_MARGIN_PX
	_camera.position.x += spot.x + margin * 1.5 - _camera.visible_world_rect().position.x
	assert_bool(_camera.visible_world_rect().grow(margin).has_point(spot)).is_false()
	_run(START, START + 45)
	assert_int(_air.damage().ring.count()).is_equal(0)
	_camera.position = _centre(1)
	_runner.snapshot.offline_until[_runner.snapshot.index_of(1)] = START + 1000  # A blackout.
	_run(START, START + 45)
	assert_int(_air.damage().ring.count()).is_greater(0)


func test_the_ring_never_holds_more_than_80_and_a_new_puff_overwrites_the_oldest() -> void:
	for id: int in IDS:
		_hp(id, 10)
	_camera.position = (_centre(1) + _centre(5)) * 0.5
	_life.damage_slots = 80
	_run(START, START + 150)
	var ring: FxRing = _air.damage().ring
	assert_int(ring.count()).is_equal(80)
	var second: float = ring.puff_born(1)
	var newest: float = ring.puff_born(79)
	var born: float = LifeClock.tick_ms(START + 150)
	ring.add(DamageFx.Style.SMOKE, Vector2(7.0, 7.0), born, 0)
	assert_int(ring.count()).is_equal(80)  # Full: one in, the oldest out.
	assert_float(ring.puff_born(0)).is_equal(second)
	assert_float(ring.puff_born(78)).is_equal(newest)
	assert_float(ring.puff_born(79)).is_equal(born)
	assert_vector(ring.puff_at(79)).is_equal(Vector2(7.0, 7.0))
	_frame(START + 149, 0.5)
	assert_int(ring.quad_count()).is_less_equal(80)


## How many puffs at `spot` are of the styles `names` (keys of `S`).
func _at(spot: Vector2, names: Array[String]) -> int:
	var found: int = 0
	for puff: Array in _puffs():
		if (puff[1] as Vector2).distance_to(spot) < 1.0:
			for name: String in names:
				found += 1 if puff[0] == S[name] else 0
	return found


## The index (0 to 2) of the burning point of building `id` that quad box `rect` is nearest to.
func _nearest(rect: Rect2, id: int) -> int:
	var at: Vector2 = Vector2(rect.get_center().x, rect.end.y)
	var best: int = 0
	for index: int in 3:
		if _spot(id, 1 + index).distance_to(at) < _spot(id, 1 + best).distance_to(at):
			best = index
	return best


## The alpha of the glow quads whose centre lies within 25 px of `spot`.
func _glow_at(spot: Vector2) -> float:
	var ring: FxRing = _air.damage().ring
	var sum: float = 0.0
	for q: int in ring.quad_count():
		if ring.quad_kind(q) == DamageFx.K_GLOW:
			if ring.quad_rect(q).get_center().distance_to(spot) < 25.0:
				sum += ring.quad_alpha(q)
	return sum


## Changes building `id`'s hp in the running match without emptying the ring.
func _live_hp(id: int, percent: int) -> void:
	Dmg.set_hp(_runner, id, percent)
	_runner.run_ticks(1)
	_only(id)


func test_each_burning_point_holds_exactly_one_glow_and_a_kritisk_building_three() -> void:
	# Building 8 burns its `damage` point and both gas points; nothing else holds a glow.
	_only(8)
	_hp(8, 10)
	_only(8)
	_camera.position = _centre(8)
	var burning: Array[int] = [1, 2, 3]
	var ring: FxRing = _air.damage().ring
	for tick: int in range(START, START + 90):
		Rig.deliver(_runner, PackedInt32Array(), tick)
		for index: int in [1, 2, 3, 4]:
			var spot: Vector2 = _spot(8, index)
			var glows: int = _at(spot, GLOWS)
			var note: String = "tick %d point %d" % [tick, index]
			if not burning.has(index):
				assert_int(glows).override_failure_message(note).is_equal(0)
				continue
			assert_int(glows).override_failure_message(note).is_less_equal(1)
			if _at(spot, FLAMES) > 0:  # A fire is never without its glow.
				assert_int(glows).override_failure_message(note).is_equal(1)
		if tick < START + 8:  # Each point starts on its own tick of the first 8.
			continue
		for alpha: float in ALPHAS:
			_frame(tick, alpha)
			var sum: float = 0.0
			var quads: int = 0
			var brightest: Array[float] = [0.0, 0.0, 0.0]
			for q: int in ring.quad_count():
				if ring.quad_kind(q) == DamageFx.K_GLOW:
					sum += ring.quad_alpha(q)
					quads += 1
				elif ring.quad_kind(q) == DamageFx.K_FIRE:
					var near: int = _nearest(ring.quad_rect(q), 8)
					brightest[near] = maxf(brightest[near], ring.quad_alpha(q))
			var note: String = "tick %d alpha %s" % [tick, alpha]
			assert_int(quads).override_failure_message(note).is_equal(3)
			assert_float(sum).override_failure_message(note).is_equal_approx(
				3.0 * _life.glow_strong_alpha, 0.01
			)
			for light: float in brightest:  # A flame holds its full alpha for a whole cycle.
				assert_float(light).override_failure_message(note).is_equal_approx(
					_life.emit_alpha, 0.001
				)


func test_a_fire_a_jet_and_their_glow_start_together_at_both_stages() -> void:
	for percent: int in [60, 10]:
		for id: int in IDS:
			_air.damage().clear()
			_only(id)
			_hp(id, percent)
			_only(id)
			_camera.position = _centre(id)
			var first_flame: int = -1
			var first_glow: int = -1
			for tick: int in range(START, START + 40):
				Rig.deliver(_runner, PackedInt32Array(), tick)
				for index: int in [1, 2, 3, 4]:
					var spot: Vector2 = _spot(id, index)
					var note: String = "id %d point %d tick %d" % [id, index, tick]
					if _at(spot, FLAMES) > 0:
						assert_int(_at(spot, GLOWS)).override_failure_message(note).is_equal(1)
				var flames: int = 0
				var glows: int = 0
				for index: int in [1, 2, 3, 4]:
					flames += _at(_spot(id, index), FLAMES)
					glows += _at(_spot(id, index), GLOWS)
				for index: int in [1, 2, 3, 4]:  # And the reverse: a glow has a flame.
					var lit: Vector2 = _spot(id, index)
					if _at(lit, GLOWS) > 0:
						assert_int(_at(lit, FLAMES)).is_greater(0)
				first_flame = tick if flames > 0 and first_flame < 0 else first_flame
				first_glow = tick if glows > 0 and first_glow < 0 else first_glow
			assert_int(first_glow).override_failure_message("id %d" % id).is_equal(first_flame)


func test_when_burning_stops_no_glow_outlives_its_flame() -> void:
	_only(8)
	_hp(8, 10)
	_only(8)
	_camera.position = _centre(8)
	_run(START, START + 40)
	_live_hp(8, 100)
	var glow_left: bool = false
	for tick: int in range(START + 40, START + 100):
		Rig.deliver(_runner, PackedInt32Array(), tick)
		for index: int in [1, 2, 3]:
			var spot: Vector2 = _spot(8, index)
			var glows: int = _at(spot, GLOWS)
			glow_left = glow_left or glows > 0
			if glows > 0:
				assert_int(_at(spot, FLAMES)).override_failure_message("tick %d" % tick).is_greater(
					0
				)
	assert_bool(glow_left).is_true()  # They were burning when it stopped.
	assert_int(_air.damage().ring.count()).is_equal(0)


func test_a_gas_point_from_skadet_to_kritisk_goes_from_no_glow_to_one_strong_glow() -> void:
	# Building 1 picks the gas point 2 first: smoke, a jet and its weak glow at SKADET (B26), then a
	# fire with a strong glow at KRITISK, and never two glows at once.
	_only(1)
	_hp(1, 60)
	_only(1)
	var spot: Vector2 = _spot(1, 2)
	_run(START, START + 40)
	assert_int(_at(spot, ["glow_jet"])).is_less_equal(1)
	assert_int(_at(spot, ["glow_strong", "glow_weak"])).is_equal(0)
	_live_hp(1, 10)
	var strong: bool = false
	for tick: int in range(START + 40, START + 120):
		Rig.deliver(_runner, PackedInt32Array(), tick)
		assert_int(_at(spot, GLOWS)).override_failure_message("tick %d" % tick).is_less_equal(1)
		strong = strong or _at(spot, ["glow_strong"]) > 0
	assert_bool(strong).is_true()
	assert_int(_at(spot, ["glow_jet", "glow_weak"])).is_equal(0)


func test_no_burning_building_has_more_than_15_live_smoke_puffs_with_the_default_numbers() -> void:
	_only(1)
	_hp(1, 10)
	_only(1)
	var most: int = 0
	for tick: int in range(START, START + 150):
		Rig.deliver(_runner, PackedInt32Array(), tick)
		_frame(tick, 0.9)
		var live: int = 0
		var ring: FxRing = _air.damage().ring
		for index: int in ring.quad_count():
			var kind: int = ring.quad_kind(index)
			live += 1 if kind == DamageFx.K_SMOKE or kind == DamageFx.K_SOOT else 0
		most = maxi(most, live)
	assert_int(most).is_greater(0)
	assert_int(most).is_less_equal(15)


func test_a_new_match_and_the_same_run_twice() -> void:
	_only(2)
	_hp(2, 20)
	_only(2)
	_run(START, START + 60)
	var first: Array = _puffs()
	assert_int(first.size()).is_greater(0)
	_air.damage().clear()
	_run(START, START + 60)
	assert_array(_puffs()).is_equal(first)  # Same ticks, same puffs.
	_runner.snapshot.match_serial += 1  # Another match.
	_frame(START + 59, 0.0)
	assert_int(_air.damage().ring.count()).is_equal(0)
	assert_int(_air.slot_count()).is_equal(0)


func test_a_sheet_without_burn_points_burns_a_big_fire_at_kritisk_and_none_at_skadet() -> void:
	# Building 8 picks its `damage` point first. The crafted sheet has no `burn2` point, so KRITISK
	# falls back to the damage points: a big fire (`damage_fire_scale`) and a strong glow. SKADET has
	# no fire and no glow (P754). At the tick of the newest fire's birth that puff is the widest.
	_camera.position = _centre(8)
	var weak: Array = _peak_fire(8, 60)
	var strong: Array = _peak_fire(8, 10)
	assert_float(weak[0]).is_equal(0.0)
	assert_float(weak[1]).is_equal(0.0)
	assert_float(strong[0]).is_equal_approx(
		float(LifeRegions.region(&"fire").size.x) * _life.emit_flame_from * _life.damage_fire_scale,
		0.01
	)
	assert_float(strong[1]).is_equal_approx(_life.glow_strong_alpha, 0.0001)


func test_the_pinned_ids_1_2_3_at_kritisk_keep_every_soot_puff_and_four_lose_the_oldest() -> void:
	var three: Array[int] = [1, 2, 3]
	var kept: Array = _soot_log(three, 60)
	var room: Array = _soot_log(three, 2000)  # With room for all.
	for tick: int in kept.size():
		assert_array(kept[tick][0]).override_failure_message("tick %d" % tick).is_equal(
			room[tick][0]
		)
	var four: Array[int] = [1, 2, 3, 4]
	var all: Array = _soot_log(four, 2000)
	var some: Array = _soot_log(four, 60)
	var lost: int = 0
	for tick: int in all.size():
		for key: Array in all[tick][0]:
			if not (some[tick][0] as Array).has(key):
				lost += 1
				# Only what is older than everything the full ring still holds goes.
				assert_float(key[0]).is_less_equal(some[tick][1])
	assert_int(lost).is_greater(0)


## The widest fire quad, the strongest glow quad's alpha and its width, at the tick of the newest
## fire's birth, for building `id` at `percent` of its hp.
func _peak_fire(id: int, percent: int) -> Array:
	_only(id)
	_hp(id, percent)
	_only(id)
	_run(START, START + 60)
	var newest: float = 0.0
	for puff: Array in _puffs():
		if puff[0] == DamageFx.Style.FIRE or puff[0] == DamageFx.Style.FIRE_BIG:
			newest = maxf(newest, puff[2])
	_frame(roundi(newest / TICK_MS), 0.0)
	var ring: FxRing = _air.damage().ring
	var width: float = 0.0
	var alpha: float = 0.0
	var glow_width: float = 0.0
	for index: int in ring.quad_count():
		var rect: Rect2 = ring.quad_rect(index)
		if ring.quad_kind(index) == DamageFx.K_FIRE:
			width = maxf(width, rect.size.x)
		if ring.quad_kind(index) == DamageFx.K_GLOW and ring.quad_alpha(index) > alpha:
			alpha = ring.quad_alpha(index)
			glow_width = rect.size.x
	return [width, alpha, glow_width]


## For each tick of a run, [the live soot puffs as [born ms, spot], the born ms of the oldest puff
## of the ring] with a ring of `slots`, the buildings `ids` at KRITISK and the others intact.
func _soot_log(ids: Array[int], slots: int) -> Array:
	_life.damage_slots = slots
	_air._life_read = null  # The numbers are read once a match (row 274): read them again.
	for id: int in IDS:
		_hp(id, 10 if ids.has(id) else 100)
	_camera.position = (_centre(1) + _centre(5)) * 0.5
	var log: Array = []
	for tick: int in range(START, START + 120):
		Rig.deliver(_runner, PackedInt32Array(), tick)
		var ring: FxRing = _air.damage().ring
		var live: Array = []
		var oldest: float = INF
		for index: int in ring.count():
			oldest = minf(oldest, ring.puff_born(index))
			var age: float = LifeClock.tick_ms(tick) - ring.puff_born(index)
			if (
				ring.puff_style(index) == DamageFx.Style.SOOT
				and age < float(_life.damage_life_ms[&"soot"])
			):
				live.append([ring.puff_born(index), ring.puff_at(index)])
		log.append([live, oldest])
	return log


func test_every_fire_jet_and_glow_of_a_kritisk_building_is_born_on_its_point() -> void:
	# P771: the shader's flames stand with their base on the damage point (within a pixel), the
	# glow's middle on it, whichever of the three points burns.
	_only(8)
	_hp(8, 10)
	_only(8)
	_camera.position = _centre(8)
	_run(START, START + 60)
	var ring: FxRing = _air.damage().ring
	var seen: Array[int] = Anchor.anchored(ring, Anchor.DAMAGE_KIND)
	assert_int(seen[0]).is_greater(3)
	assert_int(seen[1]).is_equal(seen[0])
	# The coded kinds are the shader's, in the modes the plan names.
	assert_int(ring.coded_mode(DamageFx.K_FIRE)).is_equal(FxShade.Mode.FLAME)
	assert_int(ring.coded_mode(DamageFx.K_JET)).is_equal(FxShade.Mode.JET)
	assert_int(ring.coded_mode(DamageFx.K_GLOW)).is_equal(FxShade.Mode.GLOW)
	for kind: int in [DamageFx.K_SMOKE, DamageFx.K_SOOT, DamageFx.K_SPARK, DamageFx.K_EMBER]:
		assert_int(ring.coded_mode(kind)).is_equal(0)
	assert_int(ring.coded_mode(DamageFx.K_EXHAUST)).is_equal(0)
