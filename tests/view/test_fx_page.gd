extends GdUnitTestSuite
## The effects page (plan P763, ADR 0059 section 3): every region of it is its source's pixels, the
## page stays within 2048 x 1024, it is built once, a strip that is missing is left out and named,
## and the hosts that draw from it hold one texture each. Read from `image()` (built with
## `keep_image`), never from the texture, which reads stale. The fixture strips are made here, in
## code: a gradient of their own per kind, so two strips never look alike.

const GUTTER: int = 2  ## The border every region keeps (ADR 0023 section 2), typed again.

var _page: FxPage = null


func before() -> void:
	_page = FxPage.build(FxPage.load_strips(), true)


func test_every_life_region_is_its_source_pixels() -> void:
	var source: Image = (load(LifeRegions.LIFE_ART) as Texture2D).get_image()
	var checked: int = 0
	for kind: StringName in LifeRegions.ATLAS:
		if LifeRegions.ATLAS[kind] != LifeRegions.Atlas.LIFE:
			continue
		for frame: int in LifeRegions.FRAMES[kind]:
			var want: Image = source.get_region(LifeRegions.region(kind, frame))
			_assert_equal_pixels(_page_pixels(_page.life_region(kind, frame)), want)
			checked += 1
	assert_int(checked).is_greater(30)


func test_every_effects_region_is_its_source_pixels() -> void:
	var source: Image = (load(FxPage.EFFECTS_ART) as Texture2D).get_image()
	var regions: Dictionary[StringName, Rect2] = {
		&"burst": EffectsLayer.BURST,
		&"puff": EffectsLayer.PUFF,
		&"flash": EffectsLayer.FLASH,
		&"shell": ProjectileLayer.SHELL_REGION,  # Stays until P886.
	}
	for name: StringName in regions:
		var key: StringName = FxPage.effects_key(name)
		assert_bool(_page.has_region(key)).is_true()
		var on_page: Rect2 = _page.region(key)
		assert_that(on_page.size).is_equal(regions[name].size)
		_assert_equal_pixels(_page_pixels(on_page), source.get_region(Rect2i(regions[name])))


func test_every_projectile_frame_is_its_svg_at_the_bake_scale_of_the_units() -> void:
	# P882: the two missile kinds of 16 headings (P881), rasterised once per run at the units' bake
	# scale 1.0: a texel per px of the 2x art, so half a world px, two per screen px on a 2x phone
	# at zoom 1; the bomb since P887. The shell bodies are not on the page until P886.
	assert_float(FxPage.PROJ_BAKE_SCALE).is_equal(1.0)
	assert_array(FxPage.PROJ_FACTION.keys()).contains_exactly_in_any_order(
		[&"breaker_missile", &"wildcatter_rocket", &"bomb"]
	)
	for left_out: StringName in [&"tank_shell", &"artillery_shell", &"aa_shell"]:
		assert_bool(_page.has_region(FxPage.proj_key(left_out, 0))).is_false()
	var checked: int = 0
	for kind: StringName in FxPage.PROJ_FACTION:
		for frame: int in FxPage.PROJ_FRAMES:
			var want: Image = Image.new()
			var path: String = FxPage.proj_path(kind, frame)
			(
				assert_int(want.load_svg_from_string(FileAccess.get_file_as_string(path), 1.0))
				. is_equal(OK)
			)
			var on_page: Rect2 = _page.proj_region(kind, frame)
			assert_that(on_page.size).is_equal(Vector2(want.get_size()))
			_assert_equal_pixels(_page_pixels(on_page), want)
			checked += 1
	assert_int(checked).is_equal(48)
	assert_str(FxPage.proj_key(&"wildcatter_rocket", 3)).is_equal(&"proj/wildcatter_rocket/03")
	assert_str(FxPage.proj_key(&"breaker_missile", 15)).is_equal(&"proj/breaker_missile/15")


