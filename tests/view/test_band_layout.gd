extends GdUnitTestSuite
## The band's packing (row B9, `RuntimeAtlas.band_layout`): a bottom-left skyline, so a short cell
## fills the room under or beside the shorter cells of a row before a new row starts, never taller
## than `layout`'s shelves. The frames keep `layout` (their tests are `test_runtime_atlas.gd`).

const BAND_WIDTH: int = IsoAtlas.PAGE_MAX_PX
## Relief and props with the four corners and P656h's blend variants (lifted too), on shelves.
## Re-pinned for B21 (the ramps' back wall pieces), before: 514; and row 254, before: 528.
const MAIN_SHELF_ROWS: int = 538
## The same on `band_layout`'s skyline (B9, lit only, measured).
## Re-pinned for B21 (the ramps' back wall pieces). Before: 440.
## Row 254: the crests' taller head and shadow pieces (468 before).
const MAIN_BAND_ROWS: int = 490


func test_eight_tall_cells_and_nine_short_ones_need_no_extra_shelf() -> void:
	var cells: Array[Vector2i] = [Vector2i(128, 100)]
	for at: int in 7:
		cells.append(Vector2i(128, 60))
	for at: int in 9:
		cells.append(Vector2i(128, 20))
	var shelves: Array[Vector2i] = []
	assert_that(RuntimeAtlas.layout(cells, 1024, shelves)).is_equal(Vector2i(1024, 140))
	var places: Array[Vector2i] = [Vector2i(9, 9)]  # Replaced.
	assert_that(RuntimeAtlas.band_layout(cells, 1024, places)).is_equal(Vector2i(1024, 100))
	assert_int(places.size()).is_equal(cells.size())
	for at: int in 8:
		assert_that(places[at]).is_equal(Vector2i(128 * at, 0))
	# The short cells fill the 40 free rows under the 60-row cells, lowest and then leftmost first.
	for at: int in 9:
		assert_that(places[8 + at]).is_equal(Vector2i(128 * (1 + at % 7), 60 + 20 * (at / 7)))
	_assert_packed(cells, places, Vector2i(1024, 100))


func test_a_cell_goes_beside_a_taller_one_and_under_a_shorter_one() -> void:
	var cells: Array[Vector2i] = [
		Vector2i(20, 30), Vector2i(20, 10), Vector2i(12, 25), Vector2i(10, 8), Vector2i(8, 40)
	]
	var shelves: Array[Vector2i] = []
	assert_that(RuntimeAtlas.layout(cells, 30, shelves)).is_equal(Vector2i(30, 80))
	var places: Array[Vector2i] = []
	assert_that(RuntimeAtlas.band_layout(cells, 30, places)).is_equal(Vector2i(30, 65))
	assert_array(places).is_equal(
		[Vector2i(0, 0), Vector2i(0, 30), Vector2i(0, 40), Vector2i(20, 0), Vector2i(20, 8)]
	)
	_assert_packed(cells, places, Vector2i(30, 65))
	assert_that(RuntimeAtlas.band_layout([] as Array[Vector2i], 64, places)).is_equal(
		Vector2i(64, 0)
	)
	assert_array(places).is_empty()


func test_a_skyline_taller_than_the_shelves_keeps_the_shelves() -> void:
	# On the skyline the 6-wide cell sits on the 2-row one and the last cell over both: 12 rows.
	var cells: Array[Vector2i] = [Vector2i(3, 5), Vector2i(3, 2), Vector2i(6, 5), Vector2i(4, 5)]
	var places: Array[Vector2i] = []
	assert_that(RuntimeAtlas.band_layout(cells, 10, places)).is_equal(Vector2i(10, 10))
	assert_array(places).is_equal([Vector2i(0, 0), Vector2i(3, 0), Vector2i(0, 5), Vector2i(6, 5)])


