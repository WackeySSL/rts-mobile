extends GdUnitTestSuite
## The per-match atlas bake (plan P113, ADR 0023 sections 2 and 5). Crafted SVG text, read through
## the `reader` seam, pins the colour step (each player's triad exactly where the key triad was and
## nothing else changed), the gutters, the sharing of a frame no key colour touches and the player
## index of `region`; crafted canvases pin the scale rule (`fit_scale`) end to end; the real
## blockouts of both factions pin the pages (two, at most 4096 a side, for two players) and that the
## engine rasterises every frame to the size the rule counts on. Read from `image()` (a bake with
## `keep_image`), never the texture. The push_error paths (a player without valid art, a frame
## without text) are not tested on purpose: they print "ERROR:" even when a test asserts them,
## which the error scan of verify.sh and CI turns into a failure (ADR 0002, Consequences).

const KEY: PackedStringArray = ["#F07AF0", "#D234D2", "#9A1F9A"]  ## The sentinel key triad.
const ARKTISK: PackedStringArray = ["#62D6EE", "#1FA6C8", "#137C99"]
const KARMIN: PackedStringArray = ["#F26A5E", "#CF3A2E", "#922219"]
const GREY: String = "#808080"
const SMALL: Vector2i = Vector2i(16, 4)  ## The crafted hull: four stripes of 4 px.
const GUTTER: int = RuntimeAtlas.GUTTER_PX
const FRAME: Vector2i = Vector2i(8, 4)  ## A crafted vehicle frame: a direction colour, a stripe.
const HEAD: String = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">'
const BLOCK: String = '<polygon points="%d,0 %d,0 %d,%d %d,%d" fill="%s"/>'


func test_each_players_triad_stands_exactly_where_the_key_triad_was_and_nothing_else_changed(
) -> void:
	var sheet: IsoSheetDef = _sheet(&"crafted", &"fossil", SMALL)
	var atlas: IsoAtlas = _bake([sheet], [_art(KEY, KEY), _art(KEY, ARKTISK)])
	# Player 0 wears the key triad, player 1 Arktisk: its stripes are the triad, the grey one stays.
	var first: Image = _page(atlas, &"crafted", &"hull", 0)
	var second: Image = _page(atlas, &"crafted", &"hull", 1)
	assert_array(_stripes(first)).is_equal([KEY[0], KEY[1], KEY[2], GREY])
	assert_array(_stripes(second)).is_equal([ARKTISK[0], ARKTISK[1], ARKTISK[2], GREY])
	# Every pixel is what the rasteriser makes of the hand-recoloured text, edges included.
	assert_that(first.get_data()).is_equal(_raster(_hull(KEY)).get_data())
	assert_that(second.get_data()).is_equal(_raster(_hull(ARKTISK)).get_data())


func test_a_triad_that_holds_other_key_colours_is_baked_in_one_pass() -> void:
	var turned: PackedStringArray = [KEY[1], KEY[2], KEY[0]]
	var atlas: IsoAtlas = _bake([_sheet(&"crafted", &"fossil", SMALL)], [_art(KEY, turned)])
	assert_array(_stripes(_page(atlas, &"crafted", &"hull", 0))).is_equal(
		[KEY[1], KEY[2], KEY[0], GREY]
	)


func test_a_gutter_round_each_region_repeats_its_edge_and_no_two_cells_touch() -> void:
	var sheet: IsoSheetDef = _sheet(&"crafted", &"fossil", SMALL)
	var atlas: IsoAtlas = _bake([sheet], [_art(KEY, KEY), _art(KEY, ARKTISK)])
	# The hulls are on the sorted page, the one shadow they share on the other (P237).
	var hulls: Array[Rect2i] = _rects(atlas, [&"hull"], 2)
	var shadows: Array[Rect2i] = _rects(atlas, [&"shadow"], 2)
	assert_array(hulls).has_size(2)
	assert_array(shadows).has_size(1)
	_assert_gutters(atlas.image(IsoAtlas.PAGE_SORTED), hulls)
	_assert_gutters(atlas.image(IsoAtlas.PAGE_UNSORTED), shadows)


