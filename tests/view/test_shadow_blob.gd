extends GdUnitTestSuite
## The lifted buildings' blob (P687e, `ShadowBlob`): the mean of a footprint's building shadows,
## aligned at their origins, on a canvas that holds them all, as dark at its peak as they are.


## Two unlike shadows: the blob's origin is the larger origin, its canvas holds both shadows placed
## at their origins, and where they overlap it is as dark as they are.
func test_the_blob_holds_every_shadow_at_its_origin_and_keeps_their_peak() -> void:
	var wide: Image = _shadow(Vector2i(40, 16), Rect2i(4, 4, 32, 8), 0.35)
	var tall: Image = _shadow(Vector2i(16, 40), Rect2i(4, 4, 8, 32), 0.35)
	var shadows: Array[Image] = [wide, tall]
	var origins: Array[Vector2i] = [Vector2i(20, 8), Vector2i(8, 20)]
	assert_vector(ShadowBlob.origin(shadows, origins)).is_equal(Vector2i(20, 20))
	var blob: Image = ShadowBlob.image(shadows, origins)
	# Wide is placed at (0, 12) and reaches (40, 28); tall at (12, 0) and reaches (28, 40).
	assert_vector(blob.get_size()).is_equal(Vector2i(40, 40))
	var peak: float = 0.0
	for y: int in blob.get_height():
		for x: int in blob.get_width():
			peak = maxf(peak, blob.get_pixel(x, y).a)
	assert_float(peak).is_equal_approx(0.35, 0.02)
	# Where both shadows lie (the cross's middle) is dark, a corner neither reaches is clear.
	assert_float(blob.get_pixel(20, 20).a).is_greater(0.2)
	assert_float(blob.get_pixel(1, 1).a).is_less(0.02)


## Two shadows that share no pixel: the mean alone peaks at half their alpha (about 0.175); the
## blob lifts its peak back to theirs (0.35), and each shadow's place stays dark.
func test_the_blob_of_two_apart_shadows_keeps_their_peak() -> void:
	var left: Image = _shadow(Vector2i(48, 48), Rect2i(2, 2, 16, 16), 0.35)
	var right: Image = _shadow(Vector2i(48, 48), Rect2i(30, 30, 16, 16), 0.35)
	var shadows: Array[Image] = [left, right]
	var origins: Array[Vector2i] = [Vector2i(24, 24), Vector2i(24, 24)]
	var blob: Image = ShadowBlob.image(shadows, origins)
	var peak: float = 0.0
	for y: int in blob.get_height():
		for x: int in blob.get_width():
			peak = maxf(peak, blob.get_pixel(x, y).a)
	assert_float(peak).is_equal_approx(0.35, 0.03)
	assert_float(blob.get_pixel(10, 10).a).is_greater(0.25)
	assert_float(blob.get_pixel(38, 38).a).is_greater(0.25)
	assert_float(blob.get_pixel(38, 10).a).is_less(0.02)


## One shadow alone: the blob is soft but keeps its place and darkness.
func test_one_shadow_makes_a_blob_of_its_own_place_and_darkness() -> void:
	var square: Image = _shadow(Vector2i(32, 32), Rect2i(8, 8, 16, 16), 0.3)
	var shadows: Array[Image] = [square]
	var origins: Array[Vector2i] = [Vector2i(16, 16)]
	var blob: Image = ShadowBlob.image(shadows, origins)
	assert_vector(blob.get_size()).is_equal(Vector2i(32, 32))
	assert_float(blob.get_pixel(16, 16).a).is_equal_approx(0.3, 0.02)
	assert_float(blob.get_pixel(1, 1).a).is_less(0.02)


## A black shadow image of `size` with alpha `alpha` inside `area`, clear elsewhere.
func _shadow(size: Vector2i, area: Rect2i, alpha: float) -> Image:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill_rect(area, Color(0.0, 0.0, 0.0, alpha))
	return image
