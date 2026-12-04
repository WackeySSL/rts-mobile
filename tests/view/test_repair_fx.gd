# gdlint: ignore=max-public-methods
extends "res://tests/view/support/damage_fx_suite.gd"
## What a REPAIRED record draws (plan P281, `RepairFx` in `AirFx`): the Weld Shed's flashes and
## sparks, the Drone Dock's drone out, hovering and back, a medic's glow, seen-only, the quotas that
## keep a mass repair out of the combat rings, match time only and reduced effects.
## Fixture: damage_fx_suite.gd with the four repairers on a 32 x 32 map: Weld Shed 1 at tile (4, 4),
## Drone Dock 2 at (12, 4), Patchers 3 at (4, 12) and Menders 4 at (12, 12), all of player 1.

const Effects: GDScript = preload("res://tests/view/support/effects_rig.gd")
const SHED: int = 1
const DOCK: int = 2
const PATCHERS: int = 3
const MENDERS: int = 4
const UNIT_ID: int = 77  ## The repaired unit: the view never looks it up.
const TARGET: Vector2i = Vector2i(9500, 9500)  ## Its tile (9, 9), milli-tiles.
const TARGET_TILE: Vector2i = Vector2i(9, 9)
const SHELL: int = 0
const SPAWNS: Array = [
	[1, 4, 4, "fossil_weld_shed"],
	[1, 12, 4, "renew_drone_dock"],
	[1, 4, 12, "fossil_patchers"],
	[1, 12, 12, "renew_menders"],
]


func before_test() -> void:
	_open(SPAWNS, [], true)
	var snap: MatchSnapshot = _runner.snapshot
	snap.weapon_ids.clear()
	snap.weapon_ids.append(&"tank_cannon")
	snap.weapon_projectile_speed = PackedInt32Array([20000])
	_camera.position = IsoProjection.ground_to_px(TARGET.x, TARGET.y)
	_air.reveal_enemies = false
	Buildings.see(snap, 1, _tiles())


## A REPAIRED record of `repairer` on the unit `target` at `at`.
func _repaired(repairer: int, at: Vector2i = TARGET, target: int = UNIT_ID) -> PackedInt32Array:
	return PackedInt32Array([World.Event.REPAIRED, repairer, at.x, at.y, target, 1, 30, 0])


## Delivers the records of tick `tick`.
func _deliver(events: PackedInt32Array, tick: int = START) -> void:
	Rig.deliver(_runner, events, tick)


## Every tile of the map: all of it is seen.
func _tiles() -> Array:
	var found: Array = []
	var fog: FogGrid = _runner.snapshot.fog
	for cell: int in fog.cells:
		found.append(Vector2i(cell % fog.cols, cell / fog.cols))
	return found


func _repair() -> RepairFx:
	return _air.repairs()


## Weld puffs of the styles in `first` to `last` (a `RepairFx.WeldStyle` range).
func _styles(first: int, last: int) -> int:
	var found: int = 0
	for slot: int in _repair().weld.count():
		var style: int = _repair().weld.puff_style(slot)
		found += 1 if style >= first and style <= last else 0
	return found


func _flashes() -> int:  ## Halos.
	return _styles(RepairFx.WeldStyle.HALO, RepairFx.WeldStyle.HALO_DIM)


func _cores() -> int:
	return _styles(RepairFx.WeldStyle.CORE, RepairFx.WeldStyle.CORE_DIM)


func _sparks() -> int:
	return _styles(RepairFx.WeldStyle.SPARK, 99)


func _dock_px() -> Vector2:
	var at: Vector2i = Rig.position_of(_runner, DOCK)
	return IsoProjection.ground_to_px(at.x, at.y)


func _target_px() -> Vector2:
	return IsoProjection.ground_to_px(TARGET.x, TARGET.y)


