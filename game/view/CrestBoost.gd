class_name CrestBoost
extends RefCounted
## Makes a plateau's back crest read at phone size (plan row 241b, `ReliefLook`): the crest piece of
## a north or west edge is a thin light line with a soft shadow above it, on the low ground behind.
## `apply` returns a copy whose line is `crest_line_px` thicker (downward, onto the plateau's top)
## and whose shadow is a band: each dark texel's alpha times `crest_shadow_gain`, capped at
## `crest_shadow_max`, carried upward with `crest_shadow_decay` a px for at most `crest_band_px`
## and faded out over the canvas's top `crest_band_px` rows. Under the line, on the plateau's side,
## a light lip `lip_px` deep in `lip_colour` over the texels that are not opaque, its alpha
## `lip_alpha` at the line, less `lip_alpha / lip_px` a row (row 254). Pure and static, run once a
## match on the few crest images `WallLayer.load_pieces` loads, never per frame.

## A texel darker than this (0..255 luma) is the crest's shadow.
const DARK_LUMA: int = 90
## A texel at least this light and this opaque is the crest's line.
const LINE_LUMA: int = 128
const LINE_ALPHA: int = 102
const BYTES: int = 4


## The boosted copy of `image` (any format; the copy is RGBA8). `look` null leaves it as it is.
static func apply(image: Image, look: ReliefLook) -> Image:
	if image == null or look == null:
		return image
	var out: Image = image.duplicate() as Image
	out.convert(Image.FORMAT_RGBA8)
	var w: int = out.get_width()
	var h: int = out.get_height()
	var src: PackedByteArray = out.get_data()
	var shadow: PackedFloat32Array = PackedFloat32Array()
	shadow.resize(w * h)
	var line: PackedByteArray = PackedByteArray()
	line.resize(w * h)
	for i: int in w * h:
		var at: int = i * BYTES
		var luma: int = (src[at] * 77 + src[at + 1] * 150 + src[at + 2] * 29) >> 8
		var alpha: int = src[at + 3]
		if alpha > 0 and luma < DARK_LUMA:
			shadow[i] = alpha / 255.0
		elif luma >= LINE_LUMA and alpha >= LINE_ALPHA:
			line[i] = 1
	var reach: PackedInt32Array = PackedInt32Array()  # Px above the nearest shadow texel below.
	reach.resize(w * h)
	for y: int in range(h - 2, -1, -1):  # Upward: each row takes the decayed band below it.
		for x: int in w:
			var at: int = y * w + x
			var from: int = at + w
			var below: float = shadow[from] * look.crest_shadow_decay
			if below > shadow[at] and reach[from] < look.crest_band_px:
				shadow[at] = below
				reach[at] = reach[from] + 1
	var fade_rows: int = maxi(look.crest_band_px, 1)
	for y: int in mini(fade_rows, h):  # Fade out before the canvas's top edge: no hard cut.
		for x: int in w:
			shadow[y * w + x] *= float(y + 1) / float(fade_rows + 1)
	var bytes: PackedByteArray = src.duplicate()
	var r: int = look.crest_shadow.r8
	var g: int = look.crest_shadow.g8
	var b: int = look.crest_shadow.b8
	for i: int in w * h:
		var at: int = i * BYTES
		var band: int = roundi(
			minf(shadow[i] * look.crest_shadow_gain, look.crest_shadow_max) * 255
		)
		if line[i] == 0 and src[at + 3] < 255 and band > src[at + 3]:
			bytes[at] = r
			bytes[at + 1] = g
			bytes[at + 2] = b
			bytes[at + 3] = band
	var lined: PackedByteArray = line.duplicate()  # The line after thickening.
	for y: int in range(h - 1, 0, -1):  # Thicken the line downward, from the line above.
		for x: int in w:
			for step: int in range(1, look.crest_line_px + 1):
				var from: int = (y - step) * w + x
				if y - step >= 0 and line[from] == 1 and line[y * w + x] == 0:
					var at: int = (y * w + x) * BYTES
					var top: int = from * BYTES
					bytes[at] = src[top]
					bytes[at + 1] = src[top + 1]
					bytes[at + 2] = src[top + 2]
					bytes[at + 3] = 255
					lined[y * w + x] = 1
					break
	_add_lip(bytes, lined, w, h, look)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)


## The lip under each column's lowest line texel in `lined`, into `bytes` (row 254).
static func _add_lip(
	bytes: PackedByteArray, lined: PackedByteArray, w: int, h: int, look: ReliefLook
) -> void:
	if look.lip_px <= 0 or look.lip_alpha <= 0.0:
		return
	for x: int in w:
		var last: int = -1
		for y: int in h:
			if lined[y * w + x] == 1:
				last = y
		if last < 0:
			continue
		for step: int in range(1, mini(look.lip_px, h - 1 - last) + 1):
			var at: int = ((last + step) * w + x) * BYTES
			var alpha: int = roundi(look.lip_alpha * (1.0 - float(step - 1) / look.lip_px) * 255)
			if bytes[at + 3] < 255 and alpha > bytes[at + 3]:
				bytes[at] = look.lip_colour.r8
				bytes[at + 1] = look.lip_colour.g8
				bytes[at + 2] = look.lip_colour.b8
				bytes[at + 3] = alpha