func test_the_uv_cell_is_on_the_page_and_its_inset_region_reads_zero_to_one() -> void:
	# P771: the region-local UV cell (a generated region, no source file). Its texel (i, j) is
	# (i, j) / 63 in red and green, and the region a coded quad draws is the cell inset by half a
	# texel, so the linear filter reads 0 at one edge and 1 at the other.
	var key: StringName = FxPage.effects_key(&"uv")
	assert_bool(_page.has_region(key)).is_true()
	var cell: Rect2 = _page.region(key)
	assert_that(cell.size).is_equal(Vector2(64.0, 64.0))
	_assert_equal_pixels(_page_pixels(cell), FxUvCell.image())
	assert_that(_page.uv_region()).is_equal(
		Rect2(cell.position + Vector2(0.5, 0.5), Vector2(63.0, 63.0))
	)
	var image: Image = _page.image()
	var origin: Vector2i = Vector2i(cell.position)
	assert_int(image.get_pixelv(origin).r8).is_equal(0)
	assert_int(image.get_pixelv(origin + Vector2i(63, 63)).r8).is_equal(255)
	assert_int(image.get_pixelv(origin + Vector2i(63, 0)).g8).is_equal(0)
	assert_int(image.get_pixelv(origin + Vector2i(0, 63)).g8).is_equal(255)
	assert_int(image.get_pixelv(origin + Vector2i(31, 40)).r8).is_equal(FxUvCell.byte_of(31))
	assert_int(image.get_pixelv(origin + Vector2i(31, 40)).g8).is_equal(FxUvCell.byte_of(40))


func test_every_strip_on_disk_is_on_the_page_cell_by_cell() -> void:
	assert_array(_page.left_out()).is_empty()
	for kind: StringName in FxRegions.ANCHORS:
		var source: Image = (load(FxRegions.path(kind)) as Texture2D).get_image()
		for frame: int in [0, 7, FxRegions.FRAMES - 1]:
			var cell: Rect2 = _page.frame_region(kind, frame)
			assert_that(cell.size).is_equal(Vector2(FxRegions.CELL, FxRegions.CELL))
			_assert_equal_pixels(_page_pixels(cell), source.get_region(FxRegions.region(frame)))


func test_a_region_has_a_gutter_that_repeats_its_edge() -> void:
	# The look is the old atlas's: the border of a region is its own edge, so filtering never
	# samples a neighbour (and a mutant with no gutter would sample the next cell).
	var region: Rect2i = Rect2i(_page.life_region(&"steam", 1))
	var image: Image = _page.image()
	assert_int(Rect2i(_page.life_region(&"smoke", 0)).position.x).is_greater_equal(GUTTER)
	assert_int(Rect2i(_page.life_region(&"smoke", 0)).position.y).is_greater_equal(GUTTER)
	for step: int in range(1, GUTTER + 1):
		assert_that(image.get_pixel(region.position.x - step, region.position.y)).is_equal(
			image.get_pixelv(region.position)
		)
		var below: Vector2i = region.position + Vector2i(0, region.size.y - 1 + step)
		assert_that(image.get_pixelv(below)).is_equal(
			image.get_pixelv(region.position + Vector2i(0, region.size.y - 1))
		)


func test_the_page_is_within_2048_by_1024_and_regions_do_not_overlap() -> void:
	assert_int(_page.size().x).is_less_equal(FxPage.MAX_SIZE.x)
	assert_int(_page.size().y).is_less_equal(FxPage.MAX_SIZE.y)
	assert_that(_page.image().get_size()).is_equal(_page.size())
	var rects: Array[Rect2] = []
	for kind: StringName in LifeRegions.FRAMES:
		if LifeRegions.ATLAS[kind] == LifeRegions.Atlas.LIFE:
			for frame: int in LifeRegions.FRAMES[kind]:
				rects.append(_page.life_region(kind, frame))
	for index: int in rects.size():
		assert_bool(Rect2(Vector2.ZERO, Vector2(_page.size())).encloses(rects[index])).is_true()
		for other: int in range(index + 1, rects.size()):
			var padded: Rect2 = rects[index].grow(GUTTER)
			assert_bool(padded.intersects(rects[other].grow(GUTTER))).is_false()


func test_the_fifth_strip_still_fits_and_a_page_past_the_limit_names_what_it_leaves_out() -> void:
	var strips: Dictionary[StringName, Image] = FxPage.load_strips()
	for index: int in 4:  # With the one on disk: five strips, one per shelf of 1540 x 100.
		strips[StringName("fixture_%d" % index)] = _strip(index)
	var page: FxPage = FxPage.build(strips, true)
	assert_array(page.left_out()).is_empty()
	assert_int(page.size().y).is_less_equal(FxPage.MAX_SIZE.y)
	for kind: StringName in strips:
		assert_bool(page.has_region(FxPage.strip_key(kind))).is_true()
	# Past the limit: strips of 1536 x 96 until the page would pass 1024 high; the rest are named.
	var many: Dictionary[StringName, Image] = {}
	for index: int in 12:
		many[StringName("many_%d" % index)] = _strip(index)
	var full: FxPage = FxPage.build(many, true)
	assert_int(full.size().y).is_less_equal(FxPage.MAX_SIZE.y)
	assert_array(full.left_out()).is_not_empty()
	for kind: StringName in full.left_out():
		assert_bool(full.has_region(FxPage.strip_key(kind))).is_false()
	for kind: StringName in many:
		assert_bool(full.has_region(FxPage.strip_key(kind)) or full.left_out().has(kind)).is_true()


