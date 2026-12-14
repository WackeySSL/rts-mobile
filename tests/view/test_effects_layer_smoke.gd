extends GdUnitTestSuite
## P765 (ADR 0059, plan row P765): a burst draws the `explosion_smoke` flipbook and a shell's puff
## the `dust` flipbook, a cell chosen by the effect's age (`floor(age / life * 16)`, as `FxRing`
## picks a once-over-the-life frame), the cell's base anchor on the ground point (the smoke rises
## from it), their lifetimes the flipbooks' (500 and 1400 ms, P894), and reduced effects
## keep the bursts. The ring (`capacity`, 416 since P888, 320 from P765) is held against the busiest
## fights of the repo: perf_bases, perf_air and perf_arena. The plan is read through `quad_*`,
## painted one for one.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const Rig: GDScript = preload("res://tests/view/support/effects_rig.gd")
const LIFE: String = "res://data/life_settings.tres"
const ARENAS: Array[String] = [
	"res://data/scenarios/perf_bases.tres",
	"res://data/scenarios/perf_air.tres",
	"res://data/scenarios/perf_arena.tres",
]
const FX_REGIONS_PATH: String = "res://game/view/FxRegions.gd"
const FX_RING_PATH: String = "res://game/view/FxRing.gd"
const LAYER_PATH: String = "res://game/view/EffectsLayer.gd"
const SMOKE: StringName = &"explosion_smoke"
const DUST: StringName = &"dust"
const TOL: Vector2 = Vector2(0.001, 0.001)
const ARENA_TICKS: int = 1800
const AT: Vector2i = Vector2i(12500, 9500)

var _now_ms: int = 0
var _runner: MatchRunner
var _layer: EffectsLayer


func before_test() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	_build(Rig.battle())


func after_test() -> void:
	UiScale.clear_override()
	CommandQueue.clear()


func test_a_burst_shows_the_smoke_cell_of_its_age_first_middle_and_last() -> void:
	var page: FxPage = FxPage.shared()
	_tick_with(Rig.died(AT, _type(&"light_tank")))
	# floor(age / 1400 * 16) (P894): 0 at birth, 8 at 700 ms, 15 in the last 87 ms.
	for case: Array in [
		[0, 0],
		[87, 0],
		[88, 1],
		[700, 8],
		[1224, 13],
		[1225, 14],
		[1312, 14],
		[1313, 15],
		[1399, 15]
	]:
		_at(case[0])
		var note: String = "age %d ms" % case[0]
		assert_int(_layer.quad_count()).override_failure_message(note).is_equal(1)
		assert_int(_layer.quad_frame(0)).override_failure_message(note).is_equal(case[1])
		assert_that(_layer.quad_region(0)).override_failure_message(note).is_equal(
			page.frame_region(SMOKE, case[1])
		)
	assert_that(_layer.quad_region(0)).is_equal(page.frame_region(SMOKE, 15))
	_at(1400)
	assert_int(_layer.quad_count()).is_equal(0)


func test_a_shells_puff_is_the_dust_cell_of_its_age() -> void:
	var page: FxPage = FxPage.shared()
	_tick_with(Rig.impact(AT, _weapon(&"tank_cannon"), 3, 7))
	# floor(age / 500 * 16) (P894): a cell every 31.25 ms.
	for case: Array in [[0, 0], [31, 0], [32, 1], [250, 8], [468, 14], [469, 15], [499, 15]]:
		_at(case[0])
		var note: String = "age %d ms" % case[0]
		assert_bool(Rig.is_dust(_layer, 0)).override_failure_message(note).is_true()
		assert_that(_layer.quad_region(0)).override_failure_message(note).is_equal(
			page.frame_region(DUST, case[1])
		)
	_at(500)
	assert_int(_layer.quad_count()).is_equal(0)


