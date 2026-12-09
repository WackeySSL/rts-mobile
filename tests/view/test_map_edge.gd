extends GdUnitTestSuite
## What MapEdge draws (plan P216, ADR 0035 section 2, assets/art/STYLE.md "Map edge"): one picture
## of the map and a 4-tile skirt, made once per match. The mist share is 35 % at the edge, 85 % two
## tiles out and the off-map colour four tiles out; inside, the veil is 35 % at the edge and nothing
## two tiles in. Read from `MapEdge.image()`, never from the texture. On controls_test: 48 x 48.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/view/support/fog_rig.gd")
const MAIN_SCENE: String = "res://scenes/main.tscn"
const PERF_ARENA: String = "res://scenes/dev/perf_arena.tscn"
const TPT: int = MapEdge.TEXELS_PER_TILE
const SKIRT: int = 4
const CLOSE: int = 2  ## Colour bytes of rounding.

var _runner: MatchRunner
var _edge: MapEdge


func before_test() -> void:
	MenuRig.begin()
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Rig.scenario(1)
	_runner.start()
	_edge = auto_free(MapEdge.new())
	_edge.runner = _runner
	add_child(_edge)
	_edge.set_process(false)


func after_test() -> void:
	MenuRig.end()
	CommandQueue.clear()


## The texel on tile coordinates (`c`, `r`) (centres lie on multiples of 1/TPT), as the picture
## holds it.
func _at(c: float, r: float) -> Color:
	return _edge.image().get_pixel(roundi((c + SKIRT) * TPT), roundi((r + SKIRT) * TPT))


func _ground_at_edge(cell_c: int, cell_r: int) -> Color:
	var snap: MatchSnapshot = _runner.snapshot
	return TerrainPalette.colour(snap.terrain_ids[snap.terrain[cell_r * snap.map_cols + cell_c]])


func test_the_picture_spans_the_map_and_the_skirt() -> void:
	var size: int = (Rig.COLS + 2 * SKIRT) * TPT + 1
	assert_that(_edge.image().get_size()).is_equal(Vector2i(size, size))


func test_inside_the_veil_is_the_edge_colour_whose_alpha_falls_from_1_to_0_in_two_tiles() -> void:
	# Same RGB on both sides of the edge, so linear filtering cannot dip darker than either side;
	# only the alpha falls, so the mist share is 35 % at the edge and 0 two tiles in.
	var edge: Color = _at(0.0, 20.5)
	assert_float(edge.a).is_equal(1.0)
	var last: float = 1.0
	for depth: float in [0.5, 1.0, 1.5]:
		var veil: Color = _at(depth, 20.5)
		assert_int(absi(veil.r8 - edge.r8)).is_less_equal(CLOSE)
		assert_int(absi(veil.g8 - edge.g8)).is_less_equal(CLOSE)
		assert_int(absi(veil.b8 - edge.b8)).is_less_equal(CLOSE)
		assert_float(veil.a).is_less(last)
		last = veil.a
	assert_float(_at(0.5, 20.5).a).is_equal_approx(1.0 - smoothstep(0.0, 2.0, 0.5), 0.01)
	assert_float(_at(2.0, 20.5).a).is_equal(0.0)
	assert_float(_at(20.5, 20.5).a).is_equal(0.0)
	assert_float(_at(20.5, Rig.ROWS - 2.0).a).is_equal(0.0)
	var far_edge: Color = _at(Rig.COLS, 20.5)
	var far_veil: Color = _at(Rig.COLS - 0.5, 20.5)
	assert_int(absi(far_veil.r8 - far_edge.r8)).is_less_equal(CLOSE)
	assert_float(_edge.mist_share(-0.0)).is_equal_approx(0.35, 0.001)


func test_every_texel_next_to_the_clear_interior_has_alpha_0_so_no_black_bleeds_in() -> void:
	# The interior texels are left zero (black at alpha 0). A neighbour with any alpha would let
	# linear filtering mix that black in, a faint dark line about 1.75 tiles inside the edge.
	var img: Image = _edge.image()
	var size: Vector2i = img.get_size()
	var bad: Array[Vector2i] = []
	for y: int in size.y:
		for x: int in size.x:
			if img.get_pixel(x, y) != Color(0, 0, 0, 0):
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + d
				if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y:
					continue
				if img.get_pixel(n.x, n.y).a8 > 0:
					bad.append(n)
	assert_array(bad).is_empty()


func test_outside_the_mist_share_rises_to_85_percent_at_two_tiles() -> void:
	assert_float(_edge.mist_share(0.001)).is_equal_approx(0.35, 0.001)
	assert_float(_edge.mist_share(2.0)).is_equal_approx(0.85, 0.001)
	var ground: Color = _ground_at_edge(0, 20)
	var two_out: Color = _at(-2.0, 20.5)
	var expected: Color = _edge.skirt_color(ground, 2.0)
	assert_int(absi(two_out.r8 - expected.r8)).is_less_equal(CLOSE)
	assert_int(absi(two_out.b8 - expected.b8)).is_less_equal(CLOSE)


