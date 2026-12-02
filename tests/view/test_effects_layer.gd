extends GdUnitTestSuite
## What EffectsLayer makes of the events of a tick (plan P44b, assets/art/STYLE.md "Combat
## effects"): a tracer and a flash for a hitscan SHOT, a flash for a projectile SHOT, a puff for an
## IMPACT, a burst for the DIED of a vehicle and a fade for the DIED of infantry; the fixed ring,
## the expiry on the frame clock and the new match. The look in time (alphas, growth, dp widths)
## is in test_effects_layer_curves.gd and the frame, the tick delivery and the scene are in
## test_effects_layer_frames.gd (gdlint allows 20 public methods per file). Pixels cannot be read
## headless, so the tests read the layer's plan (`line_*`, `quad_*`), which `_draw` paints one for
## one. Events are set on the published snapshot and delivered by `runner.ticked`, as the runner
## does it; the SHOT and the DIED of a target that is gone in the same tick come from the real sim.
## On Rig.battle(): types light_tank (armour LIGHT), rifle_squad and rocket_squad (INFANTRY),
## weapons tank_cannon, rifle (hitscan) and rocket; indexes are looked up by id. The runner is not
## in the tree, so only the calls here move time.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const Rig: GDScript = preload("res://tests/view/support/effects_rig.gd")
const SCRIPT_PATH: String = "res://game/view/EffectsLayer.gd"
## STYLE.md: the atlas regions and the tracer colours.
const FLASH: Rect2 = Rect2(144, 0, 32, 32)
const PUFF: Rect2 = Rect2(84, 0, 56, 56)
const TRACER: Color = Color("FFD84D")
const EDGE: Color = Color("1C2127")
const TOL: Vector2 = Vector2(0.001, 0.001)
## The lifts of ADR 0023 section 2 in world px that a layer without a sorted world falls back to
## (`SpriteLift`, test_sprite_lift.gd), typed again: the muzzle height of each weapon, which a
## flash, a tracer and a puff stand at, and the middle of an infantry unit's frame (24 high, so 12),
## which a fade centres on (a burst's smoke rises from the ground point). With a sorted
## world the sheets' numbers stand in for both (test_lift_sheets.gd).
const MUZZLE_LIFT: Dictionary[StringName, float] = {
	&"tank_cannon": 14.0, &"rocket": 13.0, &"rifle": 11.0
}
const INFANTRY_CENTRE_LIFT: float = 12.0

var _now_ms: int = 0
var _runner: MatchRunner
var _layer: EffectsLayer


func before_test() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))  # 1 dp is 1.75 px.
	_runner = null
	_layer = null
	_build(Rig.battle())


func after_test() -> void:
	UiScale.clear_override()
	CommandQueue.clear()


func test_a_rifle_shot_draws_a_tracer_from_the_muzzle_point_to_the_targets_position() -> void:
	var shooter: Vector2i = Vector2i(10000, 20000)
	var target: Vector2i = Vector2i(14000, 23000)  # 4 tiles east and 3 south: 5 tiles away.
	_tick_with(Rig.shot(shooter, target, _weapon(&"rifle")))
	var lift: Vector2 = Vector2(0.0, -MUZZLE_LIFT[&"rifle"])  # The rifle's muzzle, 11 px up.
	var from_px: Vector2 = IsoProjection.ground_to_px(shooter.x, shooter.y) + lift
	var to_px: Vector2 = IsoProjection.ground_to_px(target.x, target.y) + lift
	assert_int(_layer.line_count()).is_equal(2)  # The outline pass, then the colour pass.
	for index: int in 2:
		var muzzle: Vector2 = _layer.line_from(index)
		# 13 world px from the shooter, on the segment to the target, which the line ends at.
		assert_float(muzzle.distance_to(from_px)).is_equal_approx(13.0, 0.001)
		assert_float((to_px - from_px).cross(muzzle - from_px)).is_equal_approx(0.0, 0.01)
		assert_float((to_px - from_px).dot(muzzle - from_px)).is_greater(0.0)
		assert_vector(muzzle).is_equal_approx(from_px + (to_px - from_px).normalized() * 13.0, TOL)
		assert_vector(_layer.line_to(index)).is_equal(to_px)
	assert_that(_layer.line_color(0)).is_equal(EDGE)
	assert_that(_layer.line_color(1)).is_equal(TRACER)
	assert_float(_layer.line_width(0)).is_equal_approx(3.5 * 1.75, 0.001)
	assert_float(_layer.line_width(1)).is_equal_approx(1.5 * 1.75, 0.001)