func test_the_cell_rule_is_one_helper_with_its_edges_and_both_callers_use_it() -> void:
	var step: float = 1.0 / 16.0
	for case: Array in [
		[0.0, 0],
		[step - 0.0001, 0],
		[step, 1],
		[0.5, 8],
		[1.0 - 0.0001, 15],
		[1.0, 15],
		[3.5, 15],
		[-0.5, 0],
	]:
		var note: String = "t %f" % case[0]
		assert_int(FxRegions.once_frame(case[0])).override_failure_message(note).is_equal(case[1])
	assert_int(FxRegions.once_frame(0.5, 4)).is_equal(2)  # FxRing's kinds of other frame counts.
	assert_int(FxRegions.once_frame(1.0, 4)).is_equal(3)
	# The layer's cell is the helper's of age / life.
	for age: int in range(0, 2800, 37):
		var expected: int = FxRegions.once_frame(float(age) / 2600.0)
		assert_int(EffectsLayer.flipbook_frame(age, 2600)).is_equal(expected)
	assert_int(EffectsLayer.flipbook_frame(1300, 2600)).is_equal(8)
	assert_int(EffectsLayer.flipbook_frame(-5, 2600)).is_equal(0)
	# Both callers call it, and neither keeps a copy of the rule.
	var ring: String = FileAccess.get_file_as_string(FX_RING_PATH)
	var layer: String = FileAccess.get_file_as_string(LAYER_PATH)
	assert_str(ring).contains("FxRegions.once_frame(t, frames)")
	assert_str(layer).contains("FxRegions.once_frame(float(age) / float(life_ms))")
	assert_str(ring).not_contains("floori(t * frames)")
	assert_str(layer).not_contains("floori(float(age)")
	assert_str(FileAccess.get_file_as_string(FX_REGIONS_PATH)).contains("floori(t * float(frames))")


func test_a_flipbook_whose_strip_is_left_out_of_the_page_plans_no_quad() -> void:
	var strips: Dictionary[StringName, Image] = FxPage.load_strips()
	strips[DUST] = null
	var page: FxPage = FxPage.build(strips, true)
	assert_array(page.left_out()).contains_exactly([DUST])
	_layer._page = page
	for index: int in EffectsLayer.FLIPBOOKS.size():
		_layer._strips[index] = page.region(FxPage.strip_key(EffectsLayer.FLIPBOOKS[index]))
	_tick_with(Rig.impact(AT, _weapon(&"tank_cannon"), 3, 7))  # A shell's dust.
	assert_int(_layer.active_count()).is_greater(0)
	assert_int(_layer.quad_count()).is_equal(0)
	_tick_with(Rig.died(AT, _type(&"light_tank")))  # The smoke strip is still there.
	assert_int(_layer.quad_count()).is_equal(1)
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()


func test_a_death_burst_has_its_base_on_the_ground_point_at_birth() -> void:
	var ground: Vector2 = IsoProjection.ground_to_px(AT.x, AT.y)
	_tick_with(Rig.died(AT, _type(&"light_tank")))
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()
	assert_float(Rig.target_width(_layer, 0)).is_equal_approx(EffectsLayer.BURST_PX, 0.001)
	assert_float(Rig.base_of(_layer, 0).distance_to(ground)).is_less(1.0)
	# The base is the cell's anchor texel (48, 82.56) of 96: the box starts 0.86 of a side above it.
	var side: float = _layer.quad_rect(0).size.x
	assert_float(side).is_equal_approx(EffectsLayer.BURST_PX / EffectsLayer.SMOKE_FILL, 0.001)
	assert_float(_layer.quad_rect(0).position.y).is_equal_approx(
		ground.y - 82.56 / 96.0 * side, 0.001
	)


