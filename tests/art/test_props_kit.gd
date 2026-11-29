extends GdUnitTestSuite
## The props kit (plan row P689a, ADR 0055 sections 7 and 10), headless: every key exists and is
## listed, the canvas and origin contract measured on the baked PNGs, the key band, the light order,
## the manifest, the kit's size and the sorted page's band rows. The look is Michael's, not tested.

const Contract: GDScript = preload("res://tests/art/relief_contract.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const MANIFEST: String = "res://assets/art/prerender/manifest.tres"
const SHADE: int = 140
const OPAQUE: float = 0.95  ## A prop's own texels; its baked shadow is about 0.35.
const BAND_ROWS_MAX: int = 768  ## ADR 0055 section 9 as raised by P689b.
const BAND_ROWS_TALLEST_FIRST: int = 628  ## Measured: the relief 472 plus the ten props (156).
const BAND_ROWS_KIT_ORDER: int = 724  ## The kit's own order (P688 alone: 560).
const KIT_BYTES_MAX: int = 5 * 1024 * 1024
## The side vertex each lateral edge runs to: the nw and sw edges end at the west vertex (x = 0),
## the ne and se edges at the east one (x = 127).
const SIDE_VERTEX: Dictionary[String, int] = {"nw": 0, "sw": 0, "ne": 127, "se": 127}


func _kit() -> TerrainKitDef:
	return load(KIT) as TerrainKitDef


func _image_at(path: String) -> Image:
	var image: Image = Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
	return image


func _image(terrain: StringName, kind: StringName, mask: String) -> Image:
	return _image_at(_kit().path_of(terrain, kind, StringName(mask)))


## Every prop key of the kit as [terrain, kind, mask].
func _props() -> Array[Array]:
	var found: Array[Array] = []
	for number: int in Contract.TREES:
		found.append([&"scrub", &"tree", str(number)])
	for number: int in Contract.HOUSES:
		found.append([&"house", &"ruin", str(number)])
	for mask: String in Contract.deck_masks():
		found.append([&"bridge", &"deck", mask])
	for mask: String in Contract.pier_masks():
		found.append([&"bridge", &"pier", mask])
	return found


func test_every_prop_key_is_listed_and_has_its_piece() -> void:
	var kit: TerrainKitDef = _kit()
	assert_array(kit.variants_of(&"scrub", &"tree")).is_equal(PackedInt32Array([0, 1, 2, 3, 4, 5]))
	assert_array(kit.variants_of(&"house", &"ruin")).is_equal(PackedInt32Array([0, 1, 2, 3]))
	assert_array(kit.masks[&"deck"]).is_equal(Contract.deck_masks())
	assert_array(kit.masks[&"pier"]).is_equal(Contract.pier_masks())
	assert_array(kit.kinds[&"house"]).is_equal(PackedStringArray(["ruin"]))
	assert_array(kit.kinds[&"bridge"]).is_equal(PackedStringArray(["deck", "pier"]))
	assert_bool(kit.kinds[&"scrub"].has("tree")).is_true()
	# Not ground terrains: no base piece, so the ground tests and the plateau list leave them out.
	assert_bool(kit.terrains.has("house")).is_false()
	assert_bool(kit.terrains.has("bridge")).is_false()
	var count: int = 0
	for prop: Array in _props():
		var path: String = kit.path_of(prop[0], prop[1], StringName(prop[2]))
		(
			assert_bool(FileAccess.file_exists(path))
			. override_failure_message(
				"%s/%s/%s: no file at '%s'" % [prop[0], prop[1], prop[2], path]
			)
			. is_true()
		)
		count += 1
	assert_int(count).is_equal(20)
	# A mask the contract does not name has no piece.
	assert_bool(kit.has_piece(&"scrub", &"tree", &"6")).is_false()
	assert_bool(kit.has_piece(&"bridge", &"deck", &"ne_sw_rail_ne")).is_false()


## Lowest and highest row, and the mean column, of the texels of `image` at `alpha` or more.
func _extent(image: Image, alpha: float) -> Dictionary:
	var low: int = -1
	var high: int = 9999
	var sum_x: float = 0.0
	var low_x: float = 0.0
	var low_n: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			if image.get_pixel(x, y).a >= alpha:
				low = maxi(low, y)
				high = mini(high, y)
	for x: int in image.get_width():
		if low >= 0 and image.get_pixel(x, low).a >= alpha:
			low_x += x
			low_n += 1
	sum_x = low_x / maxi(low_n, 1)
	return {"low": low, "high": high, "low_x": sum_x}


## Measured on the baked PNGs, not on the contract's constants: a tree stands with its trunk foot
## on the origin, a house's front corner lies under the ground centre by the diamond's reach, and a
## deck is the whole diamond (its rails inset), so a wrong canvas or origin fails here.
func test_the_canvas_and_origin_of_every_prop_follow_the_contract() -> void:
	for prop: Array in _props():
		var image: Image = _image(prop[0], prop[1], prop[2])
		if Contract.is_prop(prop[0], prop[1]):
			var size: Vector2i = Contract.prop_size(prop[1])
			var origin: Vector2i = Contract.prop_origin(prop[1])
			assert_vector(Vector2(image.get_size())).is_equal(Vector2(size))
			assert_int(origin.y).is_equal(size.y - Contract.PROP_FOOT)
			var own: Dictionary = _extent(image, OPAQUE)
			var used: Rect2i = image.get_used_rect()  # the shadow too: it keeps off the canvas edge
			assert_int(used.position.x).is_greater(0)
			assert_int(used.position.y).is_greater(0)
			assert_int(used.end.x).is_less(size.x)
			assert_int(used.end.y).is_less(size.y)
			if prop[1] == &"tree":
				# The lowest opaque row is the trunk's foot: the origin row, in the middle column.
				assert_int(own.low).is_between(origin.y - 1, origin.y + 1)
				assert_float(own.low_x).is_between(origin.x - 3.0, origin.x + 3.0)
				assert_int(origin.y - own.high).is_between(40, 88)  # 0.5 to 1.1 tile tall
			else:
				# The walls' front corner lies 16 to 30 rows under the ground centre, and the ruin
				# stays in its cell: little opaque outside the diamond below the origin row.
				assert_int(own.low).is_between(origin.y + 16, origin.y + 30)
				assert_int(origin.y - own.high).is_between(40, 120)
				var outside: int = 0
				for y: int in range(origin.y, size.y):
					for x: int in size.x:
						var edge: float = (
							absf(x + 0.5 - origin.x) / 64.0 + absf(y + 0.5 - origin.y) / 32.0
						)
						outside += 1 if image.get_pixel(x, y).a >= OPAQUE and edge > 1.1 else 0
				assert_int(outside).is_less(80)
		else:
			assert_vector(Vector2(image.get_size())).is_equal(Vector2(TerrainKitDef.TILE))


func _coverage(image: Image) -> float:
	var inside: int = 0
	var opaque: int = 0
	for y: int in 64:
		for x: int in 128:
			var edge: float = absf(x + 0.5 - 64.0) / 64.0 + absf(y + 0.5 - 32.0) / 32.0
			if edge <= 0.9:
				inside += 1
				opaque += 1 if image.get_pixel(x, y).a >= 0.95 else 0
	return float(opaque) / inside


func test_a_deck_fills_its_diamond_and_a_rail_cell_is_inset_on_its_edge() -> void:
	for axis: String in Contract.AXES:
		var plain: Image = _image(&"bridge", &"deck", axis + "_plain")
		assert_float(_coverage(plain)).is_greater(0.99)
		# The plain deck reaches both side vertices; a rail cell stops short of the vertex that its
		# inset edge runs to (the inset is 0.12 tile: 4 texels), and reaches the other one.
		assert_int(plain.get_used_rect().position.x).is_equal(0)
		assert_int(plain.get_used_rect().end.x).is_equal(128)
		for edge: String in Contract.lateral(axis):
			var rail: Image = _image(&"bridge", &"deck", "%s_rail_%s" % [axis, edge])
			assert_float(_coverage(rail)).is_greater(0.9)
			var box: Rect2i = rail.get_used_rect()
			if SIDE_VERTEX[edge] == 0:
				assert_int(box.position.x).is_between(2, 8)
				assert_int(box.end.x).is_equal(128)
			else:
				assert_int(box.end.x).is_between(120, 126)
				assert_int(box.position.x).is_equal(0)
		# The run's two ends are the full cell: opaque at the middle of both end edges.
		var ends: Array[Vector2i] = []
		ends.append(Vector2i(33, 15) if axis == "nw_se" else Vector2i(95, 15))
		ends.append(Vector2i(95, 49) if axis == "nw_se" else Vector2i(33, 49))
		for at: Vector2i in ends:
			assert_float(plain.get_pixel(at.x, at.y).a).is_greater(0.9)


func test_a_pier_lies_on_the_side_it_is_named_for() -> void:
	for axis: String in Contract.AXES:
		for edge: String in Contract.lateral(axis):
			var image: Image = _image(&"bridge", &"pier", "%s_%s" % [axis, edge])
			var sum: Vector2 = Vector2.ZERO
			var count: int = 0
			for y: int in 64:
				for x: int in 128:
					if image.get_pixel(x, y).a > 0.5:
						sum += Vector2(x - 64, y - 32)
						count += 1
			assert_int(count).is_greater(300)
			var mid: Vector2 = sum / count
			# Cell coordinates of the centroid: the pier is on its edge, near the middle of the run.
			var u: float = (mid.x / 64.0 + mid.y / 32.0) / 2.0
			var v: float = (mid.y / 32.0 - mid.x / 64.0) / 2.0
			var along: float = {"nw": -u, "se": u, "ne": -v, "sw": v}[edge]
			assert_float(along).is_greater(0.2)


func test_no_prop_pixel_is_in_the_key_band() -> void:
	var count: int = 0
	for prop: Array in _props():
		var image: Image = _image(prop[0], prop[1], prop[2])
		for y: int in image.get_height():
			for x: int in image.get_width():
				var c: Color = image.get_pixel(x, y)
				if c.a <= 0.0 or c.s < ArtPalette.BAND_SATURATION:
					continue
				var gap: float = absf(c.h * 360.0 - 300.0)
				count += 1 if minf(gap, 360.0 - gap) <= ArtPalette.BAND_DEGREES else 0
	assert_int(count).is_equal(0)


func _mean(image: Image, left: bool) -> Vector2:
	var total: float = 0.0
	var sat: float = 0.0
	var count: int = 0
	var middle: int = image.get_width() / 2
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a >= OPAQUE and (x < middle) == left:
				total += c.v
				sat += c.s
				count += 1
	return Vector2(total, sat) / maxi(count, 1)


## The same sun as the units: the sun side (the left, nw and sw faces) is the brighter. A tree's
## crown is lit on its left, a ruin's two front faces are the sw one (left) and the se one (right).
func test_the_light_order_follows_the_sun() -> void:
	for number: int in Contract.TREES:
		var tree: Image = _image(&"scrub", &"tree", str(number))
		assert_float(_mean(tree, true).x).is_greater(_mean(tree, false).x + 0.01)
	var left: float = 0.0
	var right: float = 0.0
	for number: int in Contract.HOUSES:
		var house: Image = _image(&"house", &"ruin", str(number))
		left += _mean(house, true).x
		right += _mean(house, false).x
	assert_float(left).is_greater(right)


## Calm and under the ground band: the foliage is less saturated than the grass base, and the
## ruins are near grey (stone and plaster).
func test_the_props_are_less_saturated_than_the_ground() -> void:
	var grass: Image = _image(&"grass", &"base", "0")
	var ground: float = _mean(grass, true).y
	for number: int in Contract.TREES:
		var tree: Image = _image(&"scrub", &"tree", str(number))
		var both: float = (_mean(tree, true).y + _mean(tree, false).y) / 2.0
		assert_float(both).is_less(ground)
	for number: int in Contract.HOUSES:
		var house: Image = _image(&"house", &"ruin", str(number))
		assert_float((_mean(house, true).y + _mean(house, false).y) / 2.0).is_less(0.15)


func test_every_prop_is_in_the_manifest_with_its_model() -> void:
	var manifest: ArtManifest = load(MANIFEST) as ArtManifest
	var models: Dictionary[StringName, String] = {
		&"tree": "tree_detail.tres", &"house": "house_detail.tres", &"bridge": "bridge_detail.tres"
	}
	for prop: Array in _props():
		var path: String = _kit().path_of(prop[0], prop[1], StringName(prop[2]))
		var found: String = ""
		for entry: String in manifest.entries:
			if entry.begins_with(path + "|"):
				found = entry
		(
			assert_str(found)
			. override_failure_message("%s is not in the manifest" % path)
			. is_not_empty()
		)
		var model: String = models[StringName(path.get_file().get_slice("_", 0))]
		assert_bool(found.contains(model)).is_true()


func test_the_kit_stays_under_five_megabytes() -> void:
	var total: int = 0
	for file: String in DirAccess.get_files_at("res://assets/art/terrain"):
		if file.ends_with(".png"):
			total += FileAccess.get_file_as_bytes("res://assets/art/terrain/" + file).size()
	assert_int(total).is_less(KIT_BYTES_MAX)


## The relief band with the props on the sorted page: every wall-kind piece and every sorted prop of
## the kit, each lit and dim. `wall_band` packs tallest first; the kit's own order is the larger.
func test_the_relief_and_props_band_packs_under_the_cap() -> void:
	var kit: TerrainKitDef = _kit()
	var pieces: Dictionary[StringName, Image] = {}
	for key: StringName in kit.pieces:
		var parts: PackedStringArray = String(key).split("/")
		if (
			parts[1] in Contract.WALL_KINDS
			or Contract.is_prop(StringName(parts[0]), StringName(parts[1]))
		):
			pieces[key] = _image(StringName(parts[0]), StringName(parts[1]), parts[2])
	assert_int(pieces.size()).is_equal(16 + 6 + 12 + 22 + 10)
	var band: Dictionary[StringName, Image] = IsoAtlas.wall_band(pieces, SHADE)
	var tallest_first: int = IsoAtlas.band_rows(band)
	var cells: Array[Vector2i] = []
	for key: StringName in pieces:
		for _copy: int in 2:  # lit, then dim
			cells.append(RuntimeAtlas.cell_size(pieces[key].get_size()))
	var places: Array[Vector2i] = []
	var kit_order: int = RuntimeAtlas.layout(cells, IsoAtlas.PAGE_MAX_PX, places).y
	assert_int(tallest_first).is_between(1, BAND_ROWS_MAX)
	assert_int(tallest_first).is_equal(BAND_ROWS_TALLEST_FIRST)
	assert_int(kit_order).is_equal(BAND_ROWS_KIT_ORDER)
	assert_int(kit_order).is_less_equal(BAND_ROWS_MAX)