func test_a_tracer_ends_at_the_events_target_position_when_the_target_died_in_that_tick() -> void:
	# Two rifle squads of 1 hp each, three tiles apart: a shot kills its target, which is gone
	# from the rows of the snapshot that holds the SHOT and the DIED.
	_build(Rig.duel())
	_runner.world.hp[0] = 1
	_runner.world.hp[1] = 1
	var events: PackedInt32Array = PackedInt32Array()
	for _i: int in 60:
		_runner.run_ticks(1)
		events = _runner.snapshot.events
		if not events.is_empty():
			break
	_layer._process(0.0)
	var killed_shots: int = 0
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] != World.Event.SHOT or _runner.snapshot.index_of(events[at + 4]) >= 0:
			continue
		killed_shots += 1
		assert_array(_died_ids(events)).contains([events[at + 4]])
		var lift: Vector2 = Vector2(0.0, -MUZZLE_LIFT[&"rifle"])
		var target_px: Vector2 = IsoProjection.ground_to_px(events[at + 6], events[at + 7]) + lift
		var shooter_px: Vector2 = IsoProjection.ground_to_px(events[at + 2], events[at + 3]) + lift
		var drawn: bool = false
		for index: int in _layer.line_count():
			if _layer.line_to(index) == target_px:
				drawn = true
				assert_float(_layer.line_from(index).distance_to(shooter_px)).is_less(14.0)
		assert_bool(drawn).is_true()
	assert_int(killed_shots).is_greater(0)  # The case is the one it says.
	assert_int(_layer.line_count()).is_equal(2 * killed_shots)


func test_a_shot_of_a_projectile_weapon_draws_only_a_flash_out_at_its_muzzle() -> void:
	var shooter: Vector2i = Vector2i(10000, 20000)
	var target: Vector2i = Vector2i(10000, 24000)  # 4 tiles south.
	# STYLE.md: the flash is 32, 24 and 16 px wide, and it sits 31 (tank_cannon) or 13 px out on the
	# way to the target, at the weapon's muzzle height: x is the width, y the reach.
	var cases: Dictionary[StringName, Vector2] = {
		&"tank_cannon": Vector2(32.0, 31.0),
		&"rocket": Vector2(24.0, 13.0),
		&"rifle": Vector2(16.0, 13.0),
	}
	for weapon_id: StringName in cases:
		var lift: Vector2 = Vector2(0.0, -MUZZLE_LIFT[weapon_id])
		var from_px: Vector2 = IsoProjection.ground_to_px(shooter.x, shooter.y) + lift
		_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
		_now_ms = 0
		_tick_with(Rig.shot(shooter, target, _weapon(weapon_id)))
		assert_int(_layer.line_count()).is_equal(2 if weapon_id == &"rifle" else 0)  # Rifle only.
		# The flash is two shader quads (P888), not a sprite: its halo is `flash_px` times the data's
		# share wide and centred on the muzzle; the core is full alpha at the start.
		assert_int(_layer.flashes.count()).is_equal(2)
		assert_float(_layer.flashes.code(1).a).is_equal(1.0)
		var halo: float = cases[weapon_id].x * _layer.life.muzzle_halo.x
		assert_float(_layer.flashes.rect(0).size.x).is_equal_approx(halo, 0.001)
		assert_float(_layer.flashes.rect(0).size.y).is_equal_approx(halo, 0.001)
		# The core's base is on the barrel tip: the old reach less `muzzle_back_px`; the halo is
		# centred a share of the core's length ahead of it.
		var tip: Vector2 = _layer.flashes.origin(1)
		var to_px: Vector2 = IsoProjection.ground_to_px(target.x, target.y) + lift
		var along: Vector2 = (to_px - from_px).normalized()
		var reach: float = cases[weapon_id].y - Rig.muzzle_back(_layer, weapon_id)
		assert_vector(tip).is_equal_approx(from_px + along * reach, TOL)
		var ahead: float = halo / _layer.life.muzzle_halo.x * _layer.life.muzzle_core.x
		ahead *= _layer.life.muzzle_halo.z
		assert_vector(_layer.flashes.origin(0)).is_equal_approx(tip + along * ahead, TOL)
		assert_float(_layer.flashes.turn(1)).is_equal_approx(along.angle(), 0.0001)


