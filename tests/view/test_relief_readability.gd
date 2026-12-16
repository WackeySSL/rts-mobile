extends GdUnitTestSuite
## High ground reads (plan row 241b; Michael, 2026-12-16: "you can't see the high ground"). The
## fog's veil takes `ReliefLook`'s colour over HIGH and CLIFF cells, so the plateaus' outline shows
## through it (static map data, the alpha and so what is hidden stay the fog's); the minimap gives
## unexplored high ground its own tones; `CrestBoost` thickens a back crest's line and grows its
## shadow; and a plateau's back edge onto low rock gets its crest. The map is the 12 x 12 plateau
## of tests/sim/support/relief_maps.gd: rows 0 to 7 high (their south edge a cliff), 8 to 11 low.

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")

var _runner: MatchRunner


func after_test() -> void:
	CommandQueue.clear()


func _start(heights: Array[String]) -> MatchSnapshot:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "light_tank", 10, 10), Rig.spawn(2, "renew_tank", 1, 10)
	]
	var scenario: ScenarioDef = Rig.scenario(spawns)
	scenario.map = Maps.map(Maps.grass(), heights, not heights.is_empty())
	_runner = auto_free(Rig.runner(scenario))
	return _runner.snapshot


func _rgb(colour: Color) -> Vector3i:
	return Vector3i(colour.r8, colour.g8, colour.b8)


# --- The data ---


func test_the_look_is_data_and_its_tones_stand_apart() -> void:
	var look: ReliefLook = ReliefLook.load_default()
	assert_object(look).is_not_null()
	var veil: Color = (auto_free(FogLayer.new()) as FogLayer).fog_rgb
	assert_float(look.fog_high.get_luminance()).is_greater(veil.get_luminance())
	assert_float(look.fog_cliff.get_luminance()).is_greater(look.fog_high.get_luminance())
	var hidden: float = MinimapImage.UNEXPLORED.get_luminance()
	assert_float(look.minimap_unexplored_high.get_luminance()).is_greater(hidden)
	assert_float(look.minimap_unexplored_cliff.get_luminance()).is_greater(
		look.minimap_unexplored_high.get_luminance()
	)
	assert_float(look.crest_shadow_gain).is_greater_equal(1.0)
	assert_int(look.crest_line_px).is_greater(0)


# --- The veil ---


func test_the_veil_takes_the_looks_colour_over_high_and_cliff_cells_and_keeps_the_alpha() -> void:
	var snap: MatchSnapshot = _start(Maps.plateau())
	var fog: FogLayer = auto_free(FogLayer.new())
	fog.runner = _runner
	add_child(fog)
	fog.set_process(false)
	fog._process(0.0)
	var look: ReliefLook = ReliefLook.load_default()
	var image: Image = fog.image()
	var seen: Dictionary[int, bool] = {}
	for cell: int in snap.height.size():
		var level: int = snap.height[cell]
		var want: Color = fog.fog_rgb
		if level == MapRelief.HIGH:
			want = look.fog_high
		elif level == MapRelief.CLIFF:
			want = look.fog_cliff
		seen[level] = true
		var pixel: Color = image.get_pixel(cell % snap.map_cols, cell / snap.map_cols)
		assert_vector(_rgb(pixel)).override_failure_message("cell %d" % cell).is_equal(_rgb(want))
		assert_int(pixel.a8).is_equal(fog.target_alpha(cell))
	assert_array(seen.keys()).contains([MapRelief.LOW, MapRelief.HIGH, MapRelief.CLIFF])


func test_a_map_without_height_keeps_fog_rgb_everywhere() -> void:
	_start(Maps.NONE)
	var fog: FogLayer = auto_free(FogLayer.new())
	fog.runner = _runner
	add_child(fog)
	fog.set_process(false)
	fog._process(0.0)
	var image: Image = fog.image()
	for y: int in image.get_height():
		for x: int in image.get_width():
			assert_vector(_rgb(image.get_pixel(x, y))).is_equal(_rgb(fog.fog_rgb))


# --- The minimap ---


func test_unexplored_high_ground_has_its_own_tones_on_the_minimap() -> void:
	var snap: MatchSnapshot = _start(Maps.plateau())
	var look: ReliefLook = ReliefLook.load_default()
	var picture: MinimapImage = MinimapImage.new()
	picture.terrain_colours = auto_free(MapView.new()).colors
	picture.unexplored_high = look.minimap_unexplored_high
	picture.unexplored_cliff = look.minimap_unexplored_cliff
	picture.update(snap, 1)
	var fog: FogGrid = snap.fog
	var checked: int = 0
	for cell: int in snap.height.size():
		if fog.visible[cell] > 0 or fog.explored[cell] != 0:
			continue
		var want: Color = MinimapImage.UNEXPLORED
		if snap.height[cell] == MapRelief.HIGH:
			want = look.minimap_unexplored_high
		elif snap.height[cell] == MapRelief.CLIFF:
			want = look.minimap_unexplored_cliff
		var got: Color = picture.image().get_pixel(cell % snap.map_cols, cell / snap.map_cols)
		assert_vector(_rgb(got)).override_failure_message("cell %d" % cell).is_equal(_rgb(want))
		checked += int(snap.height[cell] != MapRelief.LOW)
	assert_int(checked).is_greater(0)


# --- The back crest ---


## A 4 x 8 crest: a light line on row 4, its shadow on row 3 at alpha 100.
func _crest() -> Image:
	var image: Image = Image.create(4, 8, false, Image.FORMAT_RGBA8)
	for x: int in 4:
		image.set_pixel(x, 4, Color8(220, 220, 180, 255))
		image.set_pixel(x, 3, Color8(20, 20, 20, 100))
	return image


func test_the_crest_line_grows_down_and_its_shadow_grows_up_capped() -> void:
	var look: ReliefLook = ReliefLook.new()
	look.crest_shadow = Color8(10, 10, 8)
	look.crest_shadow_gain = 2.0
	look.crest_shadow_max = 0.7
	look.crest_shadow_decay = 0.5
	look.crest_line_px = 1
	var out: Image = CrestBoost.apply(_crest(), look)
	assert_vector(Vector2i(out.get_size())).is_equal(Vector2i(4, 8))
	assert_vector(_rgb(out.get_pixel(1, 5))).is_equal(Vector3i(220, 220, 180))  # Thickened.
	assert_int(out.get_pixel(1, 5).a8).is_equal(255)
	assert_int(out.get_pixel(1, 6).a8).is_equal(0)  # One px only.
	assert_int(out.get_pixel(1, 3).a8).is_equal(roundi(minf(100 / 255.0 * 2.0, 0.7) * 255))
	assert_vector(_rgb(out.get_pixel(1, 3))).is_equal(Vector3i(10, 10, 8))
	assert_int(out.get_pixel(1, 2).a8).is_equal(roundi(100 / 255.0 * 0.5 * 2.0 * 255))  # Decayed.
	assert_int(out.get_pixel(1, 2).a8).is_less(out.get_pixel(1, 3).a8)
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
