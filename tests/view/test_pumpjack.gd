extends GdUnitTestSuite
## The oil field's pumpjack (P830, STYLE.md "Fields", Michael 2026-11-30): its frames on the
## ground's page, and its nod. The nod runs on match time (`FieldLayer.animate` takes
## `LifeClock.ms`, so a paused match shows one frame), each pumpjack from a phase of its own
## (`LifeClock.pick` of its cell), one frame every `life.pumpjack_frame_ms`; it stands still when
## its field holds no oil and under `life.reduced`, and a region is written only when the frame
## changes, with nothing allocated on the way. The fixture map is
## tests/view/support/ground_rig.gd's.

const Rig: GDScript = preload("res://tests/view/support/ground_rig.gd")
const SourceScan: GDScript = preload("res://tests/view/support/source_scan.gd")
const FIELD_LAYER: String = "res://game/view/FieldLayer.gd"
const FIELDS_DIR: String = "res://assets/art/svg/fields/"
const ALLOCATING: Array[String] = [
	"Array(", ".new(", ".append", ".push_back(", ".resize(", ".duplicate(", "{}", "[]", "load("
]

var _runner: MatchRunner
var _ground: GroundLayer
var _fields: FieldLayer
var _life: LifeSettings


func before_test() -> void:
	_build()


func after_test() -> void:
	CommandQueue.clear()


func test_the_twelve_frames_and_the_shadow_share_one_canvas_and_the_pads_anchor() -> void:
	assert_int(GroundAtlas.PUMPJACK_FRAMES).is_equal(12)
	var size: Vector2i = _ground.atlas().region(GroundAtlas.pumpjack_frame(0)).size
	assert_that(size).is_equal(Vector2i(53, 58))  # 106 x 116 at 2x, imported at 0.5.
	for frame: int in GroundAtlas.PUMPJACK_FRAMES:
		var key: StringName = GroundAtlas.pumpjack_frame(frame)
		assert_str(String(key)).is_equal("pumpjack_f%02d" % frame)
		assert_bool(FileAccess.file_exists(FIELDS_DIR + String(key) + ".svg")).is_true()
		assert_that(GroundAtlas.ANCHORS[key]).is_equal(GroundAtlas.PUMPJACK_ANCHOR)
		assert_that(_ground.atlas().region(key).size).is_equal(size)
	var shadow: Vector2i = _ground.atlas().region(GroundAtlas.PUMPJACK_SHADOW).size
	assert_that(shadow).is_equal(Vector2i(75, 34))  # 150 x 68 at 2x.
	# The nod moves the picture: no two neighbouring frames are the same image.
	var page: Image = _ground.atlas().image()
	for frame: int in GroundAtlas.PUMPJACK_FRAMES:
		var here: Image = page.get_region(_ground.atlas().region(GroundAtlas.pumpjack_frame(frame)))
		var next_key: StringName = GroundAtlas.pumpjack_frame((frame + 1) % 12)
		var next: Image = page.get_region(_ground.atlas().region(next_key))
		assert_that(here.get_data()).is_not_equal(next.get_data())


func test_each_pumpjack_shows_its_phase_plus_one_frame_per_step_of_match_time() -> void:
	var frame_ms: int = _life.pumpjack_frame_ms
	assert_int(frame_ms).is_equal(400)  # 12 x 400 ms: one slow nod in 4.8 s (Michael).
	var phases: Array[int] = []
	for at: int in 3:
		phases.append(LifeClock.pick(Rig.WELLHEADS[at], FieldLayer.PHASE_SALT, 12))
	assert_bool(phases[0] == phases[1] and phases[1] == phases[2]).is_false()  # Out of step.
	for step: int in [0, 1, 5, 11, 12, 29]:
		_fields.animate(float(step * frame_ms) + 0.5 * frame_ms)
		for at: int in 3:
			var want: int = (step + phases[at]) % 12
			assert_int(_fields.jack_frames()[at]).is_equal(want)
			var body: Sprite2D = _body(at)
			var region: Rect2 = Rect2(_ground.atlas().region(GroundAtlas.pumpjack_frame(want)))
			assert_that(body.region_rect).is_equal(region)