func test_a_shot_has_a_tracer_when_its_weapons_projectile_speed_is_0_whatever_it_is_named() -> void:
	# STYLE.md keys the hitscan rule on the weapon_projectile_speed column, as it keys the infantry
	# rule on the armour column: swap the speeds of the rifle and the cannon and the tracer follows.
	var rifle: int = _weapon(&"rifle")
	var cannon: int = _weapon(&"tank_cannon")
	_runner.snapshot.weapon_projectile_speed[rifle] = 600
	_runner.snapshot.weapon_projectile_speed[cannon] = 0
	_tick_with(Rig.shot(Vector2i(10000, 20000), Vector2i(14000, 20000), rifle))
	assert_int(_layer.line_count()).is_equal(0)
	assert_int(_layer.quad_count()).is_equal(0)
	assert_int(_layer.flashes.count()).is_equal(2)  # Its flash only, with the rifle's size.
	assert_float(_layer.flashes.rect(0).size.x).is_equal_approx(
		16.0 * _layer.life.muzzle_halo.x, 0.001
	)
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.shot(Vector2i(10000, 20000), Vector2i(14000, 20000), cannon))
	assert_int(_layer.line_count()).is_equal(2)
	assert_int(_layer.quad_count()).is_equal(0)
	assert_float(_layer.flashes.rect(0).size.x).is_equal_approx(
		32.0 * _layer.life.muzzle_halo.x, 0.001
	)  # The cannon's.


func test_a_target_nearer_than_the_muzzle_leaves_the_muzzle_on_the_target() -> void:
	var shooter: Vector2i = Vector2i(10000, 20000)
	var target: Vector2i = Vector2i(10100, 20000)  # 6.4 px away, and the muzzle is 13 px out.
	_tick_with(Rig.shot(shooter, target, _weapon(&"rifle")))
	var to_px: Vector2 = IsoProjection.ground_to_px(target.x, target.y)
	to_px.y -= MUZZLE_LIFT[&"rifle"]
	assert_vector(_layer.line_from(1)).is_equal_approx(to_px, TOL)
	assert_vector(_layer.line_to(1)).is_equal(to_px)
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.shot(shooter, shooter, _weapon(&"tank_cannon")))  # On top of each other.
	var on_shooter: Vector2 = IsoProjection.ground_to_px(shooter.x, shooter.y)
	on_shooter.y -= MUZZLE_LIFT[&"tank_cannon"]
	var back: float = Rig.muzzle_back(_layer, &"tank_cannon")
	assert_vector(_layer.flashes.origin(1)).is_equal_approx(on_shooter - Vector2(back, 0.0), TOL)


func test_an_impact_draws_a_puff_where_the_shell_came_down() -> void:
	var landing: Vector2i = Vector2i(12500, 9500)
	# 80 px of dust for a tank shell and 112 for a rocket (P765 round 2), the dust's base on the
	# ground point, not the height the shell flew. The first shell hit a unit (7), the second came
	# down on nothing (0): both show a puff.
	for case: Array in [[&"tank_cannon", 80.0, 7], [&"rocket", 112.0, 0]]:
		var landing_px: Vector2 = IsoProjection.ground_to_px(landing.x, landing.y)
		_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
		_now_ms = 0
		_tick_with(Rig.impact(landing, _weapon(case[0]), 3, case[2]))
		assert_int(_layer.line_count()).is_equal(0)
		assert_int(_layer.quad_count()).is_equal(1)
		assert_that(_layer.quad_region(0)).is_equal(FxPage.shared().frame_region(&"dust", 0))
		assert_vector(Rig.base_of(_layer, 0)).is_equal_approx(landing_px, TOL)
		assert_float(Rig.target_width(_layer, 0)).is_equal_approx(case[1], 0.001)
		_now_ms += 200  # The flipbook grows by itself: the quad keeps its size, on its point.
		_layer._process(0.0)
		assert_float(Rig.target_width(_layer, 0)).is_equal_approx(case[1], 0.001)
		assert_vector(Rig.base_of(_layer, 0)).is_equal_approx(landing_px, TOL)


