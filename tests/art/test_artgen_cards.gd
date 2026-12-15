extends GdUnitTestSuite
## The item cards the generator writes and the selection mark's ticks (plan row P99b, UF2, ADR 0023
## sections 3 and 5, STYLE.md "Generated art" and "Feedback markers"): a card is a 128 px dark plate
## with a faint 2:1 grid, a corner in the faction's key colour and the type's default view with its
## cast shadow, in polygons only; a tick is two arms along the 2:1 diamond's edges, a 2 dp white
## stroke on a 1 dp dark edge.

const CARD_PX: int = 128
const PLATE: Color = Color("1C2127")
const RIM: Color = Color("2F363D")
const GRID: Color = Color("2A3036")
const ALLOWED_TAGS: Array[String] = ["svg", "defs", "linearGradient", "stop", "g", "polygon"]
const EDGE_PX: int = 5  ## The band along the card's edge that only the plate may touch.
const PICTURE_SHARE: Vector2 = Vector2(0.05, 0.6)  ## Of the inner plate, covered by the picture.
const KEY_CORNER_AT: Vector2i = Vector2i(10, 10)
const SMALL_PX: int = 32
const MIN_SPREAD: float = 60.0  ## Luminance, 5th to 95th percentile, 0 to 255.


func test_every_type_has_a_card_of_128_px_made_of_polygons_in_its_own_factions_colours() -> void:
	var tags: RegEx = RegEx.create_from_string("<([a-zA-Z]+)")
	for path: String in ArtGen.model_paths():
		var model: ArtModel = load(path) as ArtModel
		if ArtGen.owned(model.art_id):  # A PNG card (ADR 0053 section 5): test_bake_card.
			continue
		var card: String = FileAccess.get_file_as_string(ArtGen.icon_path(model))
		var lines: PackedStringArray = card.split("\n")
		assert_str(lines[0]).contains(ArtGen.MARKER)
		assert_str(lines[0]).contains(String(model.art_id))
		assert_str(lines[1]).contains('width="128" height="128" viewBox="0 0 128 128"')
		assert_int(card.length()).override_failure_message(path).is_less(64 * 1024)
		for found: RegExMatch in tags.search_all(card):
			assert_array(ALLOWED_TAGS).override_failure_message(path).contains(
				[found.get_string(1)]
			)
		var own: String = ArtPalette.tone(model.faction, ArtPalette.FACTION, ArtPalette.LEFT)
		assert_bool(card.contains(own)).is_true()
		# A card is no player's: the sentinel key never shows, a team zone wears the faction colour.
		for key: String in ArtPalette.SENTINEL:
			assert_bool(card.contains(key)).override_failure_message(path + " " + key).is_false()
		assert_bool(FileAccess.file_exists(ArtGen.icon_path(model) + ".import")).is_true()


func test_a_card_ends_in_the_default_view_of_the_hull_and_its_turret_over_the_shadow() -> void:
	for path: String in ArtGen.model_paths():
		var model: ArtModel = load(path) as ArtModel
		if ArtGen.owned(model.art_id):  # A PNG card (ADR 0053 section 5): test_bake_card.
			continue
		var dir: int = model.default_dir()
		assert_int(dir).is_equal(6 if model.faction == &"fossil" else 10)
		var want: Array[String] = _fills(
			FileAccess.get_file_as_string(
				ArtGen.frame_path(model, &"hull", -1 if model.category == &"bld" else dir)
			)
		)
		if not model.primitives(ArtPrim.ANIM).is_empty():
			# The moving element of a building stands at rest in the card, sorted with the hull.
			var at_rest: Array[ArtPrim] = model.primitives(&"hull") + model.primitives(ArtPrim.ANIM)
			want.clear()
			for poly: ArtRender.Poly in ArtDetail.render(model, at_rest, 0.0):
				want.append(_fill_of(poly.fill))
		if not ArtRotor.hubs(model).is_empty():
			# A rotor's blades stand still in the card, sorted with the hull, its blur disc left
			# out (row 209).
			var still: Array[ArtPrim] = model.primitives(&"hull")
			for prim: ArtPrim in model.primitives(ArtPrim.ROTOR):
				if prim.shape != &"disc":
					still.append(prim)
			want.clear()
			for poly: ArtRender.Poly in ArtDetail.render(model, still, ArtGen.yaw(dir)):
				want.append(_fill_of(poly.fill))
		# The turret or head, drawn at the model's own detail level like its frame (P639b).
		for part: StringName in [&"turret", &"head"]:
			if model.parts().has(part):
				want.append_array(
					_fills(FileAccess.get_file_as_string(ArtGen.frame_path(model, part, dir)))
				)
		# A card is no player's: the sentinel marker is drawn in the faction's fixed colour.
		for at: int in want.size():
			var key: int = ArtPalette.SENTINEL.find(want[at])
			if key >= 0:
				want[at] = ArtPalette.tone(model.faction, ArtPalette.FACTION, key)
		var fills: Array[String] = _fills(FileAccess.get_file_as_string(ArtGen.icon_path(model)))
		(
			assert_array(fills.slice(fills.size() - want.size()))
			. override_failure_message(path)
			. is_equal(want)
		)
		# The shadow is under it: black polygons come before the first of the picture.
		var shadow: int = fills.find("#000000")
		assert_bool(shadow >= 0 and shadow < fills.size() - want.size() + 1).is_true()