func _assert_gutters(image: Image, rects: Array[Rect2i]) -> void:
	for rect: Rect2i in rects:
		for y: int in rect.size.y:
			var left: Color = image.get_pixel(rect.position.x, rect.position.y + y)
			var right: Color = image.get_pixel(rect.end.x - 1, rect.position.y + y)
			for step: int in GUTTER:
				var at_left: Color = image.get_pixel(
					rect.position.x - 1 - step, rect.position.y + y
				)
				assert_that(at_left).is_equal(left)
				assert_that(image.get_pixel(rect.end.x + step, rect.position.y + y)).is_equal(right)
	for first: int in rects.size():
		for second: int in range(first + 1, rects.size()):
			assert_bool(rects[first].grow(GUTTER).intersects(rects[second].grow(GUTTER))).is_false()


func test_a_frame_no_key_colour_touches_is_baked_once_for_the_players_of_a_faction() -> void:
	var sheet: IsoSheetDef = _sheet(&"crafted", &"fossil", SMALL)
	var atlas: IsoAtlas = _bake([sheet], [_art(KEY, KEY), _art(KEY, ARKTISK), _art(KEY, KARMIN)])
	var shadow: Rect2i = atlas.region(&"crafted", &"shadow", -1, 0)
	assert_bool(shadow.has_area()).is_true()
	assert_that(atlas.region(&"crafted", &"shadow", -1, 1)).is_equal(shadow)
	assert_that(atlas.region(&"crafted", &"shadow", -1, 2)).is_equal(shadow)
	assert_array(_rects(atlas, [&"hull"], 3)).has_size(3)  # The hulls differ by player.


func test_a_player_has_regions_only_for_the_frames_of_its_own_faction() -> void:
	var fossil: IsoSheetDef = _sheet(&"crafted", &"fossil", SMALL)
	var renew: IsoSheetDef = _sheet(&"other", &"renew", SMALL)
	var players: Array[IsoPlayerArt] = [_art(KEY, ARKTISK), _art(ARKTISK, KARMIN, &"renew")]
	var atlas: IsoAtlas = _bake([fossil, renew], players)
	assert_bool(atlas.region(&"crafted", &"hull", -1, 0).has_area()).is_true()
	assert_bool(atlas.region(&"other", &"hull", -1, 1).has_area()).is_true()
	assert_that(atlas.region(&"crafted", &"hull", -1, 1)).is_equal(Rect2i())
	assert_that(atlas.region(&"other", &"hull", -1, 0)).is_equal(Rect2i())
	assert_that(atlas.region(&"crafted", &"turret", -1, 0)).is_equal(Rect2i())
	assert_that(atlas.region(&"crafted", &"hull", 3, 0)).is_equal(Rect2i())
	assert_that(atlas.region(&"crafted", &"hull", -1, 7)).is_equal(Rect2i())


func test_the_scale_falls_by_seven_eighths_until_the_page_fits_4096() -> void:
	var thirty_two: Array[Vector2i] = []
	thirty_two.resize(32)
	thirty_two.fill(Vector2i(1000, 1000))
	# Cells are the rasterised size and 4 px: 1004, 879, 770 and 674 wide at scale 1, 7/8, 49/64 and
	# 343/512, which fit 4, 4, 5 and 6 to a 4096 shelf, so the 32 take 8, 8, 7 and 6 shelves:
	# 8032, 7032, 5390 and 4044 px, and only the last fits.
	assert_float(IsoAtlas.fit_scale(thirty_two, 1.0)).is_equal_approx(343.0 / 512.0, 1e-9)
	assert_that(IsoAtlas.page_size(thirty_two, 1.0)).is_equal(Vector2i(4096, 8032))
	assert_that(IsoAtlas.page_size(thirty_two, 343.0 / 512.0)).is_equal(Vector2i(4096, 4044))
	# Sixteen fit at once; a request is never raised; a canvas wider than the page lowers the scale.
	assert_float(IsoAtlas.fit_scale(thirty_two.slice(0, 16), 1.0)).is_equal(1.0)
	assert_float(IsoAtlas.fit_scale(thirty_two, 0.5)).is_equal(0.5)
	var wide: Array[Vector2i] = [Vector2i(5000, 10)]
	assert_float(IsoAtlas.fit_scale(wide, 1.0)).is_equal_approx(49.0 / 64.0, 1e-9)