func test_a_vehicle_death_bursts_and_an_infantry_death_fades() -> void:
	var place: Vector2i = Vector2i(15000, 8000)
	var ground_px: Vector2 = IsoProjection.ground_to_px(place.x, place.y)
	# A burst's smoke rises from the ground point, a fade centres on the middle of the unit's frame.
	var place_px: Vector2 = ground_px - Vector2(0.0, INFANTRY_CENTRE_LIFT)
	var tank: int = _type(&"light_tank")
	var squad: int = _type(&"rifle_squad")
	_tick_with(Rig.died(place, tank))
	assert_int(_layer.quad_count()).is_equal(1)
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()  # A burst, 80 px, its base on the ground.
	assert_vector(Rig.base_of(_layer, 0)).is_equal_approx(ground_px, TOL)
	assert_float(Rig.target_width(_layer, 0)).is_equal_approx(80.0, 0.001)
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.died(place, squad))
	assert_int(_layer.quad_count()).is_equal(1)
	assert_that(_layer.quad_region(0)).is_equal(PUFF)  # A fade: the puff, 24 px, at 0.7.
	assert_float(_layer.quad_rect(0).size.x).is_equal_approx(24.0, 0.001)
	assert_float(_layer.quad_alpha(0)).is_equal_approx(0.7, 0.0001)
	assert_vector(_layer.quad_rect(0).get_center()).is_equal_approx(place_px, TOL)
	# The class is the armour column of the type and nothing else, whatever the type is named:
	# the tank made INFANTRY fades, the squad made HEAVY bursts, and so does a building.
	_runner.snapshot.type_armour[tank] = World.Armour.INFANTRY
	_runner.snapshot.type_armour[squad] = World.Armour.HEAVY
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.died(place, tank))
	assert_that(_layer.quad_region(0)).is_equal(PUFF)
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.died(place, squad))
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()
	_runner.snapshot.type_armour[squad] = World.Armour.BUILDING
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.died(place, squad))
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()


func test_the_death_of_a_cancelled_site_bursts_nothing() -> void:
	# ADR 0029 section 8 (P165): a DIED with the cancel flag set plays nothing, a site that was shot
	# down (flag 0) bursts as any building.
	var place: Vector2i = Vector2i(15000, 8000)
	var squad: int = _type(&"rifle_squad")
	var cancelled: PackedInt32Array = Rig.died(place, squad)
	cancelled[Production.DIED_CANCEL_FLAG_AT] = 1
	_runner.snapshot.type_armour[squad] = World.Armour.BUILDING
	_tick_with(cancelled)
	assert_int(_layer.quad_count()).is_equal(0)
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.died(place, squad))
	assert_int(_layer.quad_count()).is_equal(1)


func test_the_lift_follows_the_weapon_id_and_the_armour_of_the_snapshots_tables() -> void:
	# A shot is lifted by the muzzle height of its weapon and a death, with no sheet to say, by the
	# middle of its class's frame, both by the tables the snapshot carries: the test renames a
	# weapon and makes a type infantry, and the effects follow (a heavy cannon fires 17 px up, an
	# infantry frame is 24 px high).
	var rifle: int = _weapon(&"rifle")  # A hitscan weapon: its tracer shows the lift at both ends.
	var tank: int = _type(&"light_tank")
	_runner.snapshot.weapon_ids[rifle] = &"heavy_cannon"
	var shooter: Vector2i = Vector2i(10000, 20000)
	var target: Vector2i = Vector2i(14000, 20000)
	_tick_with(Rig.shot(shooter, target, rifle))
	var lifted: Vector2 = IsoProjection.ground_to_px(target.x, target.y) - Vector2(0.0, 17.0)
	assert_vector(_layer.line_to(1)).is_equal_approx(lifted, TOL)
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.impact(target, rifle))
	# The dust stands on the ground point, not at the weapon's height.
	assert_vector(Rig.base_of(_layer, 0)).is_equal_approx(
		IsoProjection.ground_to_px(target.x, target.y), TOL
	)
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.died(target, tank))
	var vehicle: Vector2 = IsoProjection.ground_to_px(target.x, target.y)  # Smoke from the ground.
	assert_vector(Rig.base_of(_layer, 0)).is_equal_approx(vehicle, TOL)
	_runner.snapshot.type_armour[tank] = World.Armour.INFANTRY
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.died(target, tank))
	var figure: Vector2 = IsoProjection.ground_to_px(target.x, target.y) - Vector2(0.0, 12.0)
	assert_vector(_layer.quad_rect(0).get_center()).is_equal_approx(figure, TOL)