func test_the_packing_is_the_same_each_time_and_never_taller_than_the_shelves() -> void:
	for seed_at: int in 12:
		var cells: Array[Vector2i] = _cells(seed_at)
		var first: Array[Vector2i] = []
		var page: Vector2i = RuntimeAtlas.band_layout(cells, 512, first)
		var second: Array[Vector2i] = []
		assert_that(RuntimeAtlas.band_layout(cells, 512, second)).is_equal(page)
		assert_array(second).is_equal(first)
		var shelves: Array[Vector2i] = []
		assert_int(page.y).is_less_equal(RuntimeAtlas.layout(cells, 512, shelves).y)
		_assert_packed(cells, first, page)


func test_the_real_band_does_not_grow_and_the_page_places_it_as_measured() -> void:
	var band: Dictionary[StringName, Image] = IsoAtlas.wall_band(_main_pieces())
	var cells: Array[Vector2i] = []
	for key: StringName in band:
		cells.append(RuntimeAtlas.cell_size(band[key].get_size()))
	var shelves: Array[Vector2i] = []
	var old_rows: int = RuntimeAtlas.layout(cells, BAND_WIDTH, shelves).y
	var places: Array[Vector2i] = []
	var page: Vector2i = RuntimeAtlas.band_layout(cells, BAND_WIDTH, places)
	print("band rows on main: %d shelves, %d stacked" % [old_rows, page.y])
	assert_int(old_rows).is_equal(MAIN_SHELF_ROWS)
	assert_int(page.y).is_equal(MAIN_BAND_ROWS)
	assert_int(IsoAtlas.band_rows(band)).is_equal(page.y)
	_assert_packed(cells, places, page)
	# One layout (P744): the page holds the frame and the band on one skyline, no taller than the
	# frame's shelf with the band stacked under it, and no two cells overlap.
	var frames: Dictionary[StringName, Image] = {
		&"frame": Image.create(36, 36, false, Image.FORMAT_RGBA8)
	}
	var atlas: RuntimeAtlas = RuntimeAtlas.build_images(frames, BAND_WIDTH, false, band)
	var size: Vector2i = Vector2i(atlas.texture().get_size())
	assert_int(size.y).is_less_equal(40 + page.y)
	var all_cells: Array[Vector2i] = [Vector2i(40, 40)]
	var all_places: Array[Vector2i] = [atlas.region(&"frame").position - Vector2i(2, 2)]
	for key: StringName in band:
		all_cells.append(RuntimeAtlas.cell_size(band[key].get_size()))
		all_places.append(atlas.region(key).position - Vector2i(2, 2))
		assert_that(atlas.region(key).size).is_equal(band[key].get_size())
	_assert_packed(all_cells, all_places, size)