func test_when_no_scale_down_to_the_floor_fits_the_atlas_is_empty() -> void:
	var huge: Array[Vector2i] = [Vector2i(20000, 20000)]
	assert_float(IsoAtlas.fit_scale(huge, 1.0)).is_equal(0.0)
	assert_float(IsoAtlas.fit_scale(huge, 0.2)).is_equal(0.0)  # Asked for below the floor.
	assert_float(IsoAtlas.fit_scale([] as Array[Vector2i], 1.0)).is_equal(1.0)  # Nothing to fit.
	var atlas: IsoAtlas = _bake(
		[_sheet(&"crafted", &"fossil", Vector2i(20000, 20000))], [_art(KEY, KEY)]
	)
	assert_bool(atlas.is_empty()).is_true()
	assert_float(atlas.bake_scale()).is_equal(0.0)
	assert_object(atlas.texture()).is_null()
	assert_that(atlas.page_px()).is_equal(Vector2i.ZERO)
	assert_that(atlas.region(&"crafted", &"hull", -1)).is_equal(Rect2i())


func test_a_bake_that_would_not_fit_is_rasterised_at_the_lowered_scale() -> void:
	# Three distinct frames of 3000 x 1500: at scale 1 the cells are 1504 tall, so two fit one page
	# and the third does not; at 7/8 they are 1317 tall and all three do, 3951 px.
	var sheet: IsoSheetDef = _sheet(&"big", &"fossil", Vector2i(3000, 1500), false)
	var players: Array[IsoPlayerArt] = [_art(KEY, KEY), _art(KEY, ARKTISK), _art(KEY, KARMIN)]
	var atlas: IsoAtlas = _bake([sheet], players, 1.0, Vector2i(3000, 1500))
	assert_float(atlas.bake_scale()).is_equal(0.875)
	assert_that(atlas.page_px()).is_equal(Vector2i(4096, 3951))
	for player: int in 3:
		assert_that(atlas.region(&"big", &"hull", -1, player).size).is_equal(Vector2i(2625, 1313))
	assert_that(atlas.region(&"big", &"hull", -1, 0)).is_not_equal(
		atlas.region(&"big", &"hull", -1, 1)
	)


## P237: one scale fits both pages, the lowest of each page's `fit_scale`. A tall page 2 (64 shadow
## frames of 1000 x 500 px, 16 shelves of 504 at scale 1) beside a tiny page 1 alone lowers it.
func test_a_page_two_that_does_not_fit_lowers_the_scale_for_both_pages() -> void:
	var sheet: IsoSheetDef = _sheet(&"tall", &"fossil", SMALL)
	sheet.counts = PackedInt32Array([1, 16])
	sheet.frames = PackedInt32Array([1, 4])
	sheet.sizes = PackedInt32Array([SMALL.x, SMALL.y, 1000, 500])
	var players: Array[IsoPlayerArt] = [_art(KEY, KEY)]
	var big: String = HEAD % [1000, 500] + _block(0, 1000, 500, "#000000") + "</svg>"
	var small: Callable = _reader(SMALL)
	var reader: Callable = func(path: String) -> String:
		return big if path.contains("_shadow") else small.call(path)
	var shadows: Array[Vector2i] = []
	shadows.resize(64)
	shadows.fill(Vector2i(1000, 500))
	var want: float = IsoAtlas.fit_scale(shadows, 1.0)
	assert_float(want).is_less(1.0)
	assert_int(IsoAtlas.planned_page([sheet], players, 1.0, reader).y).is_less(64)  # Page 1 is tiny.
	var atlas: IsoAtlas = IsoAtlas.build([sheet], players, 1.0, true, reader)
	assert_float(atlas.bake_scale()).is_equal(want)
	for page: int in IsoAtlas.PAGES:
		assert_int(atlas.page_px(page).x).is_equal(IsoAtlas.PAGE_MAX_PX)
		assert_int(atlas.page_px(page).y).is_between(1, IsoAtlas.PAGE_MAX_PX)
	# The planner and the bake agree page by page at the scale the bake kept.
	for page: int in IsoAtlas.PAGES:
		var planned: Vector2i = IsoAtlas.planned_page([sheet], players, want, reader, page)
		assert_that(planned).is_equal(atlas.page_px(page))