func test_a_card_has_gradients_of_its_own_ids_and_the_tones_of_its_frames_within_budget() -> void:
	var seen: int = 0
	var id_re: RegEx = RegEx.create_from_string('<linearGradient id="(s\\d+)"')
	var use_re: RegEx = RegEx.create_from_string("url\\(#(s\\d+)\\)")
	for path: String in ArtGen.model_paths():
		var model: ArtModel = load(path) as ArtModel
		if ArtGen.owned(model.art_id):  # A PNG card (ADR 0053 section 5): test_bake_card.
			continue
		var card: String = FileAccess.get_file_as_string(ArtGen.icon_path(model))
		var ids: Array[String] = []
		for hit: RegExMatch in id_re.search_all(card):
			ids.append(hit.get_string(1))
		var unique: Dictionary = {}
		for id: String in ids:
			unique[id] = true
		assert_int(unique.size()).override_failure_message(path + " ids").is_equal(ids.size())
		for hit: RegExMatch in use_re.search_all(card):
			assert_array(ids).override_failure_message(path).contains([hit.get_string(1)])
		assert_int(card.count("<polygon")).override_failure_message(path).is_less_equal(600)
		if model.detail == 0:
			continue
		# The card holds the sheen tones of the frames it shows, key colours never in one.
		var dir: int = model.default_dir()
		var frames: String = FileAccess.get_file_as_string(
			ArtGen.frame_path(model, &"hull", -1 if model.category == &"bld" else dir)
		)
		for part: StringName in [&"turret", &"head"]:
			if model.parts().has(part):
				frames += FileAccess.get_file_as_string(ArtGen.frame_path(model, part, dir))
		assert_array(_stops(card)).override_failure_message(path + " stops").is_equal(
			_stops(frames)
		)
		seen += int(not ids.is_empty())
	assert_int(seen).is_greater(0)


func test_a_detail_zero_card_has_no_gradient() -> void:
	for path: String in ArtGen.model_paths():
		var model: ArtModel = load(path) as ArtModel
		if ArtGen.owned(model.art_id):  # A PNG card (ADR 0053 section 5): test_bake_card.
			continue
		if model.detail == 0:
			var card: String = FileAccess.get_file_as_string(ArtGen.icon_path(model))
			assert_bool(card.contains("<defs>")).override_failure_message(path).is_false()