func test_a_mine_blast_and_a_splash_burst_have_their_base_on_the_ground_point() -> void:
	var ground: Vector2 = IsoProjection.ground_to_px(AT.x, AT.y)
	_runner.snapshot.weapon_blast_milli = PackedInt32Array([1000])
	_tick_with(PackedInt32Array([World.Event.MINE_BLAST, 1, AT.x, AT.y, 0, 2, 0, 0]))
	assert_int(_layer.quad_count()).is_equal(1)
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()
	var side: float = 2.0 * IsoProjection.ellipse_px(1000).x  # The whole damage circle.
	assert_float(Rig.target_width(_layer, 0)).is_equal_approx(side, 0.01)
	assert_float(Rig.base_of(_layer, 0).distance_to(ground)).is_less(1.0)
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	var cannon: int = _weapon(&"tank_cannon")
	_tick_with(Rig.impact(AT, cannon, 3, 7, 1500))  # A splash of radius 1500 (field +7).
	assert_int(_layer.quad_count()).is_equal(2)  # The dust and the smoke.
	var smoke: int = 0 if Rig.is_smoke(_layer, 0) else 1
	var wide: float = 2.0 * IsoProjection.ellipse_px(1500).x
	assert_bool(Rig.is_smoke(_layer, smoke)).is_true()
	assert_float(Rig.target_width(_layer, smoke)).is_equal_approx(wide, 0.01)
	assert_float(Rig.base_of(_layer, smoke).distance_to(ground)).is_less(1.0)


func test_a_flyers_crash_burst_has_its_base_on_the_point_it_is_given() -> void:
	var place: Vector2 = Vector2(321.0, 123.0)
	_tick_with(PackedInt32Array())  # The layer follows the match before it takes a burst.
	_layer.burst_at(place)
	_layer._process(0.0)
	assert_int(_layer.quad_count()).is_equal(1)
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()
	assert_float(Rig.base_of(_layer, 0).distance_to(place)).is_less(1.0)
	assert_float(Rig.target_width(_layer, 0)).is_equal_approx(EffectsLayer.BURST_PX, 0.001)


func test_a_shells_dust_has_its_base_on_the_ground_point_not_the_flight_height() -> void:
	var cannon: int = _weapon(&"tank_cannon")
	var ground: Vector2 = IsoProjection.ground_to_px(AT.x, AT.y)
	assert_float(SpriteLift.muzzle_lift_px(_runner.snapshot.weapon_ids, cannon, 0.0)).is_greater(
		0.0
	)
	_tick_with(Rig.impact(AT, cannon, 3, 7))
	assert_float(Rig.base_of(_layer, 0).distance_to(ground)).is_less(1.0)
	# Twice the old 40 px row, the late frames' width; the quad is 1 / the dust's fill of it.
	assert_float(Rig.target_width(_layer, 0)).is_equal_approx(80.0, 0.001)
	assert_float(_layer.quad_rect(0).size.x).is_equal_approx(80.0 / EffectsLayer.DUST_FILL, 0.001)
	_at(1000)
	assert_float(Rig.base_of(_layer, 0).distance_to(ground)).is_less(1.0)
	assert_float(Rig.target_width(_layer, 0)).is_equal_approx(80.0, 0.001)


func test_the_fill_consts_are_what_the_strips_measure() -> void:
	for kind: StringName in EffectsLayer.FLIPBOOKS:
		var fill: float = _late_fill(kind)
		var want: float = EffectsLayer.FLIPBOOK_FILL[EffectsLayer.FLIPBOOKS.find(kind)]
		(
			assert_float(want)
			. override_failure_message("%s measures %.4f" % [kind, fill])
			. is_equal_approx(fill, 0.005)
		)


func test_the_late_frames_of_a_blast_and_a_death_are_as_wide_as_their_target() -> void:
	# The visible width of the drawn quad at the last frame: its side times the strip's own
	# measured fill. Within 10% of the damage circle (a blast) or BURST_PX (a death).
	var fill: float = _late_fill(SMOKE)
	for radius: int in [1000, 1500]:
		_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
		_now_ms = 0
		_tick_with(Rig.impact(AT, _weapon(&"tank_cannon"), 3, 7, radius))
		var smoke: int = 0 if Rig.is_smoke(_layer, 0) else 1
		_at(2599)
		var wide: float = _layer.quad_rect(smoke).size.x * fill
		var circle: float = 2.0 * IsoProjection.ellipse_px(radius).x
		(
			assert_float(wide / circle)
			. override_failure_message("r%d: %.1f px of %.1f" % [radius, wide, circle])
			. is_between(0.9, 1.1)
		)
	_runner.snapshot.tick += 60
	_now_ms = 0
	_tick_with(Rig.died(AT, _type(&"light_tank")))
	_at(2599)
	var death: float = _layer.quad_rect(0).size.x * fill
	assert_float(death / EffectsLayer.BURST_PX).is_between(0.9, 1.1)
	_runner.snapshot.tick += 60
	_now_ms = 0
	_tick_with(Rig.impact(AT, _weapon(&"tank_cannon"), 3, 7))
	_at(1599)
	assert_float(_layer.quad_rect(0).size.x * _late_fill(DUST) / 80.0).is_between(0.9, 1.1)