func test_a_fixture_strip_is_on_the_page_pixel_for_pixel() -> void:
	var strip: Image = _strip(2)
	var page: FxPage = FxPage.build({&"fixture": strip.duplicate()}, true)
	for frame: int in [0, 5, FxRegions.FRAMES - 1]:
		_assert_equal_pixels(
			_page_pixels_of(page, page.frame_region(&"fixture", frame)),
			strip.get_region(FxRegions.region(frame))
		)


func test_a_missing_strip_is_left_out_and_named_not_fatal() -> void:
	var strips: Dictionary[StringName, Image] = {&"gone": null, &"empty": Image.new()}
	strips[&"kept"] = _strip(1)
	var page: FxPage = FxPage.build(strips, true)
	assert_array(page.left_out()).contains_exactly([&"gone", &"empty"])
	assert_bool(page.has_region(FxPage.strip_key(&"gone"))).is_false()
	assert_that(page.frame_region(&"gone", 3)).is_equal(Rect2())
	assert_bool(page.has_region(FxPage.strip_key(&"kept"))).is_true()
	assert_bool(page.has_region(FxPage.effects_key(&"burst"))).is_true()  # The rest is intact.


func test_the_page_is_built_once_per_app_run() -> void:
	assert_object(FxPage.shared()).is_same(FxPage.shared())
	assert_object(FxPage.shared().texture()).is_same(FxPage.shared().texture())
	assert_object(FxPage.shared().texture()).is_not_null()
	assert_bool(FxPage.shared().image().is_empty()).is_true()  # No CPU copy in the game.


func test_each_host_paints_from_the_one_page_texture() -> void:
	var page_texture: ImageTexture = FxPage.shared().texture()
	var air: AirFx = auto_free(AirFx.new())
	assert_object(air.texture()).is_same(page_texture)
	assert_object(auto_free(ProjectileLayer.new())._page.texture()).is_same(page_texture)
	assert_object(auto_free(EffectsLayer.new())._page.texture()).is_same(page_texture)
	for path: String in ["res://game/view/AirFx.gd", "res://game/view/EffectsLayer.gd"]:
		var source: String = FileAccess.get_file_as_string(path)
		assert_int(source.count("draw_texture_rect_region(")).is_greater(0)
		assert_bool(source.contains("effects_atlas.svg")).is_false()
	var projectiles: String = FileAccess.get_file_as_string("res://game/view/ProjectileLayer.gd")
	assert_bool(projectiles.contains("effects_atlas.svg")).is_false()