func test_the_real_blockouts_of_both_factions_with_two_players_fit_one_page_at_full_scale() -> void:
	var sheets: Array[IsoSheetDef] = IsoAtlas.load_sheets()
	var atlas: IsoAtlas = IsoAtlas.build(sheets, _real_players(), 1.0)
	assert_bool(atlas.is_empty()).is_false()
	assert_float(atlas.bake_scale()).is_equal(1.0)
	assert_int(atlas.page_px().x).is_equal(IsoAtlas.PAGE_MAX_PX)
	assert_int(atlas.page_px().y).is_between(1, IsoAtlas.PAGE_MAX_PX)
	assert_that(atlas.texture().get_size()).is_equal(Vector2(atlas.page_px()))
	assert_bool(atlas.image().is_empty()).is_true()  # The CPU page is dropped after the upload.
	assert_float(atlas.bake_ms()).is_greater(0.0)
	_assert_every_frame_has_its_rasterised_size(atlas, sheets, 1.0)
	# The page budget test (P137) plans the page from the files: it is this page, canvases of every
	# size packed in the order of the bake.
	assert_that(IsoAtlas.planned_page(sheets, _real_players(), 1.0)).is_equal(atlas.page_px())
	var planned2: Vector2i = IsoAtlas.planned_page(
		sheets, _real_players(), 1.0, Callable(), IsoAtlas.PAGE_UNSORTED
	)
	assert_that(planned2).is_equal(atlas.page_px(IsoAtlas.PAGE_UNSORTED))


func test_every_real_frame_comes_out_of_the_engine_at_the_size_the_rule_counts() -> void:
	var sheets: Array[IsoSheetDef] = IsoAtlas.load_sheets()
	var atlas: IsoAtlas = IsoAtlas.build(sheets, _real_players(), 49.0 / 64.0)
	assert_float(atlas.bake_scale()).is_equal(49.0 / 64.0)  # It fits, so the request is kept.
	_assert_every_frame_has_its_rasterised_size(atlas, sheets, 49.0 / 64.0)
	# The planned page at the scale the bake kept is the page it made (another packing than at 1.0).
	assert_that(IsoAtlas.planned_page(sheets, _real_players(), 49.0 / 64.0)).is_equal(
		atlas.page_px()
	)


func test_the_planned_page_of_a_mirror_match_is_the_page_of_its_bake() -> void:
	# Two Derrick League players, the second in another triad, so no frame is shared but the
	# shadows (P137's budget test plans the mirror pages from the files).
	var sheets: Array[IsoSheetDef] = IsoAtlas.load_sheets()
	var players: Array[IsoPlayerArt] = [_art(KEY, KEY), _art(KEY, ARKTISK)]
	var atlas: IsoAtlas = IsoAtlas.build(sheets, players, 0.5)
	assert_float(atlas.bake_scale()).is_equal(0.5)
	assert_that(IsoAtlas.planned_page(sheets, players, 0.5)).is_equal(atlas.page_px())