func test_a_neutral_unit_shoots_and_dies_like_any_other() -> void:
	# The owner-0 design note of rows P44a and P44b: an armed neutral acquires every player's
	# units, so its shots and its death reach the layer, which reads no owner and no fog. Owner 0
	# against player 1, from the real sim: the first shot is the neutral's or the player's.
	_build(Rig.duel(Vector2i(0, 1)))
	_runner.world.hp[0] = 1
	_runner.world.hp[1] = 1
	var shots: int = 0
	for _i: int in 60:
		_runner.run_ticks(1)
		for at: int in range(0, _runner.snapshot.events.size(), World.EVENT_STRIDE):
			shots += int(_runner.snapshot.events[at] == World.Event.SHOT)
		if shots > 0:
			break
	assert_int(shots).is_greater(0)
	_layer._process(0.0)
	assert_int(_layer.line_count()).is_equal(2 * shots)  # Rifle squads: a tracer for each.
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.died(Vector2i(8000, 5000), _type(&"light_tank"), 4, 0))  # Owner 0.
	assert_int(_layer.quad_count()).is_equal(1)
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()


func test_a_shell_that_overflowed_the_pool_has_a_shot_and_no_impact_and_shows_a_flash() -> void:
	# P42b: with no slot free the damage lands at once and the SHOT has no IMPACT. The snapshot has
	# no overflow count, so the layer shows what any projectile SHOT gets, the flash, and no puff.
	var scenario: ScenarioDef = Rig.battle()
	scenario.rules = scenario.rules.duplicate()  # Never the shared, cached resource.
	scenario.rules.max_projectiles = 1
	_build(scenario)
	var overflowed: bool = false
	for _i: int in 300:
		var before: int = _runner.world.projectile_overflow
		_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
		_now_ms = 0
		_runner.run_ticks(1)
		_layer._process(0.0)
		if _runner.world.projectile_overflow > before:
			overflowed = true
			break
	assert_bool(overflowed).is_true()
	var snap: MatchSnapshot = _runner.snapshot
	var events: PackedInt32Array = snap.events
	var cannon: int = _weapon(&"tank_cannon")
	var shots: int = 0
	var cannon_shots: int = 0
	var impacts: int = 0
	var infantry_deaths: int = 0
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		shots += int(events[at] == World.Event.SHOT)
		cannon_shots += int(events[at] == World.Event.SHOT and events[at + 5] == cannon)
		impacts += int(events[at] == World.Event.IMPACT)
		if events[at] == World.Event.DIED:
			infantry_deaths += int(snap.type_armour[events[at + 4]] == World.Armour.INFANTRY)
	# The one slot is taken (by this tick's shell or one in flight) and a tank shot found no slot.
	assert_int(snap.proj_id.size()).is_equal(1)
	assert_int(snap.proj_id[0]).is_not_equal(0)
	assert_int(cannon_shots).is_greater(0)
	# A flash for every shot, overflowed or not (two shader quads each), and one for every impact.
	assert_int(_layer.flashes.count()).is_equal(2 * (shots + impacts))
	assert_int(_dusts()).is_equal(impacts)  # And a dust per IMPACT.
	assert_int(_count_regions(PUFF)).is_equal(infantry_deaths)  # And a fade per infantry death.
	assert_int(_layer.line_count()).is_equal(2 * (shots - cannon_shots))  # Tracers: rifles only.


func test_the_ring_never_grows_past_its_capacity_and_the_oldest_effect_is_overwritten() -> void:
	_layer.capacity = 4
	assert_int(_layer.active_count()).is_equal(0)
	var cannon: int = _weapon(&"tank_cannon")
	for index: int in 6:  # Six flashes, 2 tiles apart in x: the first two are overwritten.
		_tick_with(Rig.shot(Vector2i(2000 * index, 1000), Vector2i(2000 * index, 9000), cannon))
		assert_int(_layer.active_count()).is_equal(mini(index + 1, 4))
	assert_int(_layer.flashes.count()).is_equal(8)  # Halo and core of each of the four.
	# Planned oldest first, so the newest is painted on top: shots 2 to 5 at x 4000 to 10000.
	for index: int in 4:
		var expected: Vector2 = _cannon_muzzle(Vector2i(2000 * (index + 2), 1000))
		var tip: Vector2 = _layer.flashes.origin(2 * index + 1)
		var back: float = Rig.muzzle_back(_layer, &"tank_cannon")
		assert_float(tip.distance_to(expected)).is_equal_approx(back, 0.01)
	# A tick with more events than the ring holds keeps the newest ones.
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	var many: PackedInt32Array = PackedInt32Array()
	for index: int in 9:
		many.append_array(
			Rig.shot(Vector2i(1000 * index, 1000), Vector2i(1000 * index, 9000), cannon)
		)
	_tick_with(many)
	assert_int(_layer.active_count()).is_equal(4)
	var first: Vector2 = _layer.flashes.origin(1)
	var last: Vector2 = _layer.flashes.origin(7)
	var back: float = Rig.muzzle_back(_layer, &"tank_cannon")
	assert_float(first.distance_to(_cannon_muzzle(Vector2i(5000, 1000)))).is_equal_approx(
		back, 0.01
	)
	assert_float(last.distance_to(_cannon_muzzle(Vector2i(8000, 1000)))).is_equal_approx(back, 0.01)
	_layer.capacity = 0  # A ring has a slot at least, and a new ring is empty.
	assert_int(_layer.capacity).is_equal(1)
	assert_int(_layer.active_count()).is_equal(0)


