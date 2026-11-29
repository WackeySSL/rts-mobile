extends GdUnitTestSuite
## MapView's bake on a map with relief (ADR 0055 section 9, plan P690): a HIGH cell is the tile of
## its terrain lightened, a CLIFF cell darkened (`TerrainPalette.shade`), a ramp is plain, and the
## heights come from the snapshot. A map with no height layer bakes as it always did. The map is
## the 12 x 12 plateau of tests/sim/support/relief_maps.gd: high at (2, 2), a cliff at (2, 7), a
## ramp at (6, 6).

const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const TILE: int = 8


func _view(heights: Array[String]) -> MapView:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = Maps.map(Maps.grass(), heights)
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = scenario
	runner.start()
	var view: MapView = auto_free(MapView.new())
	view.runner = runner
	add_child(view)
	return view


func _hex(view: MapView, tile: Vector2i) -> Vector3i:
	return _key(view.image().get_pixelv(tile * TILE + Vector2i(3, 3)))


func _tone(id: StringName, level: int) -> Vector3i:
	return _key(TerrainPalette.tone(id, level))


func test_plateau_cliff_and_ramp_bake_in_their_tones() -> void:
	var view: MapView = _view(Maps.plateau())
	assert_int(view.runner.snapshot.height[2 * 12 + 2]).is_equal(MapRelief.HIGH)
	_near(_hex(view, Vector2i(2, 2)), _tone(&"grass", MapRelief.HIGH), "_hex(view, Vector2i(")
	_near(_hex(view, Vector2i(2, 7)), _tone(&"grass_b", MapRelief.CLIFF), "_hex(view, Vector2i(")
	_near(_hex(view, Vector2i(6, 6)), _key(TerrainPalette.colour(&"grass")), "_hex(view, Vector2i(")
	_near(
		_hex(view, Vector2i(6, 10)), _key(TerrainPalette.colour(&"grass")), "_hex(view, Vector2i("
	)


func test_a_map_with_no_height_layer_bakes_the_plain_tiles() -> void:
	var flat: MapView = _view(Maps.NONE)
	var low: Array[String] = []
	for _y: int in 12:
		low.append("0".repeat(12))
	assert_bool(flat.image().get_data() == _view(low).image().get_data()).is_true()
	_near(_hex(flat, Vector2i(2, 2)), _key(TerrainPalette.colour(&"grass")), "_hex(flat, Vector2i(")


func test_bridge_and_house_have_colours_in_the_view() -> void:
	var view: MapView = _view(Maps.NONE)
	for id: StringName in [&"bridge", &"house"]:
		assert_bool(view.colors.has(id)).override_failure_message(id).is_true()
		assert_bool(view.colors[id] != MapView.MISSING).is_true()


## A colour as its 8-bit channels.
func _key(colour: Color) -> Vector3i:
	return Vector3i(colour.r8, colour.g8, colour.b8)


## Within one step of 255 per channel: the image stores 8 bits, a tone is made in floats.
func _near(got: Vector3i, want: Vector3i, why: String) -> void:
	var gap: Vector3i = (got - want).abs()
	(
		assert_bool(maxi(gap.x, maxi(gap.y, gap.z)) <= 1)
		. override_failure_message("%s: %s, wanted %s" % [why, got, want])
		. is_true()
	)
