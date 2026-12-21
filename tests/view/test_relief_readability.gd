extends GdUnitTestSuite
## A plateau's back crest reads (plan row 241b; Michael, 2026-12-16: "you can't see the high
## ground"; he kept the crest only). `CrestBoost` thickens a back crest's line and grows its shadow
## to a band, and a cliff's back edge onto low rock gets its crest: low rock was read as raised, so
## on kestrel_flats seed 12345 87 of 131 back edges drew none.

const CATALOG_PATH: String = "res://data/maps/catalog.tres"
const MAP_SEED: int = 12345

var _made: Array[Node] = []


func after_test() -> void:
	for node: Node in _made:
		if is_instance_valid(node):
			remove_child(node)
			node.free()
	_made.clear()
	CommandQueue.clear()


func _rgb(colour: Color) -> Vector3i:
	return Vector3i(colour.r8, colour.g8, colour.b8)


# --- The data ---


func test_the_look_is_data_and_boosts_the_crest() -> void:
	var look: ReliefLook = ReliefLook.load_default()
	assert_object(look).is_not_null()
	# Row 254 (variant 6b): the bake paints the long earth shadow in its own piece, so CrestBoost
	# leaves it as baked (gain 1, no cap, no band) and only thickens the line and adds the lip.
	assert_float(look.crest_shadow.get_luminance()).is_between(0.2, 0.4)  # Earth, never black.
	assert_float(look.crest_shadow_gain).is_equal(1.0)
	assert_float(look.crest_shadow_max).is_equal(1.0)
	assert_int(look.crest_band_px).is_equal(0)
	assert_int(look.crest_line_px).is_greater(0)


# --- The back crest ---


## A 4 x 8 crest: a light line on row 4, its shadow on row 3 at alpha 100.
func _crest() -> Image:
	var image: Image = Image.create(4, 8, false, Image.FORMAT_RGBA8)
	for x: int in 4:
		image.set_pixel(x, 4, Color8(220, 220, 180, 255))
		image.set_pixel(x, 3, Color8(20, 20, 20, 100))
	return image


func test_the_crest_line_grows_down_and_its_shadow_grows_up_capped_in_alpha_and_reach() -> void:
	var look: ReliefLook = ReliefLook.new()
	look.crest_shadow = Color8(10, 10, 8)
	look.crest_shadow_gain = 2.0
	look.crest_shadow_max = 0.7
	look.crest_shadow_decay = 0.5
	look.crest_line_px = 1
	look.crest_band_px = 1
	var out: Image = CrestBoost.apply(_crest(), look)
	assert_vector(Vector2i(out.get_size())).is_equal(Vector2i(4, 8))
	assert_vector(_rgb(out.get_pixel(1, 5))).is_equal(Vector3i(220, 220, 180))  # Thickened.
	assert_int(out.get_pixel(1, 5).a8).is_equal(255)
	assert_int(out.get_pixel(1, 6).a8).is_equal(0)  # One px only.
	assert_int(out.get_pixel(1, 3).a8).is_equal(roundi(minf(100 / 255.0 * 2.0, 0.7) * 255))
	assert_vector(_rgb(out.get_pixel(1, 3))).is_equal(Vector3i(10, 10, 8))
	assert_int(out.get_pixel(1, 2).a8).is_equal(roundi(100 / 255.0 * 0.5 * 2.0 * 255))  # Decayed.
	assert_int(out.get_pixel(1, 2).a8).is_less(out.get_pixel(1, 3).a8)
	assert_int(out.get_pixel(1, 1).a8).is_equal(0)  # The band reaches `crest_band_px` only.
	assert_vector(_rgb(out.get_pixel(1, 4))).is_equal(Vector3i(220, 220, 180))  # The line stays.


func test_no_look_leaves_the_crest_as_it_is() -> void:
	var image: Image = _crest()
	assert_object(CrestBoost.apply(image, null)).is_same(image)


func test_a_cliffs_back_crest_reads_low_rock_as_open_on_a_relief_map_only() -> void:
	var layer: WallLayer = auto_free(WallLayer.new())
	var drawn: PackedByteArray = PackedByteArray([WallLayer.DRAWN_ROCK, WallLayer.DRAWN_CLIFF])
	var solid: PackedByteArray = PackedByteArray([1, 1])
	var low_rock: PackedByteArray = PackedByteArray([MapRelief.LOW, MapRelief.CLIFF])
	assert_array(Array(layer._crest_bytes(solid, drawn, low_rock))).is_equal([0, 1])
	var high_rock: PackedByteArray = PackedByteArray([MapRelief.HIGH, MapRelief.CLIFF])
	assert_array(Array(layer._crest_bytes(solid, drawn, high_rock))).is_equal([1, 1])
	assert_array(Array(layer._crest_bytes(solid, drawn, PackedByteArray()))).is_equal([1, 1])


func test_every_back_edge_of_a_generated_plateau_draws_its_crest() -> void:
	var maps: MapCatalog = load(CATALOG_PATH) as MapCatalog
	for map: StringName in maps.map_ids():
		var spec: MapSpec = MapSelect.spec_for(map, MAP_SEED)
		var setup: MatchSetup = MapSelect.make_setup(maps, map, MapSelect.FOSSIL, &"normal", spec)
		var main: Node = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
		var runner: MatchRunner = main.get_node("MatchRunner")
		assert_int(setup.apply(runner)).is_equal(OK)
		add_child(main)
		_made.append(main)
		await await_idle_frame()
		runner.wait_idle()
		await await_idle_frame()
		var walls: WallLayer = main.get_node("WallLayer") as WallLayer
		var snap: MatchSnapshot = runner.snapshot
		var cols: int = snap.map_cols
		var edges: int = 0
		for cell: int in snap.height.size():
			var col: int = cell % cols
			var row: int = cell / cols
			var north_low: bool = row > 0 and snap.height[cell - cols] == MapRelief.LOW
			var west_low: bool = col > 0 and snap.height[cell - 1] == MapRelief.LOW
			if snap.height[cell] != MapRelief.CLIFF or not (north_low or west_low):
				continue
			edges += 1
			var keys: Array[String] = []
			for piece: Dictionary in walls.pieces_of(cell):
				keys.append(String(piece["key"]).get_slice("/", 1))
			(
				assert_array(keys)
				. override_failure_message(
					"%s (%d, %d): a back edge with no crest: %s" % [map, col, row, keys]
				)
				. contains([String(WallKit.RIM)])
			)
		assert_int(edges).is_greater(0)
		after_test()


func test_the_band_fades_out_before_the_canvas_top() -> void:
	var look: ReliefLook = ReliefLook.new()
	look.crest_shadow_gain = 1.0
	look.crest_shadow_max = 1.0
	look.crest_shadow_decay = 1.0
	look.crest_band_px = 3
	var image: Image = Image.create(1, 6, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 3, Color8(20, 20, 20, 200))  # A shadow texel 3 rows under the top.
	var out: Image = CrestBoost.apply(image, look)
	var alphas: Array[int] = []
	for y: int in 4:
		alphas.append(out.get_pixel(0, y).a8)
	assert_int(alphas[0]).is_less(alphas[1])  # Rising from the top edge, never a hard cut.
	assert_int(alphas[1]).is_less(alphas[2])
	assert_int(alphas[0]).is_less_equal(roundi(200 / 4.0) + 1)
