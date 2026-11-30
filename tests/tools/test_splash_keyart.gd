extends GdUnitTestSuite
## Plan row SP2a (ADR 0058 section 2): the key-art splash PNG that `scripts/gen-splash.sh` makes,
## and the rects in `data/intro_settings.tres` that the generator and IntroPlayer share. The title,
## the bar and the wordmark sit inside the centre square that every phone aspect keeps under the
## engine's Cover stretch; the flare points lie in the picture. The look itself is a phone check.

const SETTINGS_PATH: String = "res://data/intro_settings.tres"


func _settings() -> IntroSettings:
	return load(SETTINGS_PATH) as IntroSettings


func _safe(settings: IntroSettings) -> Rect2i:
	var side: int = settings.keyart_side
	var keep: int = int(side * settings.safe_ratio)
	return Rect2i((side - keep) / 2, (side - keep) / 2, keep, keep)


func test_the_png_is_the_square_the_settings_name() -> void:
	var settings: IntroSettings = _settings()
	var image: Image = (load(settings.keyart_splash_path) as Texture2D).get_image()
	assert_object(image).is_not_null()
	assert_int(image.get_width()).is_equal(settings.keyart_side)
	assert_int(image.get_height()).is_equal(settings.keyart_side)


func test_the_title_the_bar_and_the_wordmark_stay_in_the_kept_square() -> void:
	var settings: IntroSettings = _settings()
	var safe: Rect2i = _safe(settings)
	for rect: Rect2i in [settings.title_rect, settings.bar_rect, settings.keyart_wordmark_rect]:
		assert_bool(safe.encloses(rect)).override_failure_message(str(rect)).is_true()


func test_a_21_by_9_phone_keeps_the_square_in_either_orientation() -> void:
	# Cover shows side * short / long of the long axis; 9:21 keeps 42.9 % of the square's side.
	assert_float(9.0 / 21.0).is_greater_equal(_settings().safe_ratio)


func test_the_flares_lie_in_the_picture() -> void:
	var settings: IntroSettings = _settings()
	var picture: Rect2 = Rect2(0.0, 0.0, settings.keyart_side, settings.keyart_side)
	assert_int(settings.flare_points.size()).is_greater(0)
	for point: Vector2 in settings.flare_points:
		assert_bool(picture.has_point(point)).override_failure_message(str(point)).is_true()


func test_the_bar_track_shows_in_the_png() -> void:
	# The track is a lighter band than the shade around it: its middle pixel is brighter than the
	# pixel just below the bar.
	var settings: IntroSettings = _settings()
	var image: Image = (load(settings.keyart_splash_path) as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	var bar: Rect2i = settings.bar_rect
	var middle: Vector2i = bar.position + bar.size / 2
	var on: Color = image.get_pixelv(middle)
	var below: Color = image.get_pixelv(Vector2i(middle.x, bar.end.y + 6))
	assert_float(on.get_luminance()).is_greater(below.get_luminance())