func test_every_region_keeps_its_pixels_whether_or_not_the_band_shares_the_page() -> void:
	# P744's look rule: only the placement moves. Each region, gutter included (what the filter
	# samples), is the same texels on the plain page, on the joint page, and in the source image.
	var sources: Dictionary[StringName, Image] = {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 744
	for at: int in 40:
		sources[StringName("f%02d" % at)] = _noise(rng, 60 + rng.randi() % 200, 20 + at * 5)
	var band: Dictionary[StringName, Image] = {}
	for at: int in 30:
		band[StringName("b%02d" % at)] = _noise(rng, 30 + rng.randi() % 100, 10 + at * 3)
	band = IsoAtlas.wall_band(band)
	var plain: RuntimeAtlas = RuntimeAtlas.build_images(_copy(sources), 1024, true)
	var joint: RuntimeAtlas = RuntimeAtlas.build_images(_copy(sources), 1024, true, band)
	var gutter: Vector2i = Vector2i(RuntimeAtlas.GUTTER_PX, RuntimeAtlas.GUTTER_PX)
	assert_int(joint.image().get_height()).is_less(
		plain.image().get_height() + IsoAtlas.band_rows(band)
	)
	var moved: int = 0
	for key: StringName in sources:
		var was: Rect2i = plain.region(key)
		var now: Rect2i = joint.region(key)
		moved += int(was != now)
		_assert_same(plain.image(), was, joint.image(), now, gutter, String(key))
	for key: StringName in band:
		var now: Rect2i = joint.region(key)
		var alone: RuntimeAtlas = RuntimeAtlas.build_images({key: band[key]}, 1024, true)
		_assert_same(alone.image(), alone.region(key), joint.image(), now, gutter, String(key))
	print("P744: %d of %d source regions moved with the band" % [moved, sources.size()])


func test_the_joint_layout_fills_the_free_room_beside_the_sources() -> void:
	# Two 100-row cells fill the first shelf's height; a 20-wide band cell goes under the 10-row one.
	var cells: Array[Vector2i] = [Vector2i(40, 100), Vector2i(40, 100), Vector2i(20, 10)]
	var band_cells: Array[Vector2i] = [Vector2i(20, 20)]
	var places: Array[Vector2i] = []
	var band_places: Array[Vector2i] = []
	var page: Vector2i = RuntimeAtlas.joint_layout(cells, band_cells, 100, places, band_places)
	assert_that(page).is_equal(Vector2i(100, 100))
	var stacked: Vector2i = RuntimeAtlas.layout(cells, 100, [] as Array[Vector2i])
	assert_int(stacked.y + 20).is_greater(page.y)
	assert_int(places.size()).is_equal(3)
	assert_int(band_places.size()).is_equal(1)
	var all: Array[Vector2i] = places.duplicate()
	all.append_array(band_places)
	var every: Array[Vector2i] = cells.duplicate()
	every.append_array(band_cells)
	_assert_packed(every, all, page)
	var none: Array[Vector2i] = []
	assert_that(RuntimeAtlas.joint_layout(cells, none, 100, places, band_places)).is_equal(
		Vector2i(100, 100)
	)
	assert_array(band_places).is_empty()


func _noise(rng: RandomNumberGenerator, width: int, height: int) -> Image:
	var image: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y: int in height:
		for x: int in width:
			image.set_pixel(
				x, y, Color8(rng.randi() % 256, rng.randi() % 256, 90, 255 - (x + y) % 90)
			)
	return image


func _copy(images: Dictionary[StringName, Image]) -> Dictionary[StringName, Image]:
	var made: Dictionary[StringName, Image] = {}
	for key: StringName in images:
		made[key] = images[key].duplicate()
	return made


## `a` of `region_a` (grown by the gutter) equals `b` of `region_b`, texel for texel.
func _assert_same(
	a: Image, region_a: Rect2i, b: Image, region_b: Rect2i, gutter: Vector2i, name: String
) -> void:
	var grow: int = gutter.x
	var left: Image = a.get_region(region_a.grow(grow))
	var right: Image = b.get_region(region_b.grow(grow))
	(
		assert_bool(left.get_data() == right.get_data())
		. override_failure_message("%s: pixels changed with the layout" % name)
		. is_true()
	)


## No two padded cells overlap and every one lies inside `page`.
func _assert_packed(cells: Array[Vector2i], places: Array[Vector2i], page: Vector2i) -> void:
	assert_int(places.size()).is_equal(cells.size())
	var whole: Rect2i = Rect2i(Vector2i.ZERO, page)
	for first: int in cells.size():
		var cell: Rect2i = Rect2i(places[first], cells[first])
		assert_bool(whole.encloses(cell)).override_failure_message(str(cell)).is_true()
		for second: int in range(first + 1, cells.size()):
			var other: Rect2i = Rect2i(places[second], cells[second])
			assert_bool(cell.intersects(other)).override_failure_message(str(cell)).is_false()


## A fixed mix of 60 cells from `seed_at` (no randomness): odd seeds tallest first, even as made.
func _cells(seed_at: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for at: int in 60:
		var mix: int = (at * 37 + seed_at * 101) % 97
		cells.append(Vector2i(12 + mix % 61, 8 + (mix * 13) % 89))
	if seed_at % 2 == 1:
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y > b.y)
	return cells


func _main_pieces() -> Dictionary[StringName, Image]:
	var layer: WallLayer = auto_free(WallLayer.new())
	return layer.load_pieces(&"")
