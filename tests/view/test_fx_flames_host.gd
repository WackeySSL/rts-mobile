extends "res://tests/view/support/damage_fx_suite.gd"
## The hosts of the shader's flames (plan row P771, ADR 0059 section 2): `AirFx` paints the coded
## quads of its rings and its stack flare into its FxUber item (the material on), and under
## `life.reduced` (no material) draws the same kinds as their sprites in its own item. A real frame
## each way, on a burning building. Fixture: support/damage_fx_suite.gd.

const REDUCED_SOURCE: String = "res://game/view/AirFx.gd"


func before_test() -> void:
	_open([[1, 4, 4], [1, 12, 4], [1, 20, 4], [1, 4, 12]])


## Burns building 1 and plays a real frame at `START + 59`.
func _burning_frame() -> FxRing:
	_only(1)
	_hp(1, 10)
	_only(1)
	_run(START, START + 60)
	Rig.at(_runner, START + 59, 0.5)
	_air.set_process(true)  # The engine's own frame plans and draws, host and child.
	await await_idle_frame()
	_air.set_process(false)
	return _air.damage().ring


func test_a_frame_paints_the_flames_and_the_glow_into_the_material_item() -> void:
	var ring: FxRing = await _burning_frame()
	var uber: FxUber = _air._fx
	assert_object(uber.get_parent()).is_same(_air)
	assert_object(uber.material).is_not_null()
	assert_bool(ring.use_sprites).is_false()
	var coded: int = 0
	for index: int in ring.quad_count():
		coded += 1 if ring.coded_mode(ring.quad_kind(index)) != 0 else 0
	assert_int(coded).is_greater(1)
	assert_int(ring.drawn_coded()).is_equal(coded)
	# The sprites left in the host's batch are the others, never a coded kind twice.
	var sprites: int = 0
	for pass_of: int in FxRing.PASSES:
		sprites += ring.drawn(pass_of)
	assert_int(sprites + coded).is_equal(ring.quad_count())


func test_reduced_has_no_material_and_draws_the_coded_kinds_as_their_sprites() -> void:
	_life.reduced = true
	var ring: FxRing = await _burning_frame()
	assert_object((_air._fx as FxUber).material).is_null()
	assert_bool(ring.use_sprites).is_true()
	assert_int(ring.quad_count()).is_greater(3)  # Reduced keeps smoke, fire and glow (P148).
	var sprites: int = 0
	for pass_of: int in FxRing.PASSES:
		sprites += ring.drawn(pass_of)
	assert_int(sprites).is_equal(ring.quad_count())  # Every quad, the flames and the glow too.
	assert_int(ring.drawn_coded()).is_equal(0)
	# And back: the material returns and the coded kinds leave the host's batch.
	_life.reduced = false
	_air.set_process(true)
	await await_idle_frame()
	_air.set_process(false)
	assert_object((_air._fx as FxUber).material).is_not_null()
	assert_bool(ring.use_sprites).is_false()


func test_the_stack_flare_is_left_out_of_the_hosts_item_only_when_the_material_paints_it() -> void:
	var text: String = FileAccess.get_file_as_string(REDUCED_SOURCE)
	var draw: String = text.substr(text.find("func _draw()"), 900)
	assert_str(draw).contains("_quad_kind[index] == FLAME and not life.reduced")
	var paint: String = text.substr(text.find("func _paint_coded("), 900)
	assert_str(paint).contains("if life.reduced:")
	assert_str(paint).contains("ring.draw_coded(item, page)")


func test_the_uber_item_calls_its_painter_in_its_own_draw() -> void:
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var uber: FxUber = FxUber.attach(host)
	var calls: Array[int] = [0]
	uber.painter = func(item: CanvasItem) -> void: calls[0] += 1 if item == uber else 0
	uber.queue_redraw()
	await await_idle_frame()
	assert_int(calls[0]).is_greater(0)
	assert_int(uber.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_LINEAR)  # The UV cell.


func test_the_look_follows_the_life_settings_when_they_change() -> void:
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var uber: FxUber = FxUber.attach(host)
	var material: ShaderMaterial = uber.material as ShaderMaterial
	var warm: LifeSettings = LifeSettings.new()
	uber.follow(0.0, false, warm)
	assert_float(material.get_shader_parameter(&"flicker")).is_equal(warm.flame_flicker)
	var other: LifeSettings = LifeSettings.new()
	other.flame_flicker = 0.7
	other.flame_ramp = PackedColorArray(
		[Color(0, 0, 0), Color(0.1, 0, 0), Color(0.2, 0, 0), Color(0.3, 0, 0), Color(0.4, 0, 0)]
	)
	other.glow_color = Color(0.2, 0.4, 0.6)
	uber.follow(16.0, false, other)
	assert_float(material.get_shader_parameter(&"flicker")).is_equal(0.7)
	assert_that(material.get_shader_parameter(&"ramp4")).is_equal(Vector3(0.4, 0.0, 0.0))
	assert_that(material.get_shader_parameter(&"glow_color")).is_equal(Vector3(0.2, 0.4, 0.6))
