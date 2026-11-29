class_name TeamRecolour
extends RefCounted
## The team recolour of a pre-rendered frame (ADR 0053 section 4, plan row P644a): the twin.
## `team_recolour.gdshader` is the copy that ships and runs on the GPU once per player at match
## start; this class is its reference, as the native kernels' twins are (ADR 0013). It serves the
## tests, the composer and the bake's cards (headless), and the pass's fallback when a device fails.
##
## The frame is keyed in the sentinel's albedo (STYLE.md "The sentinel key triad", mid #D234D2) and
## lit by a render whose lights stay at or below 1.0 in linear light. Per pixel, in linear light, on
## straight colour `s` (the exact piecewise sRGB curve both ways):
##   m = min(R, B);  w = clamp((m - G) / m / k, 0, 1), w = 0 where m is about 0
##   k = (A_s.r - A_s.g) / A_s.r;  E_r = w R / A_s.r;  E_b = w B / A_s.b;  E_g = (E_r + E_b) / 2
##   out = max(s + E (A_t - A_s), 0)
## `A_s` is the sentinel's mid, `A_t` the player's mid (`WorldSort.TRIADS`), both as linear albedo.
## Alpha is copied. A pixel with w of 0 is copied exactly, so non-team pixels never move.
## View code only: it holds floats, and nothing in `game/sim` reads it.

const SENTINEL_MID: Color = Color("#D234D2")
const OPAQUE_MIN: int = 128  ## An alpha byte at or above this counts as opaque (alpha above 0.5).
const M_MIN: float = 1.0e-4  ## At or below this min(R, B) in linear light, w is 0.


## The exact sRGB-to-linear value of `c` in 0..1.
static func to_linear(c: float) -> float:
	if c <= 0.04045:
		return c / 12.92
	return pow((c + 0.055) / 1.055, 2.4)


## The exact linear-to-sRGB value of `c`; `c` is clamped to 0..1 first.
static func to_srgb(c: float) -> float:
	c = clampf(c, 0.0, 1.0)
	if c <= 0.0031308:
		return c * 12.92
	return 1.055 * pow(c, 1.0 / 2.4) - 0.055


## The linear albedo of an sRGB colour, as a Vector3 (r, g, b).
static func albedo(color: Color) -> Vector3:
	return Vector3(to_linear(color.r), to_linear(color.g), to_linear(color.b))


## The team share w of one pixel from its linear R, G and B: 0 for no key, 1 for the sentinel.
static func key_weight(r: float, g: float, b: float, source: Vector3) -> float:
	var m: float = minf(r, b)
	if m <= M_MIN:
		return 0.0
	var k: float = (source.x - source.y) / source.x
	return clampf((m - g) / m / k, 0.0, 1.0)


## A recoloured copy of `image` (RGBA8; any other format is converted): the sentinel's team share
## now wears `target_mid`. `source_mid` is the key's mid, the sentinel by default.
static func recolour(image: Image, target_mid: Color, source_mid: Color = SENTINEL_MID) -> Image:
	var result: Image = image.duplicate()
	if result.get_format() != Image.FORMAT_RGBA8:
		result.convert(Image.FORMAT_RGBA8)
	var data: PackedByteArray = result.get_data()
	var lut: PackedFloat32Array = _linear_table()
	var a_s: Vector3 = albedo(source_mid)
	var a_t: Vector3 = albedo(target_mid)
	var k: float = (a_s.x - a_s.y) / a_s.x
	var d: Vector3 = a_t - a_s
	var at: int = 0
	var end: int = len(data)
	while at < end:
		var r: float = lut[data[at]]
		var g: float = lut[data[at + 1]]
		var b: float = lut[data[at + 2]]
		var m: float = minf(r, b)
		if m > M_MIN:
			var w: float = clampf((m - g) / m / k, 0.0, 1.0)
			if w > 0.0:
				var er: float = w * r / a_s.x
				var eb: float = w * b / a_s.z
				var eg: float = 0.5 * (er + eb)
				data[at] = _byte(to_srgb(maxf(r + er * d.x, 0.0)))
				data[at + 1] = _byte(to_srgb(maxf(g + eg * d.y, 0.0)))
				data[at + 2] = _byte(to_srgb(maxf(b + eb * d.z, 0.0)))
		at += 4
	result.set_data(result.get_width(), result.get_height(), false, Image.FORMAT_RGBA8, data)
	return result


## The sum of the team share w over the opaque pixels of `image` (alpha byte 128 or more): the
## measure of TEAM_SHARE and KRITISK on a pre-rendered frame (ADR 0053 section 9). A pixel that is
## half team and half steel counts about a half, so the sum is a pixel count in team pixels.
static func coverage(image: Image, source_mid: Color = SENTINEL_MID) -> float:
	var data: PackedByteArray = _rgba8(image)
	var lut: PackedFloat32Array = _linear_table()
	var a_s: Vector3 = albedo(source_mid)
	var total: float = 0.0
	var at: int = 0
	var end: int = len(data)
	while at < end:
		if data[at + 3] >= OPAQUE_MIN:
			total += key_weight(lut[data[at]], lut[data[at + 1]], lut[data[at + 2]], a_s)
		at += 4
	return total


## How many pixels of `image` are opaque (alpha byte 128 or more); `coverage` over it is the share.
static func opaque_count(image: Image) -> int:
	var data: PackedByteArray = _rgba8(image)
	var count: int = 0
	var at: int = 3
	var end: int = len(data)
	while at < end:
		if data[at] >= OPAQUE_MIN:
			count += 1
		at += 4
	return count


static func _rgba8(image: Image) -> PackedByteArray:
	if image.get_format() == Image.FORMAT_RGBA8:
		return image.get_data()
	var copy: Image = image.duplicate()
	copy.convert(Image.FORMAT_RGBA8)
	return copy.get_data()


static func _linear_table() -> PackedFloat32Array:
	var table: PackedFloat32Array = PackedFloat32Array()
	table.resize(256)
	for i: int in 256:
		table[i] = to_linear(float(i) / 255.0)
	return table


static func _byte(srgb: float) -> int:
	return clampi(int(floorf(srgb * 255.0 + 0.5)), 0, 255)