func test_a_real_frame_is_read_from_its_file_and_recoloured_for_each_player() -> void:
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	# An SVG sheet: every building is pre-rendered now (the Facet gun turret and flak tower since
	# P647b); their PNG path is test_iso_atlas_png's. A unit's hull stays SVG.
	var sheet: IsoSheetDef = index.sheet(&"light_tank")
	var players: Array[IsoPlayerArt] = [_art(KEY, KEY), _art(KEY, KARMIN)]
	var atlas: IsoAtlas = IsoAtlas.build([sheet], players, 1.0, true)
	var text: String = FileAccess.get_file_as_string(sheet.path(&"hull", 0))
	assert_bool(text.contains(KEY[1])).is_true()  # The art paints its team zone in the key triad.
	# A vehicle's frame is stored in its box, at bake 1.0 the same pixels as the raster's crop.
	var box: Rect2i = sheet.frame_box(&"hull", 0)
	var own: Image = atlas.image().get_region(atlas.region(&"light_tank", &"hull", 0, 0))
	var other: Image = atlas.image().get_region(atlas.region(&"light_tank", &"hull", 0, 1))
	assert_that(own.get_data()).is_equal(_raster(text).get_region(box).get_data())
	assert_that(other.get_data()).is_equal(
		_raster(players[1].recolour(text)).get_region(box).get_data()
	)
	assert_that(other.get_data()).is_not_equal(own.get_data())


func test_the_index_loads_every_sheet_of_both_factions() -> void:
	var sheets: Array[IsoSheetDef] = IsoAtlas.load_sheets()
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	assert_int(sheets.size()).is_equal(index.sheets.size())
	var per_faction: Dictionary[StringName, int] = {&"fossil": 0, &"renew": 0}
	for sheet: IsoSheetDef in sheets:
		per_faction[sheet.faction] += 1
		var first: int = sheet.directions(&"hull")[0]
		assert_bool(FileAccess.file_exists(sheet.path(&"hull", first))).is_true()
	assert_int(per_faction[&"fossil"]).is_equal(28)  # 14 + 3 + 2 aircraft + 5 + 1 captive + Spudder
	# 14 + 3 + 2 aircraft + 5 more + 1 captive + the Hubcar (P858); the transport and the drone squad
	# (P266) make 28 of each.
	assert_int(per_faction[&"renew"]).is_equal(28)


func test_every_direction_of_a_part_holds_its_own_frame_for_each_player() -> void:
	# A hull of 16 directions and a turret of 8 (d00, d02, ... d14), each frame painted in the colour
	# of its part and its d<NN> number beside a key stripe, for two players.
	var sheet: IsoSheetDef = _vehicle_sheet()
	var players: Array[IsoPlayerArt] = [_art(KEY, KEY), _art(KEY, ARKTISK)]
	var atlas: IsoAtlas = IsoAtlas.build([sheet], players, 1.0, true, _vehicle_reader())
	var rects: Array[Rect2i] = []
	for player: int in players.size():
		for part_name: String in sheet.parts:
			var part: StringName = StringName(part_name)
			for dir: int in sheet.directions(part):
				var rect: Rect2i = atlas.region(&"rover", part, dir, player)
				var frame: Image = atlas.image().get_region(rect)
				var label: String = "%s d%02d of player %d" % [part, dir, player]
				assert_that(rect.size).override_failure_message(label).is_equal(FRAME)
				assert_bool(rects.has(rect)).override_failure_message(label).is_false()
				rects.append(rect)
				var own: String = "#" + frame.get_pixel(2, 2).to_html(false).to_upper()
				var stripe: String = "#" + frame.get_pixel(6, 2).to_html(false).to_upper()
				assert_str(own).override_failure_message(label).is_equal(_paint(part, dir))
				assert_str(stripe).override_failure_message(label).is_equal(
					players[player].triad[1]
				)
	assert_int(rects.size()).is_equal(2 * (16 + 8))


