class_name RuntimeAtlas
extends RefCounted
## One texture atlas built at run time (ADR 0023 section 2; from the shelved P84's helper): the
## pictures a layer needs go into a single RGBA8 image that is uploaded once, so the layer draws
## them as regions of one texture in one call (ADR 0011 section 3). IsoAtlas feeds it rasterised
## frames, the ground (P116) imported textures. Each source sits in a padded cell: the image with a
## GUTTER_PX border that repeats its own edge pixels (a transparent edge repeats transparent
## pixels), so linear filtering never samples a neighbour. Cells are packed in rows (shelves) in the
## order given (`layout`); a band's go on a skyline, where short cells fill the room under shorter
## ones (`band_layout`). A region is the image inside its gutter, in texels of the atlas. Built on
## the main thread, once per match; tests read `image()`, never the texture, which reads stale.

const GUTTER_PX: int = 2
const DEFAULT_WIDTH_PX: int = 1024

var _image: Image = Image.new()
var _texture: ImageTexture = null
var _regions: Dictionary[StringName, Rect2i] = {}


## An atlas of the imported `sources`, keyed as given: `build_images` of their copies. A source
## with no readable image is left out and reported (`has_region` answers false for it).
static func build(
	sources: Dictionary[StringName, Texture2D], width_px: int = DEFAULT_WIDTH_PX
) -> RuntimeAtlas:
	var images: Dictionary[StringName, Image] = {}
	for key: StringName in sources:
		var texture: Texture2D = sources[key]
		images[key] = texture.get_image() if texture != null else null
	return build_images(images, width_px)


## An atlas of `sources`, keyed as given; the images are made RGBA8 in place. An image that is
## null or empty is left out and reported; an empty set gives an atlas with no texture. The atlas
## is `width_px` wide, or as wide as the widest padded source. The CPU image is kept (`image()`)
## unless `keep_image` is false: the upload is the only copy a match needs.
static func build_images(
	sources: Dictionary[StringName, Image],
	width_px: int = DEFAULT_WIDTH_PX,
	keep_image: bool = true,
	band: Dictionary[StringName, Image] = {}
) -> RuntimeAtlas:
	var atlas: RuntimeAtlas = RuntimeAtlas.new()
	var keys: Array[StringName] = []
	var cells: Array[Vector2i] = []
	_ready_cells(sources, keys, cells)
	var band_keys: Array[StringName] = []
	var band_cells: Array[Vector2i] = []
	_ready_cells(band, band_keys, band_cells)
	if keys.is_empty() and band_keys.is_empty():
		return atlas
	# One layout (P744): the sources stay on their shelves, and the band's cells go on a skyline
	# that starts at the sources' bottom edges, so they fill what the last shelf leaves free.
	var places: Array[Vector2i] = []
	var band_places: Array[Vector2i] = []
	var page: Vector2i = joint_layout(cells, band_cells, width_px, places, band_places)
	atlas._image = Image.create(page.x, page.y, false, Image.FORMAT_RGBA8)
	atlas._place(sources, keys, places, Vector2i.ZERO)
	atlas._place(band, band_keys, band_places, Vector2i.ZERO)
	atlas._texture = ImageTexture.create_from_image(atlas._image)
	if not keep_image:
		atlas._image = Image.new()
	return atlas


## Makes the usable sources RGBA8 in place and lists their keys and padded cells.
static func _ready_cells(
	sources: Dictionary[StringName, Image], keys: Array[StringName], cells: Array[Vector2i]
) -> void:
	for key: StringName in sources:
		var image: Image = sources[key]
		if image == null or image.is_empty():
			push_error("RuntimeAtlas: no image to read for %s" % key)
			continue
		if image.is_compressed():
			image.decompress()
		if image.get_format() != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
		keys.append(key)
		cells.append(cell_size(image.get_size()))


## Stamps `keys` of `sources` at `places` (cell top-lefts) plus `shift`, and records their regions.
func _place(
	sources: Dictionary[StringName, Image],
	keys: Array[StringName],
	places: Array[Vector2i],
	shift: Vector2i
) -> void:
	for index: int in keys.size():
		var image: Image = sources[keys[index]]
		_stamp(_image, image, places[index] + shift)
		_regions[keys[index]] = Rect2i(
			places[index] + shift + Vector2i(GUTTER_PX, GUTTER_PX), image.get_size()
		)


## The padded cell of an image of `size`: the gutter on every side.
static func cell_size(size: Vector2i) -> Vector2i:
	return size + Vector2i(2, 2) * GUTTER_PX