func test_the_numbers_are_the_data_file() -> void:
	assert_int(DATA.repair_weld_slots).is_equal(64)
	assert_int(DATA.repair_glow_slots).is_equal(32)
	assert_int(DATA.repair_drone_slots).is_equal(8)
	assert_dict(DATA.repair_looks).is_equal(
		{
			&"fossil_weld_shed": &"weld",
			&"renew_drone_dock": &"drone",
			&"fossil_patchers": &"glow",
			&"renew_menders": &"glow"
		}
	)
	assert_int(DATA.repair_spark_fly_px.size()).is_between(1, RepairFx.MAX_DIRECTIONS)
	assert_int(DATA.glow_tints.size()).is_equal(3)
	assert_int(DATA.repair_drone_hold_ms).is_greater_equal(DATA.repair_drone_out_ms)


func test_a_weld_shed_record_is_a_burst_of_flashes_and_sparks_at_the_unit() -> void:
	_deliver(_repaired(SHED))
	var weld: FxRing = _repair().weld
	assert_int(_flashes()).is_equal(DATA.repair_weld_flashes)
	assert_int(_cores()).is_equal(DATA.repair_weld_flashes)  # A core in each halo.
	assert_int(_sparks()).is_between(DATA.repair_spark_count.x, DATA.repair_spark_count.y)
	var born: float = LifeClock.tick_ms(START)
	for slot: int in weld.count():
		var spot: Vector2 = weld.puff_at(slot)
		var lifted: Vector2 = _target_px() - Vector2(0.0, DATA.repair_lift_px)
		assert_float(absf(spot.x - lifted.x)).is_less_equal(DATA.repair_weld_jitter_px + 0.01)
		assert_float(absf(spot.y - lifted.y)).is_less_equal(DATA.repair_weld_jitter_px + 0.01)
		var after: float = weld.puff_born(slot) - born
		assert_float(after).is_between(0.0, float(DATA.repair_weld_ms))
	# The flashes are born one after the other over the burst.
	var starts: Array[float] = []
	for slot: int in weld.count():
		if weld.puff_style(slot) <= RepairFx.WeldStyle.HALO_DIM:
			starts.append(weld.puff_born(slot) - born)
	assert_array(starts).is_equal([0.0, 150.0, 300.0, 450.0])  # 600 ms over four flashes.


func test_the_light_is_the_shaders_additive_glow_and_the_sparks_are_turned_jets() -> void:
	_deliver(_repaired(SHED))
	_frame(START + 5, 0.0)  # 333 ms in: flashes and sparks are up.
	var weld: FxRing = _repair().weld
	assert_int(weld.coded_mode(RepairFx.K_HALO)).is_equal(FxShade.Mode.GLOW)
	assert_int(weld.coded_mode(RepairFx.K_CORE)).is_equal(FxShade.Mode.GLOW_TINT)
	assert_int(weld.coded_mode(RepairFx.K_SPARK)).is_equal(FxShade.Mode.JET)
	assert_int(weld.quad_count()).is_greater(0)
	await await_idle_frame()  # The item paints the shader's quads in its own draw.
	await await_idle_frame()
	assert_int(weld.drawn_coded()).is_greater(0)
	assert_int(weld.drawn(FxRing.FLAME)).is_equal(0)  # No mixed-blend sprite is left.
	# Each streak points along its move (east, up from the data), the flashes are not turned.
	var headings: Array[float] = []
	for fly: Vector2 in DATA.repair_spark_fly_px:
		headings.append(fly.angle())
	var turned: int = 0
	for index: int in weld.quad_count():
		if weld.quad_kind(index) == RepairFx.K_SPARK:
			turned += 1
			assert_array(headings).contains([weld.quad_angle(index)])
		else:
			assert_bool(is_nan(weld.quad_angle(index))).is_true()
	assert_int(turned).is_greater(0)