func test_a_real_frame_of_each_direction_is_the_file_of_that_direction() -> void:
	# A 16-direction hull and turret (light tank) and an 8-direction squad hull, at three of their
	# listed directions each: the region holds the recoloured file of that d<NN>, not of another.
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	var tank: IsoSheetDef = index.sheet(&"light_tank")
	var squad: IsoSheetDef = index.sheet(&"rifle_squad")
	var player: IsoPlayerArt = _art(KEY, KARMIN)
	var atlas: IsoAtlas = IsoAtlas.build([tank, squad], [player], 0.5, true)
	assert_float(atlas.bake_scale()).is_equal(0.5)
	_assert_directions_are_their_files(atlas, tank, &"hull", [0, 4, 10], player, 0.5)
	_assert_directions_are_their_files(atlas, tank, &"turret", [0, 4, 10], player, 0.5)
	_assert_directions_are_their_files(atlas, squad, &"hull", [0, 2, 10], player, 0.5)
	for sheet: IsoSheetDef in [tank, squad]:
		var next: int = sheet.directions(&"hull")[1]
		var first: Image = atlas.image().get_region(atlas.region(sheet.art_id, &"hull", 0, 0))
		var second: Image = atlas.image().get_region(atlas.region(sheet.art_id, &"hull", next, 0))
		assert_that(second.get_data()).is_not_equal(first.get_data())


## The crafted sheet of one art id: a hull and, unless `with_shadow` is off, its shadow; one frame
## each, of `canvas` px.
func _sheet(
	art_id: StringName, faction: StringName, canvas: Vector2i, with_shadow: bool = true
) -> IsoSheetDef:
	var sheet: IsoSheetDef = IsoSheetDef.new()
	sheet.art_id = art_id
	sheet.faction = faction
	sheet.category = &"bld"
	sheet.footprint = 1
	var parts: int = 2 if with_shadow else 1
	for part: int in parts:
		sheet.parts.append(["hull", "shadow"][part])
		sheet.counts.append(1)
		sheet.sizes.append_array([canvas.x, canvas.y])
		sheet.anchors.append_array([0, 0])
	return sheet


## The crafted sheet of a vehicle: a hull of 16 directions and a turret of 8, `FRAME` px each.
func _vehicle_sheet() -> IsoSheetDef:
	var sheet: IsoSheetDef = IsoSheetDef.new()
	sheet.art_id = &"rover"
	sheet.faction = &"fossil"
	sheet.category = &"veh"
	sheet.parts = PackedStringArray(["hull", "turret"])
	sheet.counts = PackedInt32Array([16, 8])
	sheet.sizes = PackedInt32Array([FRAME.x, FRAME.y, FRAME.x, FRAME.y])
	sheet.anchors = PackedInt32Array([0, 0, 0, 0])
	return sheet


## The colour a crafted vehicle frame is painted in: unique to its part and its d<NN> number.
func _paint(part: StringName, dir: int) -> String:
	return "#%02X%02X30" % [0x40 if part == &"hull" else 0x80, 8 + 16 * dir]


## The crafted vehicle frames: the left half in `_paint` of the part and direction the path names
## (`rover_<part>_d<NN>.svg`), the right half a key stripe the player recolours.
func _vehicle_reader() -> Callable:
	return func(path: String) -> String:
		var file: String = path.get_file().get_basename()
		var part: StringName = &"turret" if file.contains("_turret_") else &"hull"
		var dir: int = file.substr(file.length() - 2).to_int()
		return (
			HEAD % [FRAME.x, FRAME.y]
			+ _block(0, 4, FRAME.y, _paint(part, dir))
			+ _block(4, 8, FRAME.y, KEY[1])
			+ "</svg>"
		)


## `HEAD` and one block of `colour` from `left` to `right` across `height` rows.
func _block(left: int, right: int, height: int, colour: String) -> String:
	return BLOCK % [left, right, right, height, left, height, colour]


## The crafted hull of SMALL: three stripes in the colours of `triad` and a grey one.
func _hull(triad: PackedStringArray) -> String:
	var text: String = HEAD % [SMALL.x, SMALL.y]
	for stripe: int in 3:
		text += _block(4 * stripe, 4 * stripe + 4, SMALL.y, triad[stripe])
	return text + _block(12, 16, SMALL.y, GREY) + "</svg>"


func _shadow() -> String:
	return HEAD % [SMALL.x, SMALL.y] + _block(0, 16, SMALL.y, "#000000") + "</svg>"


