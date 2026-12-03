extends GdUnitTestSuite
## The smoke trail of the missiles (plan row P884, `docs/plans/2026-12-01-projectile-look.md`
## section 2 point 4), headless: `ProjectileLayer` hands `ProjectileTrail` the nozzle of every drawn
## missile, which spawns a puff each `proj_trail_gap_px` it moves into a ring per slot, fades them
## by age and by rank, and keeps fading them after the missile has landed. Pixels cannot be read
## headless: the tests read the plan (`ProjectileTrail` accessors, which `paint` draws one for one)
## and the sources for what is drawn and where. The fog case of a missile's exhaust is
## test_fog_hiding.gd's; its trail's is there too.

const DEFAULTS: LifeSettings = preload("res://data/life_settings.tres")
const TRAIL_PATH: String = "res://game/view/ProjectileTrail.gd"
const LAYER_PATH: String = "res://game/view/ProjectileLayer.gd"
## The snapshot's weapons by index: the two missiles and a shell.
const BREAKER: int = 0
const WILDCATTER: int = 1
const SHELL: int = 2
const WEAPONS: Array[StringName] = [&"breaker_rocket", &"rocket", &"tank_cannon"]
const KIND_OF: Array[StringName] = [&"breaker_missile", &"wildcatter_rocket"]
const FROM: Vector2i = Vector2i(10000, 10000)
## A step of the plan's missiles: 150 milli of the grid is 5.4 px on the screen, about one puff.
const SLOW: Vector2i = Vector2i(150, 0)
## 400 milli is 14 px: about three puffs a tick, more than a ring holds in the trail time.
const MEDIUM: Vector2i = Vector2i(400, 0)
const FAST: Vector2i = Vector2i(1000, 0)
const HEADINGS: Array[float] = [0.0, 33.0, 90.0, 135.0, 202.5, 290.0, 351.0]
const TICK_MS: float = 1000.0 / 15.0

