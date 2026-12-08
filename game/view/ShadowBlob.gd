class_name ShadowBlob
extends RefCounted
## The soft shadow of a lifted building (P687e, ADR 0055): one blob per footprint, the mean of the
## build's building shadows of that footprint, placed on `IsoAtlas.PAGE_SORTED` so a lifted
## building's shadow keeps the sorted batch. Made at the bake; view code only, no state.

const BLOB_STEP: int = 4  ## A blob is averaged at 1 / 4 of its size (`image`).


## The shadow of building `sheet` at 1.0 (its canvas), RGBA8; null when it does not read.
static func shadow_image(sheet: IsoSheetDef, read: Callable) -> Image:
	var path: String = sheet.path(IsoAtlas.SHADOW, -1)
	if sheet.png:
		return IsoAtlas.read_png(path)
	var image: Image = Image.new()
	if image.load_svg_from_string(read.call(path) as String, 1.0) != OK:
		return null
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	return image


## Where the blob of `shadows` (each with its origin in `origins`) has its origin: the largest
## origin, so every shadow's canvas lies at a non-negative place in the blob's.
static func origin(shadows: Array[Image], origins: Array[Vector2i]) -> Vector2i:
	var most: Vector2i = Vector2i.ZERO
	for at: int in shadows.size():
		most = most.max(origins[at])
	return most


## The mean of `shadows` (RGBA8, each placed so its origin in `origins` meets the others'), at
## the canvas that holds them all: a pixel is the mean of every shadow's premultiplied colour and
## alpha there (none counts as clear), with its peak alpha lifted to the shadows' own, so the blob
## keeps the class's size and darkness and blurs its shapes. It is averaged at 1 / `BLOB_STEP` of
## the size and stretched back, which keeps the bake's work small; a blob is soft, and the page
## holds it at `IsoAtlas.SORTED_SHADOW_FACTOR`.
static func image(shadows: Array[Image], origins: Array[Vector2i]) -> Image:
	var at_origin: Vector2i = origin(shadows, origins)
	var size: Vector2i = Vector2i.ZERO
	for at: int in shadows.size():
		size = size.max(at_origin - origins[at] + shadows[at].get_size())
	var small: Vector2i = (size + Vector2i.ONE * (BLOB_STEP - 1)) / BLOB_STEP
	var sum: PackedFloat32Array = PackedFloat32Array()
	sum.resize(small.x * small.y * 4)
	for at: int in shadows.size():
		var placed: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		placed.blit_rect(
			shadows[at], Rect2i(Vector2i.ZERO, shadows[at].get_size()), at_origin - origins[at]
		)
		placed.premultiply_alpha()
		placed.resize(small.x, small.y, Image.INTERPOLATE_BILINEAR)
		var data: PackedByteArray = placed.get_data()
		for i: int in data.size():
			sum[i] += data[i] / 255.0
	var made: Image = Image.create(small.x, small.y, false, Image.FORMAT_RGBA8)
	var count: float = float(shadows.size())
	var mean_peak: float = 0.0
	for i: int in range(3, sum.size(), 4):
		mean_peak = maxf(mean_peak, sum[i] / count)
	# The mean of unlike shapes is fainter than any one of them: its peak is lifted to theirs.
	var gain: float = _peak(shadows) / mean_peak if mean_peak > 0.0 else 1.0
	for y: int in small.y:
		for x: int in small.x:
			var i: int = (y * small.x + x) * 4
			var weight: float = sum[i + 3]
			if weight > 0.0:
				var alpha: float = minf(1.0, weight / count * gain)
				made.set_pixel(
					x, y, Color(sum[i] / weight, sum[i + 1] / weight, sum[i + 2] / weight, alpha)
				)
	made.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	return made


## The highest alpha of any of `shadows`.
static func _peak(shadows: Array[Image]) -> float:
	var peak: float = 0.0
	for image: Image in shadows:
		var data: PackedByteArray = image.get_data()
		for i: int in range(3, data.size(), 4):
			peak = maxf(peak, data[i] / 255.0)
	return peak


## Shows on `sprite` the blob of footprint `foot` from `sort`'s atlas, sized for it (the sprite's
## position stays). False, and the sprite unchanged, when the bake has no blob for `foot` (a flat
## map's): the caller keeps the building's own shadow.
static func dress(sort: WorldSort, sprite: Sprite2D, foot: int, owner_id: int) -> bool:
	var atlas: IsoAtlas = sort.atlas
	var base: int = atlas.base(
		IsoAtlas.BLOB_ART, IsoAtlas.SORTED_SHADOW, foot, sort.slot_of(owner_id)
	)
	if base < 0:
		return false
	var texels: Vector2 = IsoAtlas.texels_per_px(
		atlas.blob_canvases.get(foot, Vector2i.ZERO), atlas.part_scale(IsoAtlas.SORTED_SHADOW)
	)
	sprite.scale = Vector2(WorldSort.ART_SCALE / texels.x, WorldSort.ART_SCALE / texels.y)
	sort.show_base(sprite, base, 0)
	return true