## The mean visible width of frames 12 to 15 of strip `kind` as a share of the cell: the opaque
## extent, alpha above 32 of 255, read from the strip's own image.
func _late_fill(kind: StringName) -> float:
	var image: Image = (load(FxRegions.path(kind)) as Texture2D).get_image()
	var total: float = 0.0
	for frame: int in range(12, FxRegions.FRAMES):
		var first: int = FxRegions.CELL
		var last: int = -1
		for x: int in FxRegions.CELL:
			for y: int in FxRegions.CELL:
				if image.get_pixel(frame * FxRegions.CELL + x, y).a8 > 32:
					first = mini(first, x)
					last = maxi(last, x)
		total += float(last - first + 1) / float(FxRegions.CELL)
	return total / float(FxRegions.FRAMES - 12)


func test_the_lifetimes_are_the_flipbooks_in_data_and_in_the_layer() -> void:
	var settings: LifeSettings = load(LIFE) as LifeSettings
	assert_int(settings.impact_life_ms).is_equal(500)
	assert_int(settings.blast_life_ms).is_equal(1400)
	assert_int(settings.impact_hold_ms).is_equal(0)
	assert_int(settings.blast_hold_ms).is_equal(300)
	assert_int(_layer.hold_ms(EffectsLayer.Kind.PUFF)).is_equal(0)
	assert_int(_layer.hold_ms(EffectsLayer.Kind.BURST)).is_equal(300)
	assert_int(_layer.lifetime_ms(EffectsLayer.Kind.PUFF)).is_equal(500)
	assert_int(_layer.lifetime_ms(EffectsLayer.Kind.BURST)).is_equal(1400)
	assert_int(_layer.lifetime_ms(EffectsLayer.Kind.FLASH)).is_equal(100)  # The rest are STYLE.md's.
	assert_int(_layer.lifetime_ms(EffectsLayer.Kind.FADE)).is_equal(700)
	_tick_with(Rig.died(AT, _type(&"light_tank")))
	_at(1399)
	assert_int(_layer.active_count()).is_equal(1)
	_at(1400)
	assert_int(_layer.active_count()).is_equal(0)


func test_reduced_effects_keep_the_smoke_and_the_dust() -> void:
	_layer.life = (load(LIFE) as LifeSettings).duplicate()
	_layer.life.reduced = true
	_tick_with(Rig.impact(AT, _weapon(&"tank_cannon"), 3, 7, 1000))
	assert_int(_layer.quad_count()).is_equal(2)
	var smokes: int = 0
	var dusts: int = 0
	for index: int in _layer.quad_count():
		smokes += int(Rig.is_smoke(_layer, index))
		dusts += int(Rig.is_dust(_layer, index))
	assert_int(smokes).is_equal(1)
	assert_int(dusts).is_equal(1)
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_tick_with(Rig.died(AT, _type(&"light_tank")))
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()
	_at(1300)
	assert_bool(Rig.is_smoke(_layer, 0)).is_true()  # And it plays its whole life.