func test_the_flash_light_flickers_on_match_time_alone() -> void:
	_deliver(_repaired(SHED))
	var alphas: Array[float] = []
	for step: int in 10:
		_frame(START + step, 0.5)  # Mid-tick, every 66.7 ms of match time.
		var sum: float = 0.0
		for index: int in _repair().weld.quad_count():
			if _repair().weld.quad_kind(index) == RepairFx.K_HALO:
				sum += _repair().weld.quad_alpha(index)
		alphas.append(sum)
	assert_float(alphas.max()).is_greater(alphas.min())  # It changes ...
	assert_float(alphas.min()).is_equal(0.0)  # ... and goes out between the burst's end and the next.
	_frame(START + 3, 0.5)
	var again: int = _repair().weld.quad_count()
	var first: float = _repair().weld.quad_alpha(0)
	_frame(START + 3, 0.5)  # The same match time gives the same plan, however long it took.
	assert_int(_repair().weld.quad_count()).is_equal(again)
	assert_float(_repair().weld.quad_alpha(0)).is_equal(first)
	_frame(START + 3, 0.75)
	assert_float(_repair().weld.quad_alpha(0)).is_not_equal(first)


func test_a_medic_record_is_one_soft_glow_in_the_types_tint() -> void:
	_deliver(_repaired(PATCHERS))
	_deliver(_repaired(MENDERS), START + 1)
	var heal: FxRing = _repair().heal
	assert_int(heal.count()).is_equal(2)
	assert_int(heal.coded_mode(0)).is_equal(FxShade.Mode.GLOW_TINT)
	_frame(START + 1, 0.5)
	assert_int(heal.quad_count()).is_equal(2)
	assert_int(heal.quad_seed(0) & 255).is_equal(0)  # Patchers: the warm end.
	assert_int(heal.quad_seed(1) & 255).is_equal(128)  # Menders: the middle stop, mint.
	var spot: Vector2 = heal.puff_at(0)
	assert_vector(spot).is_equal(_target_px() - Vector2(0.0, DATA.repair_lift_px))
	assert_float(heal.quad_alpha(0)).is_between(0.0, DATA.repair_glow_alpha)
	assert_int(_repair().weld.count()).is_equal(0)  # No sparks and no symbol: only the glow.


func test_the_tint_the_shader_blends_is_mint_for_the_menders_and_warm_for_the_patchers() -> void:
	var warm: Color = FxShade.shade_local(
		FxShade.encode(FxShade.Mode.GLOW_TINT, 0.0, 0, 1.0), Color.WHITE, Vector2(0.5, 0.5), 0.0
	)
	var mint: Color = FxShade.shade_local(
		FxShade.encode(FxShade.Mode.GLOW_TINT, 0.0, 128, 1.0), Color.WHITE, Vector2(0.5, 0.5), 0.0
	)
	var cold: Color = FxShade.shade_local(
		FxShade.encode(FxShade.Mode.GLOW_TINT, 0.0, 255, 1.0), Color.WHITE, Vector2(0.5, 0.5), 0.0
	)
	assert_float(cold.b).is_greater(cold.r)  # The weld's core: white-blue.
	assert_float(cold.r).is_greater(0.7)
	assert_float(warm.r).is_greater(warm.b)  # Gold: red above blue.
	assert_float(mint.g).is_greater(mint.r)  # Mint: green above red.
	assert_float(warm.a).is_equal(0.0)  # Added, not mixed.
	assert_float(mint.a).is_equal(0.0)
	var edge: Color = FxShade.shade_local(
		FxShade.encode(FxShade.Mode.GLOW_TINT, 0.0, 255, 1.0), Color.WHITE, Vector2(0.0, 0.0), 0.0
	)
	assert_float(edge.g).is_equal(0.0)  # Soft to nothing at the rim: no outline.