## Each host's table of page regions names the right pictures: the shared page lays out as the one
## built here (same inputs), and every region a host draws holds its source's pixels, so a swapped
## name, a stale atlas rect or a wrong key shows (lens-2 of P763).
func test_each_host_draws_its_own_pictures_from_the_page() -> void:
	var effects_art: Image = (load(FxPage.EFFECTS_ART) as Texture2D).get_image()
	var life_art: Image = (load(LifeRegions.LIFE_ART) as Texture2D).get_image()
	var effects: EffectsLayer = auto_free(EffectsLayer.new())
	assert_int(effects._page_regions.size()).is_equal(EffectsLayer.REGIONS.size())
	for index: int in EffectsLayer.REGIONS.size():
		assert_that(effects._page_regions[index]).is_equal(
			_page.region(FxPage.effects_key(EffectsLayer.PAGE_KEYS[index]))
		)
		_assert_equal_pixels(
			_page_pixels(effects._page_regions[index]),
			effects_art.get_region(Rect2i(EffectsLayer.REGIONS[index]))
		)
	var shots: ProjectileLayer = auto_free(ProjectileLayer.new())
	_assert_equal_pixels(
		_page_pixels(shots._shell_on_page),
		effects_art.get_region(Rect2i(ProjectileLayer.SHELL_REGION))
	)
	var at_frame: int = 0
	for kind: StringName in shots._kind_names:  # Kind-major, the page's own regions.
		for frame: int in FxPage.PROJ_FRAMES:
			assert_that(shots._frame_regions[at_frame]).is_equal(_page.proj_region(kind, frame))
			at_frame += 1
	assert_int(shots._frame_regions.size()).is_equal(at_frame)
	var air: AirFx = auto_free(AirFx.new())
	add_child(air)  # Its table is made in `_ready`.
	var at: int = 0
	for kind: StringName in AirFx.EMITTERS:
		var sprite: StringName = LifeRegions.EMITTER_SPRITE[kind]
		if AirFx.FLIPBOOK_OF.has(sprite):  # P764: the stack smoke is the baked strip's cells.
			var strip: StringName = AirFx.FLIPBOOK_OF[sprite]
			var strip_art: Image = (load(FxRegions.path(strip)) as Texture2D).get_image()
			for frame: int in FxRegions.FRAMES:
				assert_that(air._regions[at]).is_equal(_page.frame_region(strip, frame))
				_assert_equal_pixels(
					_page_pixels(air._regions[at]), strip_art.get_region(FxRegions.region(frame))
				)
				at += 1
			continue
		for frame: int in LifeRegions.FRAMES[sprite]:
			assert_that(air._regions[at]).is_equal(_page.life_region(sprite, frame))
			_assert_equal_pixels(
				_page_pixels(air._regions[at]),
				life_art.get_region(LifeRegions.region(sprite, frame))
			)
			at += 1
	assert_int(air._regions.size()).is_equal(at)
	var ring: FxRing = FxRing.new()
	ring.setup([&"smoke", &"soot"], 2)
	at = 0
	for kind: StringName in [&"smoke", &"soot"]:
		for frame: int in LifeRegions.FRAMES[kind]:
			assert_that(ring._regions[at]).is_equal(_page.life_region(kind, frame))
			at += 1
	# A kind switched to its flipbook (P764) draws the strip's cells, in order.
	assert_bool(ring.set_flipbook(0, &"smoke")).is_true()
	for frame: int in FxRegions.FRAMES:
		assert_that(ring._regions[ring._first[0] + frame]).is_equal(
			_page.frame_region(&"smoke", frame)
		)


## Only a strip of FRAMES cells of CELL in a row goes on the page (`frame_region` reads it so): a
## wider, narrower or taller one is left out and named, so the page can never grow past 2048 wide.
func test_a_strip_of_the_wrong_size_is_left_out_and_named() -> void:
	var wide: Image = Image.create(3000, FxRegions.CELL, false, Image.FORMAT_RGBA8)
	var short: Image = Image.create(FxRegions.CELL * 8, FxRegions.CELL, false, Image.FORMAT_RGBA8)
	var tall: Image = Image.create(
		FxRegions.CELL * FxRegions.FRAMES, 120, false, Image.FORMAT_RGBA8
	)
	var strips: Dictionary[StringName, Image] = {&"wide": wide, &"short": short, &"tall": tall}
	strips[&"kept"] = _strip(3)
	var page: FxPage = FxPage.build(strips, true)
	assert_array(page.left_out()).contains_exactly([&"wide", &"short", &"tall"])
	assert_int(page.size().x).is_less_equal(FxPage.MAX_SIZE.x)
	assert_bool(page.has_region(FxPage.strip_key(&"kept"))).is_true()
	assert_that(FxPage.STRIP_SIZE).is_equal(Vector2i(1536, 96))


func _page_pixels(region: Rect2) -> Image:
	return _page_pixels_of(_page, region)


func _page_pixels_of(page: FxPage, region: Rect2) -> Image:
	assert_bool(region.size.x > 0.0 and region.size.y > 0.0).is_true()
	return page.image().get_region(Rect2i(region))


func _assert_equal_pixels(got: Image, want: Image) -> void:
	assert_that(got.get_size()).is_equal(want.get_size())
	want.convert(Image.FORMAT_RGBA8)
	(
		assert_bool(got.get_data() == want.get_data())
		. override_failure_message("the page's pixels differ from the source's")
		. is_true()
	)


## A strip of 1536 x 96 with a gradient of its own per `seed`.
func _strip(seed: int) -> Image:
	var image: Image = Image.create(
		FxRegions.CELL * FxRegions.FRAMES, FxRegions.CELL, false, Image.FORMAT_RGBA8
	)
	for y: int in image.get_height():
		for x: int in image.get_width():
			var red: float = float((x + seed * 37) % 256) / 255.0
			image.set_pixel(x, y, Color(red, float(y) / 96.0, float(seed) / 16.0, 1.0))
	return image