func test_the_draw_reads_the_cell_of_the_plan_from_the_page() -> void:
	var page: FxPage = FxPage.shared()
	_tick_with(Rig.died(AT, _type(&"light_tank")))
	_at(700)
	var cell: Rect2 = _layer._cell(EffectsLayer.REGION_SMOKE, 0)
	assert_that(cell).is_equal(page.frame_region(SMOKE, 8))
	_at(0)
	assert_that(_layer._cell(EffectsLayer.REGION_SMOKE, 0)).is_equal(page.frame_region(SMOKE, 0))
	# A shell's dust reads its own strip, not the smoke's.
	_runner.snapshot.tick += 60  # 4 s of match time: the burst is gone.
	_now_ms = 0
	_tick_with(Rig.impact(AT, _weapon(&"tank_cannon"), 3, 7))
	_at(250)
	assert_bool(Rig.is_dust(_layer, 0)).is_true()
	assert_that(_layer._cell(EffectsLayer.REGION_DUST, 0)).is_equal(page.frame_region(DUST, 8))
	assert_that(_layer._cell(EffectsLayer.REGION_DUST, 0)).is_not_equal(page.frame_region(SMOKE, 8))


## The bound test (plan row P765): the ring holds the 1800 ticks of fighting of perf_bases,
## perf_air and perf_arena with the flipbook lifetimes, so no live effect is overwritten by a newer
## one. The ring is a FIFO and lifetimes differ (a flash 100 ms, a burst 1400 since P894), so a
## live burst is
## lost when `capacity` newer effects are born within its life. Counted in slots and match time,
## never in wall time. A failure says to raise `capacity`.
func test_the_ring_never_overwrites_a_live_effect_in_the_three_arenas() -> void:
	for path: String in ARENAS:
		var played: Vector2i = _play_arena(path, _layer.capacity)
		(
			assert_int(played.y)
			. override_failure_message(
				"%s: %d live effects overwritten (peak alive %d)" % [path, played.y, played.x]
			)
			. is_equal(0)
		)
		assert_int(played.x).override_failure_message(path).is_greater(0)


## The arena `path` for `ARENA_TICKS` ticks through an EffectsLayer of `slots` slots: the peak of
## effects alive at once (x) and the number of live effects a newer one overwrote (y).
func _play_arena(path: String, slots: int) -> Vector2i:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = load(path) as ScenarioDef
	runner.start()
	var layer: EffectsLayer = auto_free(EffectsLayer.new())
	layer.capacity = slots
	layer.runner = runner
	layer.reveal_enemies = true
	add_child(layer)
	layer.set_process(false)
	var overwritten: int = 0
	var peak: int = 0
	for _tick: int in ARENA_TICKS:
		var head: int = layer._head
		var free: int = layer._size - layer._count
		var born: PackedInt64Array = layer._born.duplicate()
		var kinds: PackedInt32Array = layer._kind.duplicate()
		runner.run_ticks(1)
		var now: int = int(LifeClock.tick_ms(runner.snapshot.tick))
		# The slots this tick took, from the old head round to the new one: past the free ones,
		# each held an effect, which is a live one if its lifetime had not run out.
		var taken: int = (layer._head - head + layer._size) % layer._size
		for step: int in range(free, taken):
			var slot: int = (head + step) % layer._size
			if now - born[slot] < layer.lifetime_ms(kinds[slot]):
				overwritten += 1
		peak = maxi(peak, layer.active_count())
	return Vector2i(peak, overwritten)


func _build(scenario: ScenarioDef) -> void:
	_now_ms = 0
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = scenario
	_runner.start()
	_layer = auto_free(EffectsLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true  # The effects are the subject, not the fog.
	# Match time (P752): effects are born at their tick's time; `_now_ms` counts from there.
	_layer.clock = func() -> int: return int(LifeClock.tick_ms(_runner.snapshot.tick)) + _now_ms
	add_child(_layer)
	_layer.set_process(false)


## Delivers `events` as the events of a tick, the way the runner does, then plans a frame.
func _tick_with(events: PackedInt32Array) -> void:
	_runner.snapshot.events = events
	_runner.ticked.emit(_runner.snapshot.tick)
	_layer._process(0.0)


## The effects of the last tick `age` ms after they were born, planned.
func _at(age: int) -> void:
	_now_ms = age
	_layer._process(0.0)


func _weapon(weapon_id: StringName) -> int:
	return _runner.snapshot.weapon_ids.find(weapon_id)


func _type(type_id: StringName) -> int:
	return _runner.snapshot.type_ids.find(type_id)