func test_a_look_with_fewer_tint_stops_falls_back_to_the_shaders_defaults() -> void:
	var short: LifeSettings = (load("res://data/life_settings.tres") as LifeSettings).duplicate()
	short.glow_tints = PackedColorArray([Color(1.0, 0.0, 0.0)])  # One stop only.
	var code: Color = FxShade.encode(FxShade.Mode.GLOW_TINT, 0.0, 255, 1.0)
	var cold: Color = FxShade.shade_local(code, Color.WHITE, Vector2(0.5, 0.5), 0.0, short)
	var want: Vector3 = FxShade.TINT_DEFAULTS[2]  # Stop 2 is missing: the shader's default.
	assert_float(cold.r).is_equal_approx(want.x, 0.001)
	assert_float(cold.b).is_equal_approx(want.z, 0.001)
	var warm: Color = FxShade.shade_local(
		FxShade.encode(FxShade.Mode.GLOW_TINT, 0.0, 0, 1.0),
		Color.WHITE,
		Vector2(0.5, 0.5),
		0.0,
		short
	)
	assert_float(warm.g).is_equal(0.0)  # Stop 0 is the look's own red.
	short.glow_tints = PackedColorArray()
	FxShade.shade_local(code, Color.WHITE, Vector2(0.5, 0.5), 0.0, short)  # No stops: no crash.


func test_the_drone_flies_out_hovers_while_records_come_and_flies_back() -> void:
	var life: LifeSettings = _life
	var tick_ms: float = LifeClock.tick_ms(START)
	_deliver(_repaired(DOCK))
	assert_int(_repair().drone_count()).is_equal(1)
	_frame(START, 0.0)  # Just left: over the dock, at the dock's height.
	assert_int(_repair().quad_count()).is_equal(1)
	assert_vector(_repair().quad_ground(0)).is_equal_approx(_dock_px(), Vector2(0.01, 0.01))
	var up: float = _repair().quad_ground(0).y - _repair().quad_body(0).y
	assert_float(up).is_equal_approx(life.repair_drone_dock_lift_px, 0.01)
	_frame(START + 4, 0.5)  # 300 ms: half way in time, half way on the ground (eased).
	var mid: Vector2 = _repair().quad_ground(0)
	assert_vector(mid).is_equal_approx(_dock_px().lerp(_target_px(), 0.5), Vector2(1.0, 1.0))
	_frame(START + 10, 0.0)  # Arrived and hovering.
	assert_vector(_repair().quad_ground(0)).is_equal_approx(_target_px(), Vector2(0.6, 0.6))
	# The next record, a second later, keeps it there; with none after it flies back.
	_deliver(_repaired(DOCK), START + 15)
	assert_int(_repair().drone_count()).is_equal(1)  # The same drone.
	_frame(START + 15 + 19, 0.0)  # 1267 ms after the last record: still hovering.
	assert_vector(_repair().quad_ground(0)).is_equal_approx(_target_px(), Vector2(0.6, 0.6))
	_frame(START + 15 + 24, 0.0)  # 1600 ms: on the way back.
	var back: Vector2 = _repair().quad_ground(0)
	assert_float(back.distance_to(_dock_px())).is_less(_target_px().distance_to(_dock_px()))
	assert_float(back.distance_to(_target_px())).is_greater(1.0)
	_frame(START + 15 + 40, 0.0)  # Home and gone.
	assert_int(_repair().quad_count()).is_equal(0)
	_run(START + 16, START + 15 + 41)
	assert_int(_repair().drone_count()).is_equal(0)  # Its slot is free again.
	assert_float(tick_ms).is_greater(0.0)


func test_a_record_on_the_way_back_turns_the_drone_round_where_it_is() -> void:
	_deliver(_repaired(DOCK))
	var half_back: int = START + 24  # It hovers until 1300 ms (tick 19.5) and is back at 1900 ms.
	_frame(half_back, 0.0)
	var before: Vector2 = _repair().quad_ground(0)
	assert_float(before.distance_to(_target_px())).is_greater(5.0)  # On the way.
	_deliver(_repaired(DOCK), half_back)
	assert_int(_repair().drone_count()).is_equal(1)
	_frame(half_back, 0.0)
	assert_vector(_repair().quad_ground(0)).is_equal_approx(before, Vector2(1.0, 1.0))  # No jump.
	_frame(half_back + 9, 0.0)
	assert_vector(_repair().quad_ground(0)).is_equal_approx(_target_px(), Vector2(0.6, 0.6))


