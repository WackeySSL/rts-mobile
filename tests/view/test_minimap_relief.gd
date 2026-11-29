extends GdUnitTestSuite
## The minimap's picture on a map with relief (ADR 0055 section 9, plan P690): a HIGH cell is its
## terrain's colour lightened, a CLIFF cell darkened, and a ramp, a bridge and a house keep their
## own colours; a map with no height layer is painted exactly as before. The map is the 12 x 12
## plateau of tests/sim/support/relief_maps.gd: high at (2, 2), a cliff at (2, 7) above a lake at
## (2, 8), a ramp at (6, 6), a bridge at (9, 10) and a house at (10, 10); the fog is lifted.

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")

var _snap: MatchSnapshot
var _picture: MinimapImage


func before_test() -> void:
	CommandQueue.clear()


func after_test() -> void:
	CommandQueue.clear()


func _rows() -> Array[String]:
	var rows: Array[String] = Maps.grass()
	rows = Maps.put(rows, 2, 8, "~")  # The lake below the cliff at (2, 7).
	rows = Maps.put(rows, 3, 8, "~")
	rows = Maps.put(rows, 9, 10, "=")  # A bridge and a house on low ground.
	rows = Maps.put(rows, 10, 10, "H")
	return rows


func _start(heights: Array[String]) -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "light_tank", 10, 1), Rig.spawn(2, "renew_tank", 10, 4)
	]
	var scenario: ScenarioDef = Rig.scenario(spawns)
	scenario.map = Maps.map(_rows(), heights)
	var runner: MatchRunner = auto_free(Rig.runner(scenario))
	_snap = runner.snapshot
	_picture = MinimapImage.new()
	_picture.terrain_colours = auto_free(MapView.new()).colors
	var fog: FogGrid = _snap.fog
	for cell: int in fog.cells:
		fog.visible[cell] = 1  # Player 1's block is the first.
	fog.version[0] += 1
	_snap.tick += 2


func _px(x: int, y: int) -> Vector3i:
	var got: Color = _picture.image().get_pixel(x, y)
	return Vector3i(got.r8, got.g8, got.b8)


func _expect(x: int, y: int, id: StringName, level: int) -> void:
	var want: Color = TerrainPalette.tone(id, level)
	assert_vector(_px(x, y)).override_failure_message("cell %d,%d" % [x, y]).is_equal(
		Vector3i(want.r8, want.g8, want.b8)
	)


func test_a_plateau_a_ramp_a_cliff_a_bridge_and_a_house_have_their_tones() -> void:
	_start(Maps.plateau())
	assert_array(_snap.terrain_ids).contains([&"bridge", &"house"])
	assert_int(_snap.height[2 * 12 + 2]).is_equal(MapRelief.HIGH)
	assert_int(_snap.height[7 * 12 + 2]).is_equal(MapRelief.CLIFF)
	assert_bool(_picture.update(_snap, 1)).is_true()
	_expect(2, 2, &"grass", MapRelief.HIGH)
	_expect(2, 7, &"grass", MapRelief.CLIFF)
	_expect(2, 8, &"water", MapRelief.LOW)
	_expect(6, 6, &"grass", MapRelief.RAMP)
	_expect(9, 10, &"bridge", MapRelief.LOW)
	_expect(10, 10, &"house", MapRelief.LOW)
	_expect(6, 10, &"grass", MapRelief.LOW)
	assert_that(TerrainPalette.colour(&"bridge")).is_not_equal(TerrainPalette.MISSING)
	assert_that(TerrainPalette.colour(&"house")).is_not_equal(TerrainPalette.MISSING)


func test_high_ground_is_lighter_and_a_cliff_darker_than_the_flat_tone() -> void:
	_start(Maps.plateau())
	assert_bool(_picture.update(_snap, 1)).is_true()
	var flat: Vector3i = _px(6, 10)
	assert_int(_px(2, 2).x + _px(2, 2).y + _px(2, 2).z).is_greater(flat.x + flat.y + flat.z)
	assert_int(_px(2, 7).x + _px(2, 7).y + _px(2, 7).z).is_less(flat.x + flat.y + flat.z)


func test_a_map_with_no_height_layer_paints_the_plain_tones() -> void:
	_start(Maps.NONE)
	assert_int(_snap.height.size()).is_equal(144)
	assert_bool(_picture.update(_snap, 1)).is_true()
	_expect(2, 2, &"grass", MapRelief.LOW)
	_expect(2, 7, &"grass", MapRelief.LOW)
	_expect(9, 10, &"bridge", MapRelief.LOW)
	var before: PackedByteArray = _picture.image().get_data()
	_snap.height = PackedByteArray()  # And with no height array at all: the same picture.
	_picture = MinimapImage.new()
	_picture.terrain_colours = auto_free(MapView.new()).colors
	assert_bool(_picture.update(_snap, 1)).is_true()
	assert_bool(_picture.image().get_data() == before).is_true()
