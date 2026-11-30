extends GdUnitTestSuite
## `ArtResize` (ADR 0053 section 5): the Lanczos resize of the pre-rendered art, shared by the
## cards' bake and the same-scene check, outside `tools/prerender` so shipped art code may use it.


## The resize works on premultiplied alpha: the clear texels around a shape bring no dark rim in.
func test_the_resize_brings_in_no_dark_rim() -> void:
	var image: Image = Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(16, 16, 32, 32), Color(1.0, 0.5, 0.0))
	var small: Image = ArtResize.lanczos(image, Vector2i(21, 21))
	var seen: int = 0
	for y: int in 21:
		for x: int in 21:
			var c: Color = small.get_pixel(x, y)
			if c.a8 >= 8:
				seen += 1
				assert_int(c.r8).override_failure_message("(%d, %d)" % [x, y]).is_greater(235)
	assert_int(seen).is_greater(100)


func test_an_image_at_its_own_size_is_returned_as_it_is() -> void:
	var image: Image = Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	assert_object(ArtResize.lanczos(image, Vector2i(64, 64))).is_same(image)