func test_the_rotor_blur_cycles_two_frames_and_the_body_bobs_while_it_hovers() -> void:
	_deliver(_repaired(DOCK))
	var frames: Array[int] = []
	for step: int in 8:
		_frame(START + 12 + step, 0.0)
		frames.append(_repair().quad_frame(0))
	assert_array(frames).contains([0, 1])
	for frame: int in frames:
		assert_int(frame).is_between(0, 1)
	assert_int(RepairFx.rotor_frame(0.0, 60, 2, 0)).is_equal(0)
	assert_int(RepairFx.rotor_frame(60.0, 60, 2, 0)).is_equal(1)
	assert_int(RepairFx.rotor_frame(120.0, 60, 2, 0)).is_equal(0)
	var lifts: Array[float] = []
	for step: int in 6:
		_frame(START + 12 + step * 2, 0.0)
		lifts.append(_repair().quad_ground(0).y - _repair().quad_body(0).y)
	assert_float(lifts.max() - lifts.min()).is_greater(0.5)
	assert_float(lifts.max() - lifts.min()).is_less_equal(2.0 * DATA.repair_drone_bob_px + 0.01)


func test_the_drone_is_drawn_with_its_shadow_under_it() -> void:
	_deliver(_repaired(DOCK))
	_frame(START + 12, 0.0)
	await await_idle_frame()
	assert_int(_repair().drawn()).is_equal(2 * _repair().quad_count())  # A shadow and a body.


func test_an_unseen_unit_draws_nothing_and_the_next_record_in_sight_does() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	Buildings.see(snap, 1, [])  # Nothing is seen.
	for repairer: int in [SHED, PATCHERS, MENDERS, DOCK]:
		_deliver(_repaired(repairer), START)
	assert_int(_repair().weld.count()).is_equal(0)
	assert_int(_repair().heal.count()).is_equal(0)
	assert_int(_repair().drone_count()).is_equal(0)
	Buildings.see(snap, 1, _tiles())
	_deliver(_repaired(SHED), START + 1)
	_deliver(_repaired(MENDERS), START + 1)
	assert_int(_repair().weld.count()).is_greater(0)
	assert_int(_repair().heal.count()).is_equal(1)


func test_a_drone_shows_only_where_the_cell_under_it_is_seen() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var dock: Vector2i = Rig.position_of(_runner, DOCK)
	var dock_tile: Vector2i = Vector2i(dock.x / 1000, dock.y / 1000)
	Buildings.see(snap, 1, [dock_tile])  # The dock is seen, the unit's cell is not.
	_deliver(_repaired(DOCK))
	assert_int(_repair().drone_count()).is_equal(1)  # It leaves: its own dock is seen.
	_frame(START, 0.0)
	assert_int(_repair().quad_count()).is_equal(1)
	_frame(START + 12, 0.0)  # Over the unit's unseen cell.
	assert_int(_repair().quad_count()).is_equal(0)
	Buildings.see(snap, 1, [dock_tile, TARGET_TILE])  # The cell comes back in sight.
	_frame(START + 12, 0.0)
	assert_int(_repair().quad_count()).is_equal(1)
	_air.reveal_enemies = true  # Everything is shown.
	Buildings.see(snap, 1, [])
	_frame(START + 12, 0.0)
	assert_int(_repair().quad_count()).is_equal(1)


func test_an_unseen_enemy_dock_with_an_unseen_unit_starts_no_drone() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	Buildings.see(snap, 1, [])
	_deliver(_repaired(DOCK))
	assert_int(_repair().drone_count()).is_equal(0)


