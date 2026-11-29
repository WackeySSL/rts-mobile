extends GdUnitTestSuite
## The map select's preview of a map with relief (ADR 0055 section 9, plan P690): the levels come
## from the map's data (`MapRelief.levels` and `derive`, no World), so a plateau is lighter, its
## edge toward low ground a darker cliff, a ramp keeps its terrain's colour, and bridge and house
## cells have their own colours. A map with no height layer is the picture it always was. The map
## is the 12 x 12 plateau of tests/sim/support/relief_maps.gd (see test_minimap_relief.gd).

const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const PX: int = MapPreview.PX_PER_CELL


func _rows() -> Array[String]:
	var rows: Array[String] = Maps.grass()
	rows = Maps.put(rows, 2, 8, "~")  # The lake below the cliff at (2, 7).
	rows = Maps.put(rows, 3, 8, "~")
	rows = Maps.put(rows, 9, 10, "=")  # A bridge and a house on low ground.
	rows = Maps.put(rows, 10, 10, "H")
	return rows


func _scenario(heights: Array[String]) -> ScenarioDef:
	var made: ScenarioDef = ScenarioDef.new()
	made.map = Maps.map(_rows(), heights)
	return made


func _at(image: Image, x: int, y: int) -> Vector3i:
	return _key(image.get_pixel(x * PX + 1, y * PX + 1))


func _tone(id: StringName, level: int) -> Vector3i:
	return _key(TerrainPalette.tone(id, level))


func test_plateau_cliff_ramp_bridge_and_house_in_the_preview() -> void:
	assert_array(Maps.problems(_rows(), Maps.plateau())).is_empty()
	var image: Image = MapPreview.build(_scenario(Maps.plateau()))
	assert_that(image.get_size()).is_equal(Vector2i(12 * PX, 12 * PX))
	_near(_at(image, 2, 2), _tone(&"grass", MapRelief.HIGH), "_at(image, 2, 2)")
	_near(_at(image, 2, 7), _tone(&"grass", MapRelief.CLIFF), "_at(image, 2, 7)")
	_near(_at(image, 2, 8), _tone(&"water", MapRelief.LOW), "_at(image, 2, 8)")
	_near(_at(image, 6, 6), _tone(&"grass", MapRelief.RAMP), "_at(image, 6, 6)")
	_near(_at(image, 9, 10), _tone(&"bridge", MapRelief.LOW), "_at(image, 9, 10)")
	_near(_at(image, 10, 10), _tone(&"house", MapRelief.LOW), "_at(image, 10, 10)")
	_near(_at(image, 6, 10), _tone(&"grass", MapRelief.LOW), "_at(image, 6, 10)")
	assert_bool(_at(image, 2, 2) != _at(image, 6, 10)).is_true()
	assert_bool(_at(image, 2, 7) != _at(image, 6, 10)).is_true()


func test_a_map_with_no_height_layer_is_the_flat_picture() -> void:
	var flat: Image = MapPreview.build(_scenario(Maps.NONE))
	var low: Array[String] = []
	for _y: int in 12:
		low.append("0".repeat(12))
	assert_bool(flat.get_data() == MapPreview.build(_scenario(low)).get_data()).is_true()
	_near(_at(flat, 2, 2), _tone(&"grass", MapRelief.LOW), "_at(flat, 2, 2)")
	_near(_at(flat, 9, 10), _tone(&"bridge", MapRelief.LOW), "_at(flat, 9, 10)")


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