## The shelf packing of `cells` (padded sizes) in the order given: `places` gets the top-left of
## each (it is cleared first) and the result is the page size, `width_px` wide or as wide as the
## widest cell, as tall as the shelves. A cell starts a new shelf when it would pass `width_px`.
## Pure, so a caller can ask how tall a page would be before it rasterises anything.
static func layout(cells: Array[Vector2i], width_px: int, places: Array[Vector2i]) -> Vector2i:
	places.clear()
	var width: int = width_px
	for cell: Vector2i in cells:
		width = maxi(width, cell.x)
	var x: int = 0
	var y: int = 0
	var shelf: int = 0
	for cell: Vector2i in cells:
		if x > 0 and x + cell.x > width:
			y += shelf
			x = 0
			shelf = 0
		places.append(Vector2i(x, y))
		x += cell.x
		shelf = maxi(shelf, cell.y)
	return Vector2i(width, y + shelf)


## The band's packing (B9): a skyline, bottom-left. The cells go in the order given (the band's is
## tallest first), each at the lowest top it can take along the skyline (the bottom edge of what is
## placed so far, as steps), the leftmost of equal tops, so a short cell fills the space under or
## beside the shorter cells of a row before it starts a new one. Pure and with no randomness: the
## same cells give the same places. Never taller than `layout`: when the skyline would be,
## `layout`'s shelves are kept. `places` and the result as `layout`'s; no two padded cells overlap.
static func band_layout(cells: Array[Vector2i], width_px: int, places: Array[Vector2i]) -> Vector2i:
	var shelf_page: Vector2i = layout(cells, width_px, places)
	var skyline: Array[Vector3i] = [Vector3i(0, shelf_page.x, 0)]  # Steps: (x, width, top y).
	var placed: Array[Vector2i] = []
	var height: int = 0
	for cell: Vector2i in cells:
		var place: Vector2i = _lowest_place(skyline, cell, shelf_page.x)
		placed.append(place)
		_raise(skyline, Rect2i(place, cell))
		height = maxi(height, place.y + cell.y)
	if height > shelf_page.y:
		return shelf_page
	places.assign(placed)
	return Vector2i(shelf_page.x, height)


## One layout for the sources and a band (P744): every cell on one skyline, so short band cells fill
## the room under and beside the sources that shelves leave. With no band it is `layout`'s shelves.
## `places` and `band_places` get the cell top-lefts (both absolute); the result is the page. Never
## taller than `layout` of the sources plus `band_layout` of the band under them (kept when the
## skyline would be). A region is per match, so a source may sit elsewhere than without a band;
## its pixels do not change. Pure and with no randomness.
static func joint_layout(
	cells: Array[Vector2i],
	band_cells: Array[Vector2i],
	width_px: int,
	places: Array[Vector2i],
	band_places: Array[Vector2i]
) -> Vector2i:
	var page: Vector2i = layout(cells, width_px, places)
	band_places.clear()
	if band_cells.is_empty():
		return page
	var width: int = page.x
	for cell: Vector2i in band_cells:
		width = maxi(width, cell.x)
	var stacked: Array[Vector2i] = []
	var band_page: Vector2i = band_layout(band_cells, width, stacked)
	# Every cell on one skyline, tallest first: the sources may move (their regions are per match).
	# Never taller than the sources' shelves with the band stacked under them (`band_layout`).
	var all_places: Array[Vector2i] = []
	var all_page: Vector2i = _skyline_all(cells, band_cells, width, all_places)
	if all_page.y > page.y + band_page.y:
		for place: Vector2i in stacked:
			band_places.append(place + Vector2i(0, page.y))
		return Vector2i(width, page.y + band_page.y)
	places.assign(all_places.slice(0, cells.size()))
	band_places.assign(all_places.slice(cells.size()))
	return all_page


## `cells` then `band_cells` on one skyline of `width`, taller cells first (a stable sort, so the
## frames come before an equally tall band cell); `all_places` gets the top-lefts in the order
## given (frames, then band) and the result is the page.
static func _skyline_all(
	cells: Array[Vector2i], band_cells: Array[Vector2i], width: int, all_places: Array[Vector2i]
) -> Vector2i:
	var every: Array[Vector2i] = cells.duplicate()
	every.append_array(band_cells)
	var order: Array[int] = []
	for at: int in every.size():
		order.append(at)
	order.sort_custom(
		func(a: int, b: int) -> bool:
			return every[a].y > every[b].y or (every[a].y == every[b].y and a < b)
	)
	var skyline: Array[Vector3i] = [Vector3i(0, width, 0)]
	all_places.resize(every.size())
	var height: int = 0
	for at: int in order:
		var place: Vector2i = _lowest_place(skyline, every[at], width)
		all_places[at] = place
		_raise(skyline, Rect2i(place, every[at]))
		height = maxi(height, place.y + every[at].y)
	return Vector2i(width, height)


