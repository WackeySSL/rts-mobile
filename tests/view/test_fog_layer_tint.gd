extends GdUnitTestSuite
## The colour of the fog (P215, ADR 0035 section 1): every texel carries `fog_rgb` in the colour
## bytes in all three states, and the alpha stays what ADR 0010 section 2 gives (255 never seen,
## `explored_alpha` explored, 0 visible). On controls_test (Rig); the runner is not in the tree.

const Rig: GDScript = preload("res://tests/view/support/fog_rig.gd")
const MAX_LUMINANCE: int = 40  ## ADR 0035 section 1.

var _runner: MatchRunner
var _fog: FogLayer


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Rig.scenario(1)
	_runner.start()
	_fog = auto_free(FogLayer.new())
	_fog.runner = _runner
	add_child(_fog)
	_fog.set_process(false)


func after_test() -> void:
	CommandQueue.clear()


func test_every_texel_carries_fog_rgb_in_all_three_states_and_the_alpha_is_unchanged() -> void:
	assert_that(_fog.fog_rgb).is_equal(Color("1B2430"))
	assert_int(int(Rig.FOG_RGB.get_luminance() * 255.0)).is_less(MAX_LUMINANCE)
	var all_blue: PackedInt32Array = PackedInt32Array(range(1, 31))
	CommandQueue.submit(Command.move(1, all_blue, 24000, 21500))
	_runner.run_ticks(60)  # Visible, explored and not seen, and never seen all exist by now.
	var image: Image = _fog.image()
	var alphas: Dictionary[int, bool] = {}
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			assert_array([pixel.r8, pixel.g8, pixel.b8]).is_equal([0x1B, 0x24, 0x30])
			alphas[pixel.a8] = true
	assert_array(alphas.keys()).contains_exactly_in_any_order([0, Rig.EXPLORED, 255])
	assert_array(Rig.mismatches(image, _runner.snapshot.fog, 1)).is_empty()


func test_a_new_fog_rgb_is_written_at_the_next_rebuild() -> void:
	_fog.fog_rgb = Color("102030")
	_runner.start()  # A new match: a rebuild.
	_fog._process(0.0)
	var pixel: Color = _fog.image().get_pixel(47, 47)
	assert_array([pixel.r8, pixel.g8, pixel.b8, pixel.a8]).is_equal([0x10, 0x20, 0x30, 255])