func test_a_flood_of_records_stays_inside_the_quotas_and_leaves_the_combat_rings_alone() -> void:
	var events: PackedInt32Array = Effects.impact(Rig.position_of(_runner, SHED), SHELL, 3, SHED)
	_deliver(events, START)
	var hits: int = _air.hits().ring.count()
	assert_int(hits).is_greater(0)
	_air.hits().ring.clear()
	var puffs: int = _air.puffs().ring.count()
	var flood: PackedInt32Array = events.duplicate()  # The same tick's combat, then the flood.
	for k: int in 120:
		for repairer: int in [SHED, PATCHERS, MENDERS, DOCK]:
			flood.append_array(_repaired(repairer, TARGET, 100 + k))
	_deliver(flood, START)
	assert_int(_repair().weld.count()).is_greater(0)
	assert_int(_repair().weld.count()).is_less_equal(DATA.repair_weld_slots)
	assert_int(_repair().heal.count()).is_equal(DATA.repair_glow_slots)
	assert_int(_repair().drone_count()).is_equal(DATA.repair_drone_slots)
	assert_int(_air.hits().ring.count()).is_equal(hits)  # No combat flash was pushed out.
	assert_int(_air.puffs().ring.count()).is_equal(puffs)
	assert_int(_air.damage().ring.count()).is_equal(0)
	assert_int(_air.slot_count()).is_equal(0)  # Nor the ambient ring.
	# Whole bursts only: the weld ring holds as many as fit, never half of one.
	var burst_max: int = 2 * DATA.repair_weld_flashes + DATA.repair_spark_count.y
	assert_int(_repair().weld.capacity() - _repair().weld.count()).is_less(burst_max)
	# Later records fill the slots the first ones free, and the ring never grows.
	_run(START + 1, START + 60)
	assert_int(_repair().weld.count()).is_equal(0)
	assert_int(_repair().weld.capacity()).is_equal(DATA.repair_weld_slots)


func test_a_combat_flash_is_not_evicted_by_a_flood_in_the_same_tick() -> void:
	var events: PackedInt32Array = Effects.impact(Rig.position_of(_runner, SHED), SHELL, 3, SHED)
	for k: int in 60:
		events.append_array(_repaired(SHED, TARGET, 100 + k))
	_deliver(events, START)
	assert_int(_air.hits().ring.count()).is_greater(0)
	assert_int(_air.hits().ring.puff_style(0)).is_equal(HitFx.Style.FLASH)


func test_reduced_keeps_the_cores_and_the_drone_and_drops_the_rest() -> void:
	_deliver(_repaired(SHED))
	_deliver(_repaired(MENDERS), START)
	assert_int(_flashes()).is_greater(0)
	assert_int(_repair().heal.count()).is_equal(1)
	_life.reduced = true
	_frame(START + 1, 0.0)  # The switch empties what reduced drops, once.
	_deliver(PackedInt32Array(), START + 1)
	assert_int(_flashes() + _sparks()).is_equal(0)
	assert_int(_cores()).is_greater(0)  # The cores that were alive stay.
	assert_int(_repair().heal.count()).is_equal(0)
	_deliver(_repaired(SHED), START + 2)
	_deliver(_repaired(MENDERS), START + 2)
	_deliver(_repaired(DOCK), START + 2)
	assert_int(_flashes() + _sparks()).is_equal(0)
	assert_int(_cores()).is_greater(DATA.repair_weld_flashes - 1)
	assert_int(_repair().heal.count()).is_equal(0)  # No glow and no mint flicker.
	assert_int(_repair().drone_count()).is_equal(1)
	_frame(START + 14, 0.0)
	assert_int(_repair().quad_count()).is_equal(1)
	assert_int(_repair().quad_frame(0)).is_equal(0)  # One frame, no bob.
	await await_idle_frame()
	assert_int(_repair().drawn()).is_equal(1)  # No shadow.


