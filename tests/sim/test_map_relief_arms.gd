extends GdUnitTestSuite
## `MapRelief.corner_arms` (ADR 0055 amendment R3, plan row P685b): the two arm directions of a
## corner ramp direction.

const NW: int = MapRelief.CORNER_NW
const NE: int = MapRelief.CORNER_NE
const SE: int = MapRelief.CORNER_SE
const SW: int = MapRelief.CORNER_SW


func test_a_corner_names_its_two_arms_and_anything_else_has_none() -> void:
	var none: Vector2i = Vector2i(MapRelief.DIR_NONE, MapRelief.DIR_NONE)
	assert_that(MapRelief.corner_arms(NW)).is_equal(Vector2i(MapRelief.DIR_N, MapRelief.DIR_W))
	assert_that(MapRelief.corner_arms(NE)).is_equal(Vector2i(MapRelief.DIR_N, MapRelief.DIR_E))
	assert_that(MapRelief.corner_arms(SE)).is_equal(Vector2i(MapRelief.DIR_S, MapRelief.DIR_E))
	assert_that(MapRelief.corner_arms(SW)).is_equal(Vector2i(MapRelief.DIR_S, MapRelief.DIR_W))
	assert_that(MapRelief.corner_arms(MapRelief.DIR_W)).is_equal(none)
	assert_that(MapRelief.corner_arms(MapRelief.DIR_NONE)).is_equal(none)
	assert_that(MapRelief.corner_arms(SW + 1)).is_equal(none)