func test_a_card_is_a_plate_with_a_faint_grid_a_key_corner_and_a_picture_inside_its_edge() -> void:
	for path: String in ArtGen.model_paths():
		var model: ArtModel = load(path) as ArtModel
		if ArtGen.owned(model.art_id):  # A PNG card (ADR 0053 section 5): test_bake_card.
			continue
		var image: Image = _raster(FileAccess.get_file_as_string(ArtGen.icon_path(model)))
		assert_vector(Vector2(image.get_size())).is_equal(Vector2(CARD_PX, CARD_PX))
		# The corners of the plate are cut, the corner is the key colour's mid tone.
		assert_float(image.get_pixel(0, 0).a).is_less(0.1)
		assert_float(image.get_pixel(64, 64).a).is_greater(0.99)
		var corner: Color = image.get_pixelv(KEY_CORNER_AT)
		var key: Color = Color(ArtPalette.tone(model.faction, ArtPalette.FACTION, ArtPalette.LEFT))
		assert_float(_distance(corner, key)).override_failure_message(path).is_less(0.03)
		var grid: int = 0
		var picture: int = 0
		var spill: int = 0
		for y: int in CARD_PX:
			for x: int in CARD_PX:
				var pixel: Color = image.get_pixel(x, y)
				var of_card: bool = pixel.a < 0.5 or _of_card(pixel)
				grid += int(pixel.a > 0.9 and _distance(pixel, GRID) < 0.02)
				var inner: bool = minf(minf(x, y), minf(CARD_PX - 1 - x, CARD_PX - 1 - y)) >= 6
				picture += int(inner and pixel.a > 0.9 and not of_card)
				var near_edge: bool = (
					minf(minf(x, y), minf(CARD_PX - 1 - x, CARD_PX - 1 - y)) < EDGE_PX
				)
				spill += int(near_edge and x + y > 40 and not of_card)
		assert_int(grid).override_failure_message(path + " grid").is_greater(300)
		assert_int(spill).override_failure_message(path + " spill").is_equal(0)
		var share: float = picture / float((CARD_PX - 12) * (CARD_PX - 12))
		assert_float(share).override_failure_message(path + " picture").is_between(
			PICTURE_SHARE.x, PICTURE_SHARE.y
		)


func test_a_card_is_identifiable_at_32_px_in_greyscale() -> void:
	for path: String in ArtGen.model_paths():
		var model: ArtModel = load(path) as ArtModel
		if ArtGen.owned(model.art_id):  # A PNG card (ADR 0053 section 5): test_bake_card.
			continue
		var small: Image = _raster(FileAccess.get_file_as_string(ArtGen.icon_path(model)))
		small.resize(SMALL_PX, SMALL_PX, Image.INTERPOLATE_LANCZOS)
		var grey: Array[float] = []
		for y: int in SMALL_PX:
			for x: int in SMALL_PX:
				var pixel: Color = small.get_pixel(x, y)
				if pixel.a > 0.9:
					grey.append((0.299 * pixel.r + 0.587 * pixel.g + 0.114 * pixel.b) * 255.0)
		grey.sort()
		# The picture is light on a dark plate: the spread of the tones says there is a body.
		var spread: float = grey[int(grey.size() * 0.95)] - grey[int(grey.size() * 0.05)]
		assert_float(spread).override_failure_message("%s spread %.0f" % [path, spread]).is_greater(
			MIN_SPREAD
		)