func test_effects_expire_after_their_lifetime_in_match_time() -> void:
	# Lifetimes in ms of match time (`life`, P752): flash 100, tracer 120,
	# puff 350, burst 600, infantry fade 700. A case is the events of the tick and the kind whose
	# lifetime ends them.
	var rifle: int = _weapon(&"rifle")
	var cases: Array = [
		[
			Rig.shot(Vector2i(1000, 1000), Vector2i(1000, 9000), _weapon(&"tank_cannon")),
			EffectsLayer.Kind.MUZZLE
		],
		[Rig.shot(Vector2i(1000, 1000), Vector2i(1000, 9000), rifle), EffectsLayer.Kind.TRACER],
		[Rig.impact(Vector2i(3000, 3000), _weapon(&"tank_cannon")), EffectsLayer.Kind.PUFF],
		[Rig.died(Vector2i(3000, 3000), _type(&"light_tank")), EffectsLayer.Kind.BURST],
		[Rig.died(Vector2i(3000, 3000), _type(&"rifle_squad")), EffectsLayer.Kind.FADE],
	]
	for case: Array in cases:
		_runner.snapshot.tick += 75  # Not at 0: a lifetime is an age and not a time.
		_now_ms = 0
		_tick_with(case[0])
		assert_int(_layer.active_count()).is_greater(0)
		var lifetime: int = _layer.lifetime_ms(case[1])
		_now_ms = lifetime - 1
		_layer._process(0.0)
		assert_int(_layer.active_count()).is_greater(0)
		var planned: int = _layer.line_count() + _layer.quad_count() + _layer.flashes.count()
		assert_int(planned).is_greater(0)
		_now_ms = lifetime
		_layer._process(0.0)
		assert_int(_layer.active_count()).is_equal(0)
		planned = _layer.line_count() + _layer.quad_count() + _layer.flashes.count()
		assert_int(planned).is_equal(0)
	# The rifle's flash goes at 100 ms and its tracer stays to 120.
	_runner.snapshot.tick += 75
	_now_ms = 0
	_tick_with(Rig.shot(Vector2i(1000, 1000), Vector2i(1000, 9000), rifle))
	assert_int(_layer.active_count()).is_equal(2)
	_now_ms = 100
	_layer._process(0.0)
	assert_int(_layer.active_count()).is_equal(1)
	assert_int(_layer.line_count()).is_equal(2)
	assert_int(_layer.quad_count()).is_equal(0)


func test_only_lines_and_atlas_quads_are_drawn() -> void:
	# ADR 0011 section 3: one _draw(), per-item drawing with straight lines and quads of one
	# atlas only. Pixels cannot be read headless, so the script is: every draw call it makes is
	# draw_line or draw_texture_rect_region, the quads take the atlas, and there is one _draw().
	var source: String = ""
	for line: String in FileAccess.get_file_as_string(SCRIPT_PATH).split("\n"):
		source += line.get_slice("#", 0) + "\n"
	var calls: Array[String] = []
	var at: int = source.find("draw_")
	while at >= 0:
		var open: int = source.find("(", at)
		var call_name: String = source.substr(at, open - at)
		if not calls.has(call_name):
			calls.append(call_name)
		at = source.find("draw_", open)
	assert_array(calls).is_equal(["draw_line", "draw_texture_rect_region"])
	assert_int(source.count("func _draw()")).is_equal(1)
	assert_int(source.count("draw_texture_rect_region(page, ")).is_equal(1)
	assert_str(source).contains("FxPage.shared()")  # The effects page, one texture.
	# And what it painted is its plan: the lines and the quads that were planned.
	_tick_with(Rig.shot(Vector2i(1000, 1000), Vector2i(1000, 9000), _weapon(&"rifle")))
	_tick_with(Rig.impact(Vector2i(3000, 3000), _weapon(&"rocket")))
	await await_idle_frame()
	assert_int(_layer.drawn_lines()).is_equal(2)
	assert_int(_layer.drawn_quads()).is_equal(1)  # The puff; the flashes are shader quads (P888).
	assert_int(_layer.line_count()).is_equal(2)
	assert_int(_layer.quad_count()).is_equal(1)
	assert_int(_layer.flashes.count()).is_equal(4)  # The rifle's muzzle and the rocket's impact.