## The crafted frames: the key-coloured stripes for SMALL, one key-coloured block for any other
## canvas, and a shadow without a key colour.
func _reader(canvas: Vector2i) -> Callable:
	var hull: String = _hull(KEY)
	if canvas != SMALL:
		hull = HEAD % [canvas.x, canvas.y] + _block(0, canvas.x, canvas.y, KEY[1]) + "</svg>"
	return func(path: String) -> String: return _shadow() if path.contains("_shadow") else hull


func _art(
	key: PackedStringArray, triad: PackedStringArray, faction: StringName = &"fossil"
) -> IsoPlayerArt:
	return IsoPlayerArt.make(faction, key, triad)


func _bake(
	sheets: Array[IsoSheetDef],
	players: Array[IsoPlayerArt],
	scale: float = 1.0,
	canvas: Vector2i = SMALL
) -> IsoAtlas:
	return IsoAtlas.build(sheets, players, scale, true, _reader(canvas))


## The page pixels of one frame of one player.
func _page(atlas: IsoAtlas, art_id: StringName, part: StringName, player: int) -> Image:
	return atlas.image().get_region(atlas.region(art_id, part, -1, player))


## The colours at the middle of the four stripes of a SMALL frame, "#RRGGBB".
func _stripes(image: Image) -> Array[String]:
	var colours: Array[String] = []
	for stripe: int in 4:
		colours.append("#" + image.get_pixel(4 * stripe + 2, 2).to_html(false).to_upper())
	return colours


## The distinct regions of the crafted art id's `parts` for the first `players` players.
func _rects(atlas: IsoAtlas, parts: Array[StringName], players: int) -> Array[Rect2i]:
	var rects: Array[Rect2i] = []
	for part: StringName in parts:
		for player: int in players:
			var rect: Rect2i = atlas.region(&"crafted", part, -1, player)
			if not rects.has(rect):
				rects.append(rect)
	return rects


func _raster(text: String, scale: float = 1.0) -> Image:
	var image: Image = Image.new()
	assert_int(image.load_svg_from_string(text, scale)).is_equal(OK)
	return image


## Player 0 the Derrick League in its own Signal triad, player 1 the Lumen Accord in Arktisk.
func _real_players() -> Array[IsoPlayerArt]:
	return [_art(KEY, KEY), _art(ARKTISK, ARKTISK, &"renew")]


## The regions of `sheet`'s `part` at `dirs` hold the recoloured text of the file of that very
## direction, rasterised at `scale`.
func _assert_directions_are_their_files(
	atlas: IsoAtlas,
	sheet: IsoSheetDef,
	part: StringName,
	dirs: Array[int],
	player: IsoPlayerArt,
	scale: float
) -> void:
	for dir: int in dirs:
		assert_bool(sheet.directions(part).has(dir)).is_true()
		var text: String = FileAccess.get_file_as_string(sheet.path(part, dir))
		var whole: Image = _raster(player.recolour(text), scale)
		# A directional frame is the crop of its box out of the untrimmed raster (P306).
		var crop: Rect2i = IsoAtlas.trim_rect(
			sheet.frame_size(part),
			sheet.frame_box(part, dir, 0),
			scale * IsoAtlas.part_factor(part)
		)
		var want: Image = whole.get_region(crop)
		var got: Image = atlas.image().get_region(atlas.region(sheet.art_id, part, dir, 0))
		(
			assert_that(got.get_data())
			. override_failure_message("%s %s d%02d" % [sheet.art_id, part, dir])
			. is_equal(want.get_data())
		)