func test_the_select_ticks_are_a_2_dp_white_stroke_on_a_1_dp_dark_edge_along_both_arms() -> void:
	var sheet: IsoSheetDef = IsoAtlas.load_neutral_sheet(IsoAtlas.MARK_SHEET)
	assert_object(sheet).is_not_null()
	var points: RegEx = RegEx.create_from_string('points="([^"]+)"')
	for part: StringName in [RingSize.SIDE, RingSize.END]:
		assert_int(sheet.frame_count(part)).is_equal(RingSize.ARM_DP.size())
		for frame: int in sheet.frame_count(part):
			var path: String = sheet.path(part, -1, frame)
			var drawn: String = FileAccess.get_file_as_string(path)
			assert_str(drawn).contains('stroke="#1C2127" stroke-width="8"')
			assert_str(drawn).contains('stroke="#FFFFFF" stroke-width="4"')
			var image: Image = Image.new()
			assert_int(image.load_svg_from_string(drawn, 1.0)).is_equal(OK)
			assert_vector(Vector2(image.get_size())).is_equal(Vector2(sheet.frame_size(part)))
			var line: PackedStringArray = points.search(drawn).get_string(1).split(" ")
			var corner: Vector2 = _point(line[1])
			assert_vector(corner).is_equal(Vector2(sheet.anchor(part)))  # The anchor is the corner.
			for end: int in [0, 2]:
				var arm: Vector2 = _point(line[end]) - corner
				var other: Vector2 = _point(line[2 - end]) - corner
				# 2 art px a dp: the arm of frame k is ARM_DP[k] dp, along the diamond's 2:1 edge.
				assert_float(arm.length()).is_equal_approx(2.0 * RingSize.ARM_DP[frame], 0.1)
				assert_float(absf(arm.y / arm.x)).is_equal_approx(0.5, 0.01)
				# Across the arm, three quarters out: white on the line, dark 3 px off it on each
				# side (the 1 dp edge beyond the 2 dp white), clear at 6 px away from the other arm.
				var at: Vector2 = corner + arm * 0.75
				var normal: Vector2 = arm.orthogonal().normalized()
				var away: float = signf(normal.dot(arm * 0.75 - other))
				var why: String = "%s arm %d" % [path, end]
				for want: Array in [[0.0, "W"], [3.0, "D"], [-3.0, "D"], [6.0 * away, "."]]:
					var pixel: Vector2i = Vector2i((at + normal * want[0]).round())
					(
						assert_str(_ink(image.get_pixelv(pixel)))
						. override_failure_message(why)
						. is_equal(want[1])
					)


func test_the_gallery_shows_the_select_ticks() -> void:
	var gallery: GDScript = load("res://game/view/art_gallery_iso.gd")
	var constants: Dictionary = gallery.get_script_constant_map()
	assert_bool(constants.has("RING_ART")).is_false()
	assert_int(constants["RING_FRAME"]).is_between(0, RingSize.ARM_DP.size() - 1)


func test_the_style_guide_states_the_select_ticks_and_the_card() -> void:
	var guide: String = FileAccess.get_file_as_string("res://assets/art/STYLE.md")
	guide = RegEx.create_from_string("\\s+").sub(guide, " ", true)
	for words: String in [
		"`ui/select/select_sheet.tres`",
		"a 2 dp white stroke on a 1 dp dark edge",
		"128 x 128 px, a dark plate (#%s" % PLATE.to_html(false).to_upper(),
		"`d06`, `d10` for the Lumen Accord",
	]:
		assert_bool(guide.contains(words)).override_failure_message(words).is_true()


## The fills of `text` in order; a sheen gradient reads as "sheen" whatever its id.
func _fills(text: String) -> Array[String]:
	var found: Array[String] = []
	var fill: RegEx = RegEx.create_from_string('fill="(#[0-9A-F]{6}|url\\(#s\\d+\\))"')
	for hit: RegExMatch in fill.search_all(text):
		found.append(hit.get_string(1) if hit.get_string(1).begins_with("#") else "sheen")
	return found


## The fill of a polygon as `_fills` reads it.
func _fill_of(fill: String) -> String:
	return "sheen" if fill.begins_with(ArtDetail.SHEEN) else fill


## The distinct stop colours of the gradients of `text`, sorted.
func _stops(text: String) -> Array[String]:
	var found: Array[String] = []
	var stop: RegEx = RegEx.create_from_string('stop-color="(#[0-9A-F]{6})"')
	for hit: RegExMatch in stop.search_all(text):
		if not found.has(hit.get_string(1)):
			found.append(hit.get_string(1))
	found.sort()
	return found


func _raster(text: String) -> Image:
	var image: Image = Image.new()
	image.load_svg_from_string(text, 1.0)
	return image


func _distance(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _of_card(pixel: Color) -> bool:
	return (
		_distance(pixel, PLATE) < 0.08
		or _distance(pixel, RIM) < 0.08
		or _distance(pixel, GRID) < 0.08
	)


## One character for a pixel of a tick: clear, white or dark.
func _point(text: String) -> Vector2:
	var xy: PackedStringArray = text.split(",")
	return Vector2(xy[0].to_float(), xy[1].to_float())


func _ink(pixel: Color) -> String:
	if pixel.a < 0.3:
		return "."
	return "W" if pixel.r > 0.8 else "D"