func test_a_new_match_empties_the_ring() -> void:
	_tick_with(Rig.shot(Vector2i(1000, 1000), Vector2i(1000, 9000), _weapon(&"rifle")))
	_tick_with(Rig.died(Vector2i(3000, 3000), _type(&"light_tank")))
	assert_int(_layer.active_count()).is_equal(3)  # Flash, tracer and burst; the clock is at 0.
	_runner.start()  # A new match_serial; a start emits no ticked.
	_layer._process(0.0)
	assert_int(_layer.active_count()).is_equal(0)
	assert_int(_layer.line_count() + _layer.quad_count()).is_equal(0)
	_tick_with(Rig.impact(Vector2i(3000, 3000), _weapon(&"rocket")))  # The new match fills it.
	assert_int(_layer.active_count()).is_equal(2)  # Its dust and its flash (P888).
	# When the first thing the new match sends is a tick, the old match goes before its events.
	_runner.start()
	_runner.snapshot.events = Rig.impact(Vector2i(4000, 4000), _weapon(&"rocket"))
	_runner.ticked.emit(_runner.snapshot.tick)
	assert_int(_layer.active_count()).is_equal(2)


## Frees the runner and the layer and makes them anew for `scenario`: the runner started, the
## layer on the fake clock and out of the frame loop. The dp is the one in force now.
func _build(scenario: ScenarioDef) -> void:
	if is_instance_valid(_layer):
		_layer.free()
	if is_instance_valid(_runner):
		_runner.free()
	_now_ms = 0
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = scenario
	_runner.start()
	_layer = auto_free(EffectsLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true  # The effects are the subject, not the fog (test_fog_hiding.gd).
	# Match time (P752): effects are born at their tick's time; `_now_ms` counts from there.
	_layer.clock = func() -> int: return int(LifeClock.tick_ms(_runner.snapshot.tick)) + _now_ms
	add_child(_layer)
	_layer.set_process(false)


func test_a_mine_blast_bursts_at_its_cell_only_where_the_player_sees_it() -> void:
	# P293: the burst of `MINE_BLAST` is this layer's (so it draws over the vehicle that set the
	# mine off), as wide as the weapon's blast and born only on a cell the local player sees.
	_layer.reveal_enemies = false
	var snap: MatchSnapshot = _runner.snapshot
	snap.weapon_blast_milli = PackedInt32Array([1000])
	var blast: PackedInt32Array = PackedInt32Array(
		[World.Event.MINE_BLAST, 1, 12500, 9500, 0, 2, 0, 0]
	)
	snap.fog.visible.fill(0)
	_tick_with(blast)
	assert_int(_layer.quad_count()).is_equal(0)
	snap.fog.visible[snap.cell_of(12500, 9500)] = 1
	_tick_with(blast)
	assert_int(_layer.quad_count()).is_equal(1)
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()
	var side: float = 2.0 * IsoProjection.ellipse_px(1000).x  # The whole circle.
	assert_float(Rig.target_width(_layer, 0)).is_equal_approx(side, 0.01)
	# An own unit killed by it, on a cell that is dark once its sight is gone, still shows it.
	snap.fog.visible.fill(0)
	_layer._empty()
	var own: PackedInt32Array = (
		blast + PackedInt32Array([World.Event.DIED, 9, 12500, 9500, _type(&"rifle_squad"), 1, 0, 0])
	)
	_tick_with(own)
	assert_int(_bursts()).is_equal(1)
	_layer._empty()
	var enemy: PackedInt32Array = (
		blast + PackedInt32Array([World.Event.DIED, 9, 12500, 9500, _type(&"rifle_squad"), 2, 0, 0])
	)
	_tick_with(enemy)  # An enemy that died there, unseen: no burst.
	assert_int(_bursts()).is_equal(0)
	snap.weapon_blast_milli = PackedInt32Array([0])
	_layer._empty()
	_tick_with(blast)
	assert_int(_layer.quad_count()).is_equal(0)


func test_a_splash_impact_adds_a_burst_as_wide_as_its_circle_beside_the_puff() -> void:
	# ADR 0064 section 8: field +7 above 0 adds a BURST as wide as the damage circle (twice
	# ellipse_px's half-width) at the landing point, on the ground, one
	# ring slot; radius 0 (splash dormant) adds nothing; fog hides it with the puff; reduced
	# effects keep it.
	var landing: Vector2i = Vector2i(12500, 9500)
	var cannon: int = _weapon(&"tank_cannon")
	var snap: MatchSnapshot = _runner.snapshot
	_tick_with(Rig.impact(landing, cannon, 3, 7, 0))
	assert_int(_layer.quad_count()).is_equal(1)  # The puff alone.
	assert_int(_bursts()).is_equal(0)
	for radius: int in [1000, 1500]:
		_layer._empty()
		_tick_with(Rig.impact(landing, cannon, 3, 7, radius))
		assert_int(_layer.quad_count()).is_equal(2)  # The puff and the burst.
		assert_int(_dusts()).is_equal(1)
		assert_int(_bursts()).is_equal(1)
		var side: float = 2.0 * IsoProjection.ellipse_px(radius).x  # The circle's full width.
		for index: int in _layer.quad_count():
			if Rig.is_smoke(_layer, index):
				assert_float(Rig.target_width(_layer, index)).is_equal_approx(side, 0.01)
				var ground: Vector2 = IsoProjection.ground_to_px(landing.x, landing.y)
				assert_vector(Rig.base_of(_layer, index)).is_equal_approx(ground, TOL)
	_layer._empty()
	_layer.reveal_enemies = false
	snap.fog.visible.fill(0)
	_tick_with(Rig.impact(landing, cannon, 3, 7, 1000))
	assert_int(_layer.quad_count()).is_equal(0)  # Dark: no puff, no burst.
	snap.fog.visible[snap.cell_of(landing.x, landing.y)] = 1
	_layer.reveal_enemies = true
	_layer._empty()
	_layer.life = _layer.life.duplicate() as LifeSettings
	_layer.life.reduced = true
	_tick_with(Rig.impact(landing, cannon, 3, 7, 1000))
	assert_int(_bursts()).is_equal(1)


## The quads of the plan that are bursts (a death adds a fade of its own).
func _bursts() -> int:
	var bursts: int = 0
	for index: int in _layer.quad_count():
		bursts += 1 if Rig.is_smoke(_layer, index) else 0
	return bursts


## The quads of the plan that are a shell's dust.
func _dusts() -> int:
	var dusts: int = 0
	for index: int in _layer.quad_count():
		dusts += 1 if Rig.is_dust(_layer, index) else 0
	return dusts


## Delivers `events` as the events of a tick, the way the runner does, then plans a frame.
func _tick_with(events: PackedInt32Array) -> void:
	_runner.snapshot.events = events
	_runner.ticked.emit(_runner.snapshot.tick)
	_layer._process(0.0)


## Where the flash of a cannon shot from `shooter` at the point 8 tiles south of it stands: 31 px
## out from the shooter's muzzle on the screen, towards the target's.
func _cannon_muzzle(shooter: Vector2i) -> Vector2:
	var lift: Vector2 = Vector2(0.0, -MUZZLE_LIFT[&"tank_cannon"])
	var from_px: Vector2 = IsoProjection.ground_to_px(shooter.x, shooter.y) + lift
	var to_px: Vector2 = IsoProjection.ground_to_px(shooter.x, shooter.y + 8000) + lift
	return from_px + (to_px - from_px).limit_length(31.0)


func _weapon(weapon_id: StringName) -> int:
	return _runner.snapshot.weapon_ids.find(weapon_id)


func _type(type_id: StringName) -> int:
	return _runner.snapshot.type_ids.find(type_id)


## The unit ids of the DIED records of `events`.
func _died_ids(events: PackedInt32Array) -> Array[int]:
	var ids: Array[int] = []
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] == World.Event.DIED:
			ids.append(events[at + 1])
	return ids


## Quads of the plan that show the region `region`.
func _count_regions(region: Rect2) -> int:
	var found: int = 0
	for index: int in _layer.quad_count():
		found += int(_layer.quad_region(index) == region)
	return found
