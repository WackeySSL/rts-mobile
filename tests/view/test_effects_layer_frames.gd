extends GdUnitTestSuite
## EffectsLayer from the runner's side (plan P44b, ADR 0012 section 3): that every tick's events
## are read once when a frame plays several catch-up ticks, that a frame paints its plan and stops
## painting it when the last effect is gone, that frames make no object, that a record the tables
## do not know draws something sane, and the layer's place in the main scene (z 50, after the
## health bars, before the markers). The events themselves are in test_effects_layer.gd and the
## look in time in test_effects_layer_curves.gd (gdlint allows 20 public methods per file).

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const Rig: GDScript = preload("res://tests/view/support/effects_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const MAIN_SCENE: String = "res://scenes/main.tscn"
const BASE_SIZE: Vector2i = ScreenSizes.LANDSCAPE[0]
const SCRIPT_PATH: String = "res://game/view/EffectsLayer.gd"
## What runs every frame or every tick, and the calls that make or grow an array or a container.
const FRAME_PATH: Array[String] = [
	"_process",
	"_plan",
	"_paint_coded",
	"_plan_effect",
	"_add_line",
	"_add_quad",
	"_draw",
	"_on_ticked",
	"_add_shot",
	"_add_impact",
	"_add_death",
	"_push",
	"_follow_match",
	"_empty",
	"_add_flipbook",
	"_cell",
	"flipbook_frame",
	"hold_ms",
	"lifetime_ms",
	"_plan_muzzle",
	"_plan_impact_flash",
	"_add_launch_puff",
]
const ALLOCATING: Array[String] = [
	"Array(",
	".new(",
	".append",
	".push_back(",
	".resize(",
	".duplicate(",
	".map(",
	".filter(",
	"func(",
	"{",
	"[]",  # An array made empty, or a literal, in any place an expression can stand.
	"= [",
	"([",
	", [",
	"return [",
	" in [",
	": Array",  # A local or a parameter that holds an array: there is no reason for one here.
	"Array[",
]

var _window_size_before: Vector2i
var _now_ms: int = 0
var _runner: MatchRunner
var _layer: EffectsLayer
## What each tick the runner plays should have given the layer, and the tick numbers it played.
var _expected: Array[int] = []
var _ticks: Array[int] = []


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	_now_ms = 0
	_expected.clear()
	_ticks.clear()
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Rig.battle()
	_runner.start()
	_layer = _make_layer(128)


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()


func test_a_frame_that_plays_four_ticks_gives_the_layer_every_ticks_events_once() -> void:
	# The runner publishes a tick and emits ticked before it plays the next, so the snapshot that
	# a handler reads is that tick's. The ring is big enough for the match and the clock stands
	# still, so every effect that is born stays alive: they add up to what the events held.
	_layer = _make_layer(4096)
	_layer.clock = func() -> int: return 0  # Before every birth: an age clamps at 0.
	_runner.ticked.connect(_note_tick)
	var busy_frames: int = 0
	var total: int = 0
	for _frame: int in 40:
		var before: int = _expected.size()
		_runner._process(4.0 / 15.0)  # Four ticks, the most a frame plays.
		assert_int(_expected.size() - before).is_equal(4)
		var busy_ticks: int = 0
		for index: int in range(before, _expected.size()):
			total += _expected[index]
			busy_ticks += int(_expected[index] > 0)
		busy_frames += int(busy_ticks >= 2)
		assert_int(_layer.active_count()).is_equal(total)
	assert_int(_ticks[0]).is_equal(1)
	assert_int(_ticks[159]).is_equal(160)
	assert_int(busy_frames).is_greater(5)  # Many frames held events of more than one tick.
	assert_int(total).is_greater(100)


func test_run_ticks_gives_the_layer_every_ticks_events_once_too() -> void:
	_layer = _make_layer(4096)
	_layer.clock = func() -> int: return 0  # Before every birth: an age clamps at 0.
	_runner.ticked.connect(_note_tick)
	_runner.run_ticks(160)
	assert_int(_expected.size()).is_equal(160)
	assert_int(_layer.active_count()).is_equal(_expected.reduce(_sum, 0))
	_layer._process(0.0)  # A frame reads no events: it plans what the ticks left.
	assert_int(_layer.line_count() + _layer.quad_count()).is_greater(0)
	assert_int(_layer.active_count()).is_equal(_expected.reduce(_sum, 0))


func test_each_ticks_effects_are_born_at_the_match_time_of_their_own_tick() -> void:
	# P752: a frame that plays several ticks emits ticked once per tick, and each tick's effects are
	# born at that tick's match time (`LifeClock.tick_ms`), whatever the clock reads then: the
	# earlier tick is the older by a tick, 66 ms at 15 Hz.
	var cannon: int = _weapon(&"tank_cannon")
	_runner.snapshot.tick = 30
	_now_ms = 500  # Read at no birth.
	_deliver(Rig.shot(Vector2i(5000, 5000), Vector2i(9000, 5000), cannon))
	_runner.snapshot.tick = 31
	_deliver(Rig.shot(Vector2i(5000, 6000), Vector2i(9000, 6000), cannon))
	assert_int(_layer._born[0]).is_equal(2000)
	assert_int(_layer._born[1]).is_equal(int(LifeClock.tick_ms(31)))
	_now_ms = 0
	_layer._process(0.0)
	assert_int(_layer.flashes.count()).is_equal(4)  # Oldest first: a halo and a core each.
	# The cores carry the curve itself (alpha bytes): 66 ms is 26 in the fade.
	assert_float(_layer.flashes.code(1).a).is_equal_approx(34.0 / 60.0, 0.003)
	assert_float(_layer.flashes.code(3).a).is_equal_approx(1.0, 0.003)  # Born this tick.


func test_the_default_clock_is_match_time_so_a_pause_freezes_a_flash() -> void:
	# P752: the layer's own clock is `LifeClock.ms` of the published tick and the runner's alpha,
	# not the frame clock: frames without ticks (a pause, the app in the background) age nothing.
	var layer: EffectsLayer = auto_free(EffectsLayer.new())  # Its clock is left at the default.
	layer.runner = _runner
	add_child(layer)
	layer.set_process(false)
	_runner.snapshot.tick = 45
	_runner._micro_ticks = 0
	_deliver(Rig.shot(Vector2i(5000, 5000), Vector2i(9000, 5000), _weapon(&"tank_cannon")))
	assert_int(layer._born[0]).is_equal(3000)  # The tick's ms, not a frame time or a count.
	_runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK  # Alpha 1: one tick, 66 ms, on.
	OS.delay_msec(150)  # The frame clock runs past a flash's 100 ms; match time does not.
	layer._process(0.0)
	assert_int(layer.active_count()).is_equal(1)
	assert_int(layer.flashes.count()).is_equal(2)
	_runner.snapshot.tick = 46  # And then the match moves on: 133 ms.
	layer._process(0.0)
	assert_int(layer.active_count()).is_equal(0)
	assert_int(layer.flashes.count()).is_equal(0)


func test_draw_paints_the_plan_and_paints_nothing_once_the_last_effect_is_gone() -> void:
	await await_idle_frame()
	assert_int(_layer.drawn_quads()).is_equal(0)
	_deliver(Rig.shot(Vector2i(5000, 5000), Vector2i(9000, 5000), _weapon(&"rifle")))
	_deliver(Rig.impact(Vector2i(6000, 6000), _weapon(&"tank_cannon")))
	_layer._process(0.0)
	await await_idle_frame()
	assert_int(_layer.drawn_lines()).is_equal(2)
	assert_int(_layer.drawn_quads()).is_equal(1)  # The puff; the flashes are shader quads (P888).
	assert_int(_layer.flashes.drawn()).is_equal(4)  # The muzzle flash and the impact flash.
	_now_ms = 120  # The tracer and the flashes are gone, the puff is not.
	_layer._process(0.0)
	await await_idle_frame()
	assert_int(_layer.drawn_lines()).is_equal(0)
	assert_int(_layer.drawn_quads()).is_equal(1)
	assert_int(_layer.flashes.drawn()).is_equal(0)  # The frame that clears them redraws too.
	_now_ms = 1600  # The last one goes: a frame with nothing planned redraws too.
	_layer._process(0.0)
	await await_idle_frame()
	assert_int(_layer.drawn_lines() + _layer.drawn_quads()).is_equal(0)
	_deliver(Rig.died(Vector2i(5000, 5000), _type(&"light_tank")))  # And an effect can come back.
	_layer._process(0.0)
	await await_idle_frame()
	assert_int(_layer.drawn_quads()).is_equal(1)


func test_frames_that_make_and_expire_effects_leave_no_objects_behind() -> void:
	var events: Array[PackedInt32Array] = [
		Rig.shot(Vector2i(5000, 5000), Vector2i(9000, 5000), _weapon(&"rifle")),
		Rig.shot(Vector2i(5000, 5000), Vector2i(5000, 9000), _weapon(&"tank_cannon")),
		Rig.impact(Vector2i(6000, 6000), _weapon(&"rocket")),
		Rig.died(Vector2i(7000, 7000), _type(&"light_tank")),
		Rig.died(Vector2i(7000, 7000), _type(&"rifle_squad")),
	]
	for index: int in 20:  # Warm up: the first frames may make the engine's own objects.
		_runner.snapshot.tick += 1
		_deliver(events[index % events.size()])
		_layer._process(0.0)
	var before: int = roundi(Performance.get_monitor(Performance.OBJECT_COUNT))
	for index: int in 400:  # More effects than the ring holds, and many of them expire.
		_runner.snapshot.tick += 1
		_deliver(events[index % events.size()])
		_layer._process(0.0)
	var after_frames: int = roundi(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_int(after_frames).is_equal(before)
	assert_int(_layer.active_count()).is_greater(0)


func test_the_frame_path_makes_no_array_and_grows_none() -> void:
	# The object count above cannot see an array: Packed arrays, Arrays and Dictionaries are no
	# Objects. So the functions that run every frame or tick may not name a call that makes,
	# resizes or grows one, nor write an array literal or an Array local; the ring made its arrays
	# once, in `_make_ring`.
	for func_name: String in FRAME_PATH:
		var code: String = _code_of(func_name)
		assert_int(code.count("\n")).is_greater(1)  # The function and not its first line alone.
		for token: String in ALLOCATING:
			var note: String = "%s makes an array or grows one with %s" % [func_name, token]
			assert_bool(code.contains(token)).override_failure_message(note).is_false()


func test_draw_hands_every_field_of_the_plan_to_its_draw_call() -> void:
	# Pixels cannot be read headless, so this step is pinned in the source, spaces aside: a line is
	# painted from its two ends in its colour and width, a quad into its rect from its region with
	# its alpha as the tint. A tint without the alpha, a region fixed in the call, a white line or
	# a line that ends where it starts would each change this text.
	var code: String = _code_of("_draw").replace(" ", "").replace("\t", "").replace("\n", "")
	var line_args: String = "line_from(index),line_to(index),line_color(index),line_width(index),true"
	var quad_args: String = "page,quad_rect(index),region,tint"
	assert_str(code).contains("draw_line(" + line_args + ")")
	assert_str(code).contains("draw_texture_rect_region(" + quad_args + ")")
	assert_str(code).contains("_cell(which,index)")  # A flipbook quad's cell of its own strip.
	assert_str(code).contains("varpage:Texture2D=_page.texture()")  # Read once per frame.
	assert_str(code).contains("vartint:Color=Color(1.0,1.0,1.0,_quad_alpha[index])")


func test_records_the_tables_do_not_know_draw_something_sane_and_other_kinds_nothing() -> void:
	# A weapon past the snapshot's tables gets the default flash 13 px from its shooter and no
	# tracer, dust of the default size on its landing point at the default muzzle height of 14 px,
	# and a type past them bursts smoke whose base is on the ground point. A SPAWNED record, or one
	# of no kind, is ignored.
	var at: Vector2i = Vector2i(5000, 5000)
	var ground: Vector2 = IsoProjection.ground_to_px(at.x, at.y)
	var shooter: Vector2 = ground - Vector2(0.0, 14.0)
	for weapon: int in [99, -1]:
		_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
		_now_ms = 0
		_deliver(Rig.shot(at, Vector2i(9000, 5000), weapon))
		_layer._process(0.0)
		assert_int(_layer.line_count()).is_equal(0)
		assert_int(_layer.quad_count()).is_equal(0)
		assert_int(_layer.flashes.count()).is_equal(2)
		assert_float(_layer.flashes.rect(0).size.x).is_equal_approx(
			24.0 * _layer.life.muzzle_halo.x, 0.001
		)
		var back: float = _layer.life.muzzle_back_default_px  # No row: the default.
		var muzzle: Vector2 = _layer.flashes.origin(1)  # The core's base, on the barrel tip.
		assert_float(muzzle.distance_to(shooter)).is_equal_approx(13.0 - back, 0.001)
		var towards: Vector2 = IsoProjection.ground_to_px(9000, 5000) - ground
		var offset: Vector2 = muzzle - shooter
		assert_vector(offset).is_equal_approx(
			towards.normalized() * (13.0 - back), Vector2(0.001, 0.001)
		)
		_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
		_now_ms = 0
		_deliver(Rig.impact(at, weapon))
		_layer._process(0.0)
		assert_bool(Rig.is_dust(_layer, 0)).is_true()
		assert_float(Rig.target_width(_layer, 0)).is_equal_approx(80.0, 0.001)
		assert_vector(Rig.base_of(_layer, 0)).is_equal_approx(ground, Vector2(0.001, 0.001))
	for type_index: int in [99, -1]:
		_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
		_now_ms = 0
		_deliver(Rig.died(at, type_index))
		_layer._process(0.0)
		assert_bool(Rig.is_smoke(_layer, 0)).is_true()
		assert_vector(Rig.base_of(_layer, 0)).is_equal_approx(ground, Vector2(0.001, 0.001))
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_deliver(
		PackedInt32Array([World.Event.SPAWNED, 1, 5000, 5000, 0, 1, 0, 0, 0, 1, 2, 3, 0, 0, 0, 0])
	)
	_layer._process(0.0)
	assert_int(_layer.active_count()).is_equal(0)
	_deliver(PackedInt32Array())  # A tick without events adds nothing.
	_layer._process(0.0)
	assert_int(_layer.active_count()).is_equal(0)


func test_a_weapon_of_minus_one_is_no_hitscan_weapon_even_when_the_last_one_is() -> void:
	# GDScript counts a negative index from the end of an array, so without the check on the
	# weapon, -1 would read the last row of the speed column. Make that row a hitscan weapon.
	var last: int = _runner.snapshot.weapon_projectile_speed.size() - 1
	_runner.snapshot.weapon_projectile_speed[last] = 0
	var at: Vector2i = Vector2i(5000, 5000)
	_deliver(Rig.shot(at, Vector2i(9000, 5000), last))
	_layer._process(0.0)
	assert_int(_layer.line_count()).is_equal(2)  # The fixture does what it says: a tracer.
	_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
	_now_ms = 0
	_deliver(Rig.shot(at, Vector2i(9000, 5000), -1))
	_layer._process(0.0)
	assert_int(_layer.line_count()).is_equal(0)
	assert_int(_layer.quad_count()).is_equal(0)  # No tracer; its flash is two shader quads.


func test_a_layer_without_a_runner_or_before_its_match_plans_nothing_and_raises_nothing() -> void:
	var bare: EffectsLayer = auto_free(EffectsLayer.new())
	add_child(bare)
	bare._process(0.0)
	assert_int(bare.active_count()).is_equal(0)
	var idle: MatchRunner = auto_free(MatchRunner.new())  # No scenario run: no snapshot yet.
	var waiting: EffectsLayer = auto_free(EffectsLayer.new())
	waiting.runner = idle
	add_child(waiting)
	waiting._process(0.0)
	assert_int(waiting.line_count() + waiting.quad_count()).is_equal(0)


func test_the_main_scene_has_the_layer_at_z_50_between_the_health_bars_and_the_markers() -> void:
	get_window().size = BASE_SIZE
	await await_idle_frame()
	var main: Node2D = auto_free((load(MAIN_SCENE) as PackedScene).instantiate())
	add_child(main)
	await await_idle_frame()
	var runner: MatchRunner = main.get_node("MatchRunner")
	runner.paused = true
	var layer: EffectsLayer = main.get_node("EffectsLayer")
	layer.reveal_enemies = true  # Tile (5, 5) is in the dark at the start of the match.
	assert_int(layer.z_index).is_equal(50)  # ADR 0023 section 2.
	assert_bool(layer.z_as_relative).is_false()
	assert_object(layer.runner).is_same(runner)
	assert_int(layer.capacity).is_equal(384)
	# The fog lies on the ground at z 4, under every effect, so it cannot cover a tracer: the layer
	# clips one with a single end seen itself (ADR 0023 section 2, test_fog_hiding.gd).
	var fog: Node2D = main.get_node("FogLayer")
	assert_bool(fog.z_as_relative).is_false()
	assert_int(fog.z_index).is_less(layer.z_index)
	var order: Array[StringName] = []
	for child: Node in main.get_children():
		order.append(child.name)
	assert_int(order.find(&"EffectsLayer")).is_greater(order.find(&"HealthBarLayer"))
	assert_int(order.find(&"EffectsLayer")).is_less(order.find(&"MarkerLayer"))
	if order.has(&"ProjectileLayer"):  # P44a's layer, z 40, comes first.
		assert_int(order.find(&"EffectsLayer")).is_greater(order.find(&"ProjectileLayer"))
	# And it takes the events of the runner's ticks: this scene has tanks only.
	var cannon: int = runner.snapshot.weapon_ids.find(&"tank_cannon")
	runner.snapshot.events = Rig.shot(Vector2i(5000, 5000), Vector2i(9000, 5000), cannon)
	runner.ticked.emit(runner.snapshot.tick)
	assert_int(layer.active_count()).is_equal(1)
	layer._process(0.0)
	assert_int(layer.flashes.count()).is_equal(2)
	assert_int(layer.line_count()).is_equal(0)


## An EffectsLayer of `slots` ring slots on the fake clock, out of the frame loop. The old one goes.
func _make_layer(slots: int) -> EffectsLayer:
	if is_instance_valid(_layer):
		_layer.free()
	var layer: EffectsLayer = auto_free(EffectsLayer.new())
	layer.capacity = slots
	layer.runner = _runner
	# Match time (P752): effects are born at their tick's time; `_now_ms` counts from there.
	layer.clock = func() -> int: return int(LifeClock.tick_ms(_runner.snapshot.tick)) + _now_ms
	add_child(layer)
	layer.set_process(false)
	return layer


## Delivers `events` as the events of a tick, the way the runner does.
func _deliver(events: PackedInt32Array) -> void:
	_runner.snapshot.events = events
	_runner.ticked.emit(_runner.snapshot.tick)


## Notes the tick just published and how many effects its events make: a flash for a SHOT and
## a tracer too for a hitscan weapon, a puff for an IMPACT and a burst or fade for a DIED.
func _note_tick(tick: int) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var effects: int = 0
	for at: int in range(0, snap.events.size(), World.EVENT_STRIDE):
		var kind: int = snap.events[at]
		if kind == World.Event.SHOT:
			var hitscan: bool = snap.weapon_projectile_speed[snap.events[at + 5]] == 0
			effects += 2 if hitscan else 1
			var weapon_id: StringName = snap.weapon_ids[snap.events[at + 5]]
			effects += int(_layer.life.launch_px.has(weapon_id))  # A missile's launch puff.
		elif kind == World.Event.IMPACT:
			effects += 2  # The dust and its flash (P888).
		elif kind == World.Event.DIED:
			effects += 1
	_expected.append(effects)
	_ticks.append(tick)


## The code of the function `func_name` of EffectsLayer.gd, without its comments.
func _code_of(func_name: String) -> String:
	var source: String = FileAccess.get_file_as_string(SCRIPT_PATH)
	var start: int = source.find("func %s(" % func_name)
	assert_int(start).is_greater_equal(0)
	var end: int = source.find("\n\n\n", start)  # Two blank lines end a function (gdformat).
	if end < 0:
		end = source.length()  # The last one.
	var code: String = ""
	for line: String in source.substr(start, end - start).split("\n"):
		code += line.get_slice("#", 0) + "\n"  # Words in a comment make nothing.
	return code


func _sum(total: int, value: int) -> int:
	return total + value


func _weapon(weapon_id: StringName) -> int:
	return _runner.snapshot.weapon_ids.find(weapon_id)


func _type(type_id: StringName) -> int:
	return _runner.snapshot.type_ids.find(type_id)