## The lowest place on `skyline` for `cell` within `width`, at a step's left edge; leftmost of ties.
static func _lowest_place(skyline: Array[Vector3i], cell: Vector2i, width: int) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	for index: int in skyline.size():
		var x: int = skyline[index].x
		if x + cell.x > width:
			break
		var top: int = 0
		var step: int = index
		while step < skyline.size() and skyline[step].x < x + cell.x:
			top = maxi(top, skyline[step].z)
			step += 1
		if best.x < 0 or top < best.y:
			best = Vector2i(x, top)
	return best


## `skyline` with `cell` (a rect that starts at a step's left edge) on it: the steps it covers are
## cut to its bottom edge, and steps of the same top that touch are merged.
static func _raise(skyline: Array[Vector3i], cell: Rect2i) -> void:
	var raised: Array[Vector3i] = []
	var placed: bool = false
	for step: Vector3i in skyline:
		var step_end: int = step.x + step.y
		if step_end <= cell.position.x or step.x >= cell.end.x:
			_add_step(raised, step)
			continue
		if not placed:
			_add_step(raised, Vector3i(cell.position.x, cell.size.x, cell.end.y))
			placed = true
		if step_end > cell.end.x:
			_add_step(raised, Vector3i(cell.end.x, step_end - cell.end.x, step.z))
	skyline.assign(raised)


## `step` at the end of `steps`, merged into the last step when it has the same top and touches it.
static func _add_step(steps: Array[Vector3i], step: Vector3i) -> void:
	var last: Vector3i = steps.back() if not steps.is_empty() else Vector3i(0, 0, -1)
	if last.z == step.z and last.x + last.y == step.x:
		steps[steps.size() - 1] = Vector3i(last.x, last.y + step.y, last.z)
	else:
		steps.append(step)


## The one texture every quad of the atlas is drawn from; null for an atlas of no source.
func texture() -> ImageTexture:
	return _texture


## The CPU-side image that was uploaded: gutters included. Empty when `keep_image` was false.
func image() -> Image:
	return _image


func has_region(key: StringName) -> bool:
	return _regions.has(key)


## The region of `key` in atlas texels, gutter left out; an empty Rect2i for a key that is not here.
func region(key: StringName) -> Rect2i:
	return _regions.get(key, Rect2i())


## `image` stamped into `page` at `origin` (its cell's top-left) with the GUTTER_PX border that
## repeats its edge pixels, corners included.
static func _stamp(page: Image, image: Image, origin: Vector2i) -> void:
	var width: int = image.get_width()
	var height: int = image.get_height()
	var edge: int = GUTTER_PX
	page.blit_rect(image, Rect2i(0, 0, width, height), origin + Vector2i(edge, edge))
	for step: int in edge:
		var top: Rect2i = Rect2i(0, 0, width, 1)
		page.blit_rect(image, top, origin + Vector2i(edge, step))
		var bottom: Rect2i = Rect2i(0, height - 1, width, 1)
		page.blit_rect(image, bottom, origin + Vector2i(edge, edge + height + step))
		var left: Rect2i = Rect2i(0, 0, 1, height)
		page.blit_rect(image, left, origin + Vector2i(step, edge))
		var right: Rect2i = Rect2i(width - 1, 0, 1, height)
		page.blit_rect(image, right, origin + Vector2i(edge + width + step, edge))
	page.fill_rect(Rect2i(origin, Vector2i(edge, edge)), image.get_pixel(0, 0))
	var east: Vector2i = origin + Vector2i(edge + width, 0)
	page.fill_rect(Rect2i(east, Vector2i(edge, edge)), image.get_pixel(width - 1, 0))
	var south: Vector2i = origin + Vector2i(0, edge + height)
	page.fill_rect(Rect2i(south, Vector2i(edge, edge)), image.get_pixel(0, height - 1))
	var corner: Vector2i = origin + Vector2i(edge + width, edge + height)
	page.fill_rect(Rect2i(corner, Vector2i(edge, edge)), image.get_pixel(width - 1, height - 1))