func test_four_tiles_out_it_is_the_off_map_colour() -> void:
	var far: Color = _at(-4.0, 20.5)
	var off: Color = GroundLayer.OFF_MAP_COLOR
	assert_int(absi(far.r8 - off.r8)).is_less_equal(4)
	assert_int(absi(far.g8 - off.g8)).is_less_equal(4)
	assert_int(absi(far.b8 - off.b8)).is_less_equal(4)
	var corner: Color = _edge.image().get_pixel(0, 0)
	assert_int(corner.r8).is_equal(off.r8)
	assert_int(corner.b8).is_equal(off.b8)


func test_the_texels_on_the_edge_are_the_opaque_skirt_so_the_filter_leaves_no_dark_seam() -> void:
	# A centre on the edge is the skirt's value (the ground 35 % toward the mist, opaque): the
	# translucent veil is never blended into the outside half of the edge.
	var on_edge: Color = _at(0.0, 20.5)
	assert_float(on_edge.a).is_equal(1.0)
	var expected: Color = _edge.skirt_color(_ground_at_edge(0, 20), 0.0)
	assert_int(absi(on_edge.r8 - expected.r8)).is_less_equal(CLOSE)
	assert_float(_at(Rig.COLS, 20.5).a).is_equal(1.0)
	assert_float(_at(20.5, 0.0).a).is_equal(1.0)
	assert_float(_at(20.5, Rig.ROWS).a).is_equal(1.0)


func test_the_skirt_continues_the_terrain_of_the_nearest_edge_cell() -> void:
	var skirt: Color = _at(-1.0, 20.5)
	var expected: Color = _edge.skirt_color(_ground_at_edge(0, 20), 1.0)
	assert_int(absi(skirt.r8 - expected.r8)).is_less_equal(CLOSE)
	assert_int(absi(skirt.g8 - expected.g8)).is_less_equal(CLOSE)
	assert_int(absi(skirt.b8 - expected.b8)).is_less_equal(CLOSE)


func test_the_corner_is_round() -> void:
	# On the diagonal, 2 tiles out on both axes is 2.83 out: further melted than 2 out on one axis.
	var straight: Color = _at(-2.0, 20.5)
	var diagonal: Color = _at(-2.0, -2.0)
	assert_int(diagonal.r8).is_less(straight.r8)  # Toward the darker off-map colour.


func test_the_picture_is_made_once_for_a_match_and_again_for_the_next() -> void:
	assert_int(_edge.build_count()).is_equal(1)
	_edge._process(0.0)
	_runner.run_ticks(30)
	_edge._process(0.0)
	assert_int(_edge.build_count()).is_equal(1)
	_runner.scenario = Rig.scenario(2)
	_runner.start()
	_edge._process(0.0)
	assert_int(_edge.build_count()).is_equal(2)


func test_it_is_one_linear_sprite_on_the_iso_diamond() -> void:
	assert_bool(_edge is Sprite2D).is_true()
	assert_int(_edge.get_child_count()).is_equal(0)
	assert_int(_edge.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_LINEAR)
	# Tile (0, 0)'s centre in the picture maps to that cell's centre in world px.
	var texel: Vector2 = Vector2(0.5 + (0.5 + SKIRT) * TPT, 0.5 + (0.5 + SKIRT) * TPT)
	assert_that(_edge.transform * texel).is_equal_approx(
		IsoProjection.cell_centre_px(0, 0), Vector2(0.01, 0.01)
	)


func test_the_main_scene_draws_it_at_z_4_over_the_fog_and_under_the_sorted_world() -> void:
	var main: Node2D = auto_free(load(MAIN_SCENE).instantiate())
	add_child(main)
	await await_idle_frame()
	var edge: MapEdge = main.get_node("MapEdge")
	var fog: Node = main.get_node("FogLayer")
	assert_int(edge.z_index).is_equal(fog.z_index)
	assert_bool(edge.z_as_relative).is_false()
	assert_int(edge.get_index()).is_equal(fog.get_index() + 1)
	assert_int(edge.z_index).is_less(WorldSort.Z_SORT)
	assert_int(edge.z_index).is_greater(main.get_node("GroundLayer").z_index)
	assert_object(edge.material).is_null()
	assert_object(edge.get_parent()).is_same(main)


func test_the_base_arena_has_it_too() -> void:
	var arena: Node = auto_free(load(PERF_ARENA).instantiate())
	assert_object(arena.get_node_or_null("MapEdge")).is_instanceof(MapEdge)