var _runner: MatchRunner
var _layer: ProjectileLayer


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = _duel()
	_runner.start()
	_layer = auto_free(ProjectileLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true  # The trail is the subject, not the fog (test_fog_hiding.gd).
	add_child(_layer)
	_layer.set_process(false)  # Frames come only from _step().
	var names: Array[StringName] = WEAPONS.duplicate()
	_runner.snapshot.weapon_ids = names


func after_test() -> void:
	CommandQueue.clear()


func test_a_ring_never_holds_more_than_its_points_in_the_512_slots_of_a_full_pool() -> void:
	var slots: int = _runner.snapshot.proj_id.size()
	assert_int(slots).is_equal(512)
	var points: int = DEFAULTS.proj_trail_points
	assert_int(points).is_between(12, 14)  # The plan's ring.
	for step: int in 8:  # 8 steps of 7 puffs: every ring wraps several times.
		for slot: int in slots:
			_put(slot, 100 + slot, BREAKER + slot % 2, _start(slot) + FAST * step, FAST)
		_tick()
		assert_int(_layer.trail().count()).is_less_equal(slots * points)
		for slot: int in slots:
			assert_int(_layer.trail().held(slot)).is_less_equal(points)
	for slot: int in slots:
		assert_int(_layer.trail().held(slot)).is_equal(points)
	assert_int(_layer.trail().count()).is_equal(slots * points)  # All of them, nothing beyond.


func test_a_puff_is_spawned_each_gap_moved_and_none_while_the_missile_stands_still() -> void:
	var gap: float = DEFAULTS.proj_trail_gap_px
	assert_float(gap).is_equal(5.0)
	var steps: int = 5  # 333 ms: inside the trail time, so no puff has expired.
	var at: Vector2i = FROM
	for step: int in steps:
		_put(0, 7, BREAKER, at, SLOW)
		_tick()
		at += SLOW
	var trail: ProjectileTrail = _layer.trail()
	assert_int(trail.count()).is_equal(trail.held(0))
	assert_int(trail.held(0)).is_greater(4)
	for index: int in range(1, trail.count()):  # The oldest first, each one gap from the last.
		assert_float(trail.at(index).distance_to(trail.at(index - 1))).is_equal_approx(gap, 0.01)
	var path: float = IsoProjection.ground_to_px(FROM.x, FROM.y).distance_to(
		IsoProjection.ground_to_px(FROM.x + SLOW.x * (steps - 1), FROM.y)
	)
	# A puff each gap of the nozzle's way plus the first: the ring holds the last few of them.
	assert_int(trail.held(0)).is_equal(mini(trail.points(), int(path / gap) + 1))
	var held: int = trail.held(0)
	var newest: Vector2 = trail.at(trail.count() - 1)
	for step: int in 1:  # It stops (no move, no heading): nothing is spawned.
		_put(0, 7, BREAKER, at, Vector2i.ZERO)
		_tick()
	assert_int(trail.held(0)).is_equal(held)
	assert_vector(trail.at(trail.count() - 1)).is_equal(newest)


func test_the_spacing_is_in_px_of_the_nozzle_not_per_frame_so_a_big_step_spawns_several() -> void:
	_put(0, 7, BREAKER, FROM, FAST)
	_tick()
	assert_int(_layer.trail().held(0)).is_equal(1)  # The first nozzle.
	_put(0, 7, BREAKER, FROM + FAST, FAST)
	_tick()
	var step_px: float = IsoProjection.ground_to_px(FROM.x, FROM.y).distance_to(
		IsoProjection.ground_to_px(FROM.x + FAST.x, FROM.y)
	)
	assert_int(_layer.trail().held(0)).is_equal(1 + int(step_px / DEFAULTS.proj_trail_gap_px))


func test_a_new_id_in_the_slot_restarts_the_trail_at_its_own_nozzle() -> void:
	var at: Vector2i = FROM
	for step: int in 6:
		_put(0, 7, BREAKER, at, SLOW)
		_tick()
		at += SLOW
	var trail: ProjectileTrail = _layer.trail()
	var before: int = trail.held(0)
	var far: Vector2i = FROM + Vector2i(12000, 9000)  # The slot is reused by a shot elsewhere.
	_put(0, 8, BREAKER, far, SLOW)
	_tick()
	# One puff, at the new missile's nozzle: nothing joins it to where the old one ended.
	assert_int(trail.held(0)).is_equal(mini(before + 1, trail.points()))
	var newest: Vector2 = trail.at(trail.count() - 1)
	assert_float(newest.distance_to(_layer.exhaust().nozzle(0))).is_less(0.5)
	assert_float(trail.at(trail.count() - 2).distance_to(newest)).is_greater(100.0)
	# And it goes on from there, a puff each gap.
	_put(0, 8, BREAKER, far + SLOW, SLOW)
	_tick()
	_put(0, 8, BREAKER, far + SLOW * 2, SLOW)
	_tick()
	var last: int = trail.count() - 1
	assert_float(trail.at(last).distance_to(trail.at(last - 1))).is_equal_approx(5.0, 0.01)


func test_a_missile_unseen_for_a_while_restarts_instead_of_joining_its_two_ends() -> void:
	_put(0, 7, BREAKER, FROM, SLOW)
	_tick()
	for step: int in 4:  # Four ticks (267 ms) with no frame of it, as in the fog.
		_runner.snapshot.tick += 1
	var far: Vector2i = FROM + Vector2i(5000, 0)
	_put(0, 7, BREAKER, far, SLOW)
	_tick()
	assert_int(_layer.trail().held(0)).is_equal(2)  # Two puffs, not forty.


func test_the_puffs_of_a_landed_missile_fade_out_within_the_trail_time() -> void:
	var life: int = DEFAULTS.proj_trail_ms[KIND_OF[BREAKER]]
	var at: Vector2i = FROM
	for step: int in 6:
		_put(0, 7, BREAKER, at, FAST)
		_tick()
		at += FAST
	var trail: ProjectileTrail = _layer.trail()
	var before: int = trail.count()
	assert_int(before).is_greater(4)
	_land(0)  # The slot frees: no live quad any more.
	_tick()
	assert_int(_layer.active_count()).is_equal(0)
	assert_int(trail.count()).is_equal(before)  # Still there, the next frame.
	var seen: float = 0.0
	for index: int in trail.count():
		seen = maxf(seen, trail.alpha(index))
	var ticks: int = int(ceil(float(life) / TICK_MS))
	var count: int = trail.count()
	for tick: int in ticks + 1:
		_tick()
		assert_int(trail.count()).is_less_equal(count)  # Never new ones, only fewer.
		count = trail.count()
		var strongest: float = 0.0
		for index: int in trail.count():
			strongest = maxf(strongest, trail.alpha(index))
		assert_float(strongest).is_less_equal(seen + 0.0001)  # Never stronger than before.
		seen = strongest
	assert_int(trail.count()).is_equal(0)
	assert_int(trail.held(0)).is_equal(0)
	_layer.queue_redraw()
	await await_idle_frame()
	assert_int(trail.drawn()).is_equal(0)


func test_a_slot_reused_while_its_old_tail_fades_keeps_the_tail_and_never_exceeds_the_ring(
) -> void:
	var at: Vector2i = FROM
	for step: int in 2:
		_put(0, 7, BREAKER, at, FAST)
		_tick()
		at += FAST
	_land(0)
	_tick()
	var old: int = _layer.trail().count()
	var first: Vector2 = _layer.trail().at(0)
	_put(0, 9, WILDCATTER, FROM + Vector2i(0, 8000), SLOW)  # The next shot takes the slot at once.
	_tick()
	var trail: ProjectileTrail = _layer.trail()
	assert_int(trail.count()).is_equal(mini(old + 1, trail.points()))
	if old + 1 <= trail.points():  # Nothing was overwritten yet: the old tail is where it was.
		assert_vector(trail.at(0)).is_equal(first)
	for step: int in 12:  # The new one flies on and takes the ring over, oldest puffs first.
		_put(0, 9, WILDCATTER, FROM + Vector2i(0, 8000) + FAST * (step + 1), FAST)
		_tick()
		assert_int(trail.held(0)).is_less_equal(trail.points())


func test_reduced_effects_halve_the_points_and_double_the_gap() -> void:
	var at: Vector2i = FROM
	for step: int in 30:  # Two seconds on a normal ring, in slot 0.
		_put(0, 7, WILDCATTER, at, MEDIUM)
		_tick()
		at += MEDIUM
	var full: int = _layer.trail().held(0)
	assert_int(full).is_equal(_layer.trail().points())
	assert_int(full).is_equal(DEFAULTS.proj_trail_points)
	_land(0)
	var look: LifeSettings = DEFAULTS.duplicate() as LifeSettings
	look.reduced = true
	_layer.life = look
	at = FROM + Vector2i(0, 6000)
	for step: int in 30:  # The same flight in slot 1 on a reduced ring.
		_put(1, 8, WILDCATTER, at, MEDIUM)
		_tick()
		at += MEDIUM
	var trail: ProjectileTrail = _layer.trail()
	assert_int(trail.points()).is_equal((DEFAULTS.proj_trail_points + 1) / 2)
	assert_float(trail.gap_px()).is_equal(2.0 * DEFAULTS.proj_trail_gap_px)
	assert_int(trail.held(1)).is_equal(trail.points())
	assert_int(trail.held(1)).is_less_equal(full / 2)
	assert_int(trail.count()).is_equal(trail.held(1))  # Slot 0's tail is long gone.
	for index: int in range(1, trail.count()):
		var apart: float = trail.at(index).distance_to(trail.at(index - 1))
		assert_float(apart).is_equal_approx(2.0 * DEFAULTS.proj_trail_gap_px, 0.01)
	assert_int(_layer.exhaust().count()).is_equal(0)  # The exhaust has none under reduced.


func test_a_shell_has_no_trail_and_both_missiles_have_one() -> void:
	var at: Vector2i = FROM
	for step: int in 5:
		_put(0, 7, SHELL, at, FAST)
		_tick()
		at += FAST
	assert_int(_layer.active_count()).is_equal(1)
	assert_int(_layer.trail().count()).is_equal(0)
	assert_int(_layer.trail().held(0)).is_equal(0)
	for weapon: int in [BREAKER, WILDCATTER]:
		_put(1, 20 + weapon, weapon, at, FAST)
		_tick()
		assert_int(_layer.trail().held(1)).is_greater(0)
		_land(1)
		_tick()


func test_the_first_puff_is_at_the_exhaust_nozzle_at_every_heading() -> void:
	for weapon: int in [BREAKER, WILDCATTER]:
		for degrees: float in HEADINGS:
			var radians: float = deg_to_rad(degrees)
			var move: Vector2i = Vector2i(
				roundi(4000.0 * cos(radians)), roundi(4000.0 * sin(radians))
			)
			_put(0, 30 + weapon, weapon, FROM, move)
			_tick()
			var note: String = "weapon %d at %.1f" % [weapon, degrees]
			var puff: Vector2 = _layer.trail().at(_layer.trail().count() - 1)
			(
				assert_float(puff.distance_to(_layer.exhaust().nozzle(0)))
				. override_failure_message(note)
				. is_less(0.5)
			)
			_land(0)
			for tick: int in 12:  # Let the slot's tail go before the next heading.
				_tick()
			assert_int(_layer.trail().count()).override_failure_message(note).is_equal(0)


func test_the_puffs_start_at_the_nozzle_of_a_lifted_tilted_missile_too() -> void:
	var aim: Vector2i = FROM + Vector2i(6000, 0)
	var snap: MatchSnapshot = _runner.snapshot
	snap.proj_id[0] = 5  # The launch tick: new, so not drawn, but its flight is noted.
	snap.prev_proj_id[0] = 0
	snap.proj_weapon[0] = BREAKER
	snap.proj_x[0] = FROM.x
	snap.proj_y[0] = FROM.y
	snap.prev_proj_x[0] = FROM.x
	snap.prev_proj_y[0] = FROM.y
	snap.proj_aim_x[0] = aim.x
	snap.proj_aim_y[0] = aim.y
	snap.proj_ticks[0] = 10
	_tick()
	assert_int(_layer.trail().count()).is_equal(0)
	snap.prev_proj_id[0] = 5  # Four ticks on: climbing, tilted.
	snap.prev_proj_x[0] = FROM.x + 2400
	snap.proj_x[0] = FROM.x + 3000
	snap.proj_ticks[0] = 6
	_tick()
	assert_float(_layer.quad_height(0)).is_greater(1.0)  # Lifted by the arc.
	assert_float(absf(_layer.quad_angle(0))).is_greater(0.01)  # And tilted with it.
	var puff: Vector2 = _layer.trail().at(_layer.trail().count() - 1)
	assert_float(puff.distance_to(_layer.exhaust().nozzle(0))).is_less(0.5)
	# It is the same point the exhaust has, which sits behind the body and above the ground path.
	assert_float(puff.distance_to(_layer.quad_position(0))).is_between(5.0, 20.0)


func test_each_puff_is_a_late_frame_of_the_smoke_strip_that_grows_fades_and_is_the_pages() -> void:
	var page: FxPage = FxPage.shared()
	var first: int = DEFAULTS.proj_trail_frame_from
	assert_int(first).is_greater_equal(8)
	var late: Array[Rect2] = []
	for frame: int in range(first, FxRegions.FRAMES):
		var region: Rect2 = page.frame_region(&"smoke", frame)
		assert_bool(region.has_area()).is_true()
		late.append(region)
	var at: Vector2i = FROM
	for step: int in 20:
		_put(0, 7, BREAKER, at, SLOW)
		_tick()
		at += SLOW
	var trail: ProjectileTrail = _layer.trail()
	var size: Vector2 = DEFAULTS.proj_trail_size[KIND_OF[BREAKER]]
	var fill: float = FxRegions.FILL[&"smoke"]
	for index: int in trail.count():
		assert_bool(late.has(trail.region(index))).is_true()
		assert_float(trail.side(index) * fill).is_between(size.x - 0.01, size.y + 0.01)
		assert_float(trail.alpha(index)).is_between(0.0, DEFAULTS.proj_trail_alpha + 0.0001)
	# Oldest first: older puffs are bigger and fainter, the newest the smallest and strongest.
	for index: int in range(1, trail.count()):
		assert_float(trail.side(index)).is_less_equal(trail.side(index - 1))
		assert_float(trail.alpha(index)).is_greater_equal(trail.alpha(index - 1))
	assert_float(trail.side(trail.count() - 1) * fill).is_equal_approx(size.x, 0.01)
	assert_float(trail.alpha(trail.count() - 1)).is_equal_approx(DEFAULTS.proj_trail_alpha, 0.001)
	# Overlap: a puff is wider than the gap, so the ribbon is continuous at the plan's sizes.
	for index: int in trail.count():
		assert_float(trail.side(index) * fill).is_greater(DEFAULTS.proj_trail_gap_px)


func test_the_trail_is_painted_into_the_layers_own_draw_before_the_bodies_from_the_one_page(
) -> void:
	var source: String = ""
	for line: String in FileAccess.get_file_as_string(TRAIL_PATH).split("\n"):
		source += line.get_slice("#", 0) + "\n"
	# No texture or item of its own: the page it is handed, and two kinds of call.
	assert_bool(source.contains("= load(")).is_false()
	assert_bool(source.contains("preload(")).is_false()
	assert_bool(source.contains(".add_child(")).is_false()
	var calls: Array[String] = []
	var at: int = source.find("draw_")
	while at >= 0:
		var open: int = source.find("(", at)
		calls.append(source.substr(at, open - at))
		at = source.find("draw_", open)
	assert_array(calls).is_equal(["draw_set_transform", "draw_texture_rect_region"])
	# In the layer: after the shadows, before the bodies, in the same _draw.
	var draw: String = ""
	var inside: bool = false
	for line: String in FileAccess.get_file_as_string(LAYER_PATH).split("\n"):
		if line.begins_with("func _draw("):
			inside = true
		elif inside and not line.is_empty() and not line.begins_with("\t"):
			break
		elif inside:
			draw += line.get_slice("#", 0) + "\n"
	var paint: int = draw.find("_trail.paint(self, page)")
	assert_int(paint).is_greater(draw.find("_shadows += 1"))
	assert_int(paint).is_less(draw.find("kinds[index]"))
	assert_int(draw.count("_trail.paint(")).is_equal(1)
	# And it paints what it planned.
	var at_px: Vector2i = FROM
	for step: int in 10:
		_put(0, 7, BREAKER, at_px, SLOW)
		_tick()
		at_px += SLOW
	_layer.queue_redraw()
	await await_idle_frame()
	assert_int(_layer.trail().count()).is_greater(3)
	assert_int(_layer.trail().drawn()).is_equal(_layer.trail().count())
	assert_int(_layer.drawn_count()).is_equal(1)  # The body, once.


func test_a_quiet_layer_with_a_fading_trail_still_redraws_until_the_last_puff_is_gone() -> void:
	for step: int in 4:
		_put(0, 7, BREAKER, FROM + FAST * step, FAST)
		_tick()
	_land(0)
	for tick: int in 3:
		_tick()
		await await_idle_frame()
		assert_int(_layer.trail().drawn()).is_equal(_layer.trail().count())
		assert_int(_layer.trail().count()).is_greater(0)


func test_a_new_match_clock_does_not_keep_the_old_matchs_puffs() -> void:
	_runner.snapshot.tick = 600  # Late in a match.
	_put(0, 7, BREAKER, FROM, FAST)
	_tick()
	_put(0, 7, BREAKER, FROM + FAST, FAST)
	_tick()
	assert_int(_layer.trail().count()).is_greater(0)
	_runner.snapshot.tick = 3  # Another match, early: those puffs are from the future.
	_land(0)
	_tick()
	assert_int(_layer.trail().count()).is_equal(0)


func test_no_trail_is_planned_without_a_runner_or_a_snapshot_and_no_error_is_raised() -> void:
	_put(0, 7, BREAKER, FROM, FAST)
	_tick()
	assert_int(_layer.trail().count()).is_greater(0)
	_layer.runner = null
	_layer._process(0.0)
	assert_int(_layer.trail().count()).is_equal(0)


func test_frames_leave_no_object_behind_with_the_whole_pool_trailing() -> void:
	var slots: int = _runner.snapshot.proj_id.size()
	for step: int in 12:  # Warm up: the rings fill and wrap.
		for slot: int in slots:
			_put(slot, 100 + slot, BREAKER + slot % 2, _start(slot) + FAST * step, FAST)
		_tick()
	var objects: int = roundi(Performance.get_monitor(Performance.OBJECT_COUNT))
	for step: int in range(12, 60):
		for slot: int in slots:
			_put(slot, 100 + slot, BREAKER + slot % 2, _start(slot) + FAST * step, FAST)
		_tick()
	assert_int(roundi(Performance.get_monitor(Performance.OBJECT_COUNT))).is_equal(objects)


func test_the_data_rows_are_there_for_every_kind_with_a_nozzle() -> void:
	for kind: StringName in DEFAULTS.proj_tail:
		assert_int(DEFAULTS.proj_trail_ms.get(kind, 0)).override_failure_message(kind).is_greater(0)
		var size: Vector2 = DEFAULTS.proj_trail_size.get(kind, Vector2.ZERO)
		assert_float(size.x).override_failure_message(kind).is_greater(DEFAULTS.proj_trail_gap_px)
		assert_float(size.y).override_failure_message(kind).is_greater(size.x)  # It grows.
	var tint: Color = DEFAULTS.proj_trail_tint  # A warm grey: a little more red than blue.
	assert_float(tint.r).is_greater(tint.b)
	assert_float(tint.r - tint.b).is_less(0.15)
	assert_float(DEFAULTS.proj_trail_alpha).is_between(0.2, 0.9)
	assert_int(DEFAULTS.proj_trail_frame_from).is_between(8, 15)


## Slot `slot` holds projectile `id` of weapon `weapon`, standing at `at` and going `move` this tick
## (milli-tiles), in the published snapshot and in the previous tick.
func _put(slot: int, id: int, weapon: int, at: Vector2i, move: Vector2i) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.proj_id[slot] = id
	snap.prev_proj_id[slot] = id
	snap.proj_owner[slot] = 1
	snap.proj_weapon[slot] = weapon
	snap.prev_proj_x[slot] = at.x
	snap.prev_proj_y[slot] = at.y
	snap.proj_x[slot] = at.x + move.x
	snap.proj_y[slot] = at.y + move.y


func _land(slot: int) -> void:
	_runner.snapshot.proj_id[slot] = 0
	_runner.snapshot.prev_proj_id[slot] = 0


## One tick on (alpha 0), then a frame of the layer.
func _tick() -> void:
	_runner.snapshot.tick += 1
	_runner._micro_ticks = 0
	_layer._process(0.0)


## Where slot `slot` of the full pool starts: a grid of 32 by 16 in the middle of the map.
func _start(slot: int) -> Vector2i:
	return Vector2i(4000 + (slot % 32) * 1000, 4000 + (slot / 32) * 1000)


func _duel() -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	var spawns: Array[SpawnDef] = []
	for side: int in 2:
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = side + 1
		spawn.unit = load("res://data/units/light_tank.tres")
		spawn.count = 1
		spawn.origin_tile = Vector2i(10, 10 + 3 * side)
		spawns.append(spawn)
	scenario.spawns = spawns
	return scenario