func test_the_same_match_time_writes_nothing_so_a_paused_match_stands_still() -> void:
	_fields.animate(4000.0)
	var writes: int = _fields.jack_write_count()
	var shown: PackedInt32Array = _fields.jack_frames().duplicate()
	for _i: int in 5:  # A paused match: the snapshot and the alpha stay, so the clock does.
		_fields.animate(4000.0)
	assert_int(_fields.jack_write_count()).is_equal(writes)
	assert_array(Array(_fields.jack_frames())).is_equal(Array(shown))
	# Within one frame's time nothing is written either; the next frame writes once each.
	_fields.animate(4000.0 + _life.pumpjack_frame_ms - 1.0)
	assert_int(_fields.jack_write_count()).is_equal(writes)
	_fields.animate(4000.0 + _life.pumpjack_frame_ms)
	assert_int(_fields.jack_write_count()).is_equal(writes + 3)
	# The layer reads match time only: no clock of its own.
	var code: String = FileAccess.get_file_as_string(FIELD_LAYER)
	for clock: String in ["Time.", "OS.get_ticks", "_process(", "delta"]:
		assert_bool(code.contains(clock)).override_failure_message(clock).is_false()


func test_the_layer_reads_its_time_from_the_runners_match_clock() -> void:
	var code: String = SourceScan.function("res://game/view/GroundLayer.gd", "_sync")
	assert_str(code).contains("_fields.animate(LifeClock.ms(snap, runner.alpha()))")


func test_a_field_with_no_oil_left_stands_still_and_the_others_nod_on() -> void:
	_fields.animate(0.0)
	var before: PackedInt32Array = _fields.jack_frames().duplicate()
	await _set_field(1, 0)  # Field 1, the lone cell, runs dry.
	for step: int in range(1, 7):
		_fields.animate(float(step * _life.pumpjack_frame_ms))
		assert_int(_fields.jack_frames()[1]).is_equal(before[1])
	assert_int(_fields.jack_frames()[0]).is_not_equal(before[0])
	assert_int(_fields.jack_frames()[2]).is_not_equal(before[2])
	await _set_field(1, 3)  # Oil again (a field fills up slowly): it nods on from its phase.
	_fields.animate(float(7 * _life.pumpjack_frame_ms))
	var phase: int = LifeClock.pick(Rig.WELLHEADS[1], FieldLayer.PHASE_SALT, 12)
	assert_int(_fields.jack_frames()[1]).is_equal((7 + phase) % 12)


func test_a_field_with_little_oil_left_still_nods() -> void:
	_fields.animate(0.0)
	var before: int = _fields.jack_frames()[1]
	await _set_field(1, 1)  # The dry stage tile, but oil is left: it nods (Michael: total 0).
	_fields.animate(float(_life.pumpjack_frame_ms))
	assert_int(_fields.jack_frames()[1]).is_not_equal(before)


func test_reduced_effects_keep_every_pumpjack_still() -> void:
	_life.reduced = true
	var writes: int = _fields.jack_write_count()
	var shown: PackedInt32Array = _fields.jack_frames().duplicate()
	for step: int in 12:
		_fields.animate(float(step * _life.pumpjack_frame_ms))
	assert_int(_fields.jack_write_count()).is_equal(writes)
	assert_array(Array(_fields.jack_frames())).is_equal(Array(shown))


func test_the_frame_path_allocates_nothing() -> void:
	var code: String = SourceScan.function(FIELD_LAYER, "animate")
	assert_int(code.count("\n")).is_greater(5)
	# The fallback load of the shared settings runs once, before the first frame; cut it out.
	var fallback: String = 'life = load("res://data/life_settings.tres") as LifeSettings'
	assert_str(code).contains(fallback)
	code = code.replace(fallback, "")
	for token: String in ALLOCATING:
		assert_bool(code.contains(token)).override_failure_message(token).is_false()


func _build() -> void:
	_runner = auto_free(Rig.runner(Rig.scenario()))
	_runner.run_ticks(1)
	_ground = auto_free(GroundLayer.new())
	_ground.runner = _runner
	_fields = _ground.get_node("Fields")
	_life = (load("res://data/life_settings.tres") as LifeSettings).duplicate()
	_fields.life = _life
	add_child(_ground)
	_ground.set_process(false)  # The test drives `animate` itself.
	await_idle_frame()
	_ground.call("_sync")


## The body sprite of oil field `at` (the bodies follow the three shadows).
func _body(at: int) -> Sprite2D:
	return _fields.get_node("Props").get_child(3 + at) as Sprite2D


## Puts `amount` into every cell of field `at`, plays a tick and brings the layer up to it.
func _set_field(at: int, amount: int) -> void:
	for index: int in Rig.FIELDS[at]:
		_runner.world.ore_amount[index] = amount
	_runner.run_ticks(1)
	await await_idle_frame()
	_fields.update(_runner.snapshot)