func test_a_working_drone_flickers_mint_on_the_unit_once_it_is_there() -> void:
	_deliver(_repaired(DOCK))
	var heal: FxRing = _repair().heal
	assert_int(heal.count()).is_equal(DATA.repair_work_flashes)
	var born: float = LifeClock.tick_ms(START)
	var arrive: float = born + float(DATA.repair_drone_out_ms)
	for slot: int in heal.count():
		assert_int(heal.puff_style(slot)).is_equal(RepairFx.HealStyle.WORK)
		assert_float(heal.puff_born(slot)).is_greater_equal(arrive)  # Not before it is over the unit.
	_frame(START + 11, 0.0)
	assert_int(heal.quad_count()).is_greater(0)
	assert_int(heal.quad_seed(0) & 255).is_equal(RepairFx.WORK_SEED)
	_deliver(_repaired(DOCK), START + 15)  # The next record: a second flicker, no new drone.
	assert_int(_repair().drone_count()).is_equal(1)
	assert_int(heal.count()).is_greater(DATA.repair_work_flashes - 1)


func test_a_drones_flicker_that_does_not_fit_whole_is_dropped() -> void:
	var fill: PackedInt32Array = PackedInt32Array()
	for k: int in DATA.repair_glow_slots - 1:  # One slot left, fewer than the flicker needs.
		fill.append_array(_repaired(MENDERS, TARGET, 300 + k))
	_deliver(fill)
	var heal: FxRing = _repair().heal
	assert_int(heal.count()).is_equal(DATA.repair_glow_slots - 1)
	assert_int(DATA.repair_work_flashes).is_greater(1)
	_deliver(_repaired(DOCK), START + 1)
	assert_int(_repair().drone_count()).is_equal(1)  # The drone still flies.
	assert_int(heal.count()).is_equal(DATA.repair_glow_slots - 1)  # No part of its flicker.
	for slot: int in heal.count():
		assert_int(heal.puff_style(slot)).is_equal(RepairFx.HealStyle.GLOW)


func test_a_new_match_forgets_everything() -> void:
	_deliver(_repaired(SHED))
	_deliver(_repaired(DOCK))
	_deliver(_repaired(MENDERS))
	_runner.snapshot.match_serial += 1
	_frame(START, 0.0)
	assert_int(_repair().weld.count()).is_equal(0)
	assert_int(_repair().heal.count()).is_equal(0)
	assert_int(_repair().drone_count()).is_equal(0)


func test_a_type_with_no_look_and_a_gone_repairer_draw_nothing() -> void:
	_life.repair_looks = {}
	_deliver(_repaired(SHED), START + 1)
	assert_int(_repair().weld.count()).is_equal(0)
	_life.repair_looks = DATA.repair_looks.duplicate()
	_deliver(_repaired(9999), START + 2)  # No such repairer.
	assert_int(_repair().weld.count()).is_equal(0)
	assert_int(_repair().drone_count()).is_equal(0)


func test_the_repair_rings_are_planned_and_painted_with_the_others_without_a_new_draw_call(
) -> void:
	_deliver(_repaired(SHED))
	_frame(START, 0.5)
	assert_int(_air.get_child_count()).is_equal(1)  # The FxUber item, the same one.
	assert_str(_air.get_child(0).get_class()).is_equal("Node2D")
	assert_object(_air.get_child(0)).is_instanceof(FxUber)


func test_a_full_pool_drops_new_records_and_never_overwrites_a_live_effect() -> void:
	_deliver(_repaired(SHED))
	_deliver(_repaired(MENDERS))
	var weld_first: Vector2 = _repair().weld.puff_at(0)
	var heal_first: Vector2 = _repair().heal.puff_at(0)
	var elsewhere: Vector2i = TARGET + Vector2i(1000, 1000)
	var flood: PackedInt32Array = PackedInt32Array()
	for k: int in 80:
		for repairer: int in [SHED, MENDERS]:
			flood.append_array(_repaired(repairer, elsewhere, 200 + k))
	_deliver(flood, START)
	assert_vector(_repair().weld.puff_at(0)).is_equal(weld_first)
	assert_vector(_repair().heal.puff_at(0)).is_equal(heal_first)
	assert_int(_repair().heal.count()).is_equal(DATA.repair_glow_slots)