## Each frame of each player's faction has a region of the size of its crop (`trim_rect`) of the
## raster the engine makes of its canvas (`raster_size`), which is what the scale rule counted
## before anything was rasterised.
func _assert_every_frame_has_its_rasterised_size(
	atlas: IsoAtlas, sheets: Array[IsoSheetDef], scale: float
) -> void:
	var factions: Array[StringName] = [&"fossil", &"renew"]
	var frames: int = 0
	for player: int in factions.size():
		for sheet: IsoSheetDef in sheets:
			if sheet.faction != factions[player] or sheet.mission_only:
				continue
			for part_name: String in sheet.parts:
				var part: StringName = StringName(part_name)
				for dir: int in sheet.directions(part):
					for frame: int in sheet.frame_count(part):
						var want: Vector2i = (
							IsoAtlas
							. trim_rect(
								sheet.frame_size(part),
								sheet.frame_box(part, dir, frame),
								scale * IsoAtlas.part_factor(part)
							)
							. size
						)
						var region: Rect2i = atlas.region(sheet.art_id, part, dir, player, frame)
						(
							assert_that(region.size)
							. override_failure_message(
								"%s %s %d f%d" % [sheet.art_id, part, dir, frame]
							)
							. is_equal(want)
						)
						frames += 1
	# The 480 frames of the blockouts, the squads' poses (P139): 2 factions x 2 squads x 8
	# directions x (4 walk + 2 idle) frames, and the buildings' `anim` frames (P143): 16 + 16 + 6 +
	# 4 + 4 + 4 + 2 + 2, and the KRITISK patches of P158a (the Derrick League) and P158b (the Lumen
	# Accord): 2 factions x 8 buildings x 1 stage = 16 frames (no SKADET patch, P202), and the two
	# space centres (P236):
	# the Skyrig's hull, 16 lift frames, KRITISK patch and shadow, the Zenith's hull, 12 lift
	# frames, patch and shadow (no SKADET patch, ADR 0034) = 19 + 15 = 34 frames, and the two anti-air
	# buildings (P239b): hull, 16 head frames, KRITISK patch and shadow each = 2 x 19 = 38 frames.
	# The two airfields (P245b): hull, KRITISK patch and shadow each = 2 x 3 = 6 frames, and the four
	# aircraft (P245): 16 hull and 16 shadow frames each = 4 x 32 = 128 frames, and the two engineering
	# centres (P249): hull, KRITISK patch and shadow each = 2 x 3 = 6 frames, and the two ground
	# carriers (P291): 16 hull and 16 shadow frames each = 2 x 32 = 64 frames, and the two
	# minelayers (P292): another 64 frames, and the two repair buildings (P279): hull, 8 anim frames,
	# KRITISK patch and shadow each = 2 x 11 = 22 frames, and the two medic squads (P280): hull 8,
	# walk 32, idle 16 and shadow 8 each = 2 x 64 = 128 frames. The mission captives (P728) are
	# mission-only: a build without `include` has none of their frames. The Hubcar (P858) and the
	# Spudder (P857): 16 hull and 16 shadow frames each = 64. The Motor Hall's door (P798): 3 frames.
	# The Heavy Yard's door (P799b): 3 frames. The HQ vehicles' brace frames (P864): 3 each = 6.
	# The Heavy Yard's east door (P809a): 3 frames, and the Motor Hall's (P809b): 3 frames. The Oil
	# Works' dock arm (P805): 5 frames, and the Salt Hall's (P803): 5 frames; their east arms
	# (P807): 2 x 5 = 10. The Facet gun turret and flak tower's `head_dmg2` frames (P647b,
	# row 114): 2 x 16 = 32.
	# The Ironward defence tower and AA tower's `head_dmg2` frames (row 114c): 2 x 16 = 32.
	# The transports (P266): 16 hull and 16 shadow frames each = 64, and the drone squads: 8 and 8
	# each = 32. Their main rotors (row 209): blades and blur, one view, on the Skyhauler, the
	# Ferrywing and the Hoist Crew = 3 x 2 = 6.
	assert_int(frames).is_equal(
		(
			480
			+ 192
			+ 54
			+ 16
			+ 34
			+ 38
			+ 6
			+ 128
			+ 6
			+ 64
			+ 64
			+ 22
			+ 128
			+ 64
			+ 3
			+ 3
			+ 6
			+ 3
			+ 3
			+ 5
			+ 5
			+ 10
			+ 32
			+ 32
			+ 64
			+ 32
			+ 6
		)
	)
