class_name RecolourStats
extends RefCounted
## The error measures of ADR 0053 section 9 for the team recolour, as P653 and P655 took them: the
## recolour of a keyed frame against a ground-truth re-render in the target colour, on the team
## pixels (opaque, and moved by the colour change by more than 3/255), in 8-bit sRGB.

const DIR: String = "res://tests/art/fixtures/prerender/recolour/"
const TEAM_MOVE: int = 3  ## A pixel is a team pixel when the truth differs from the source by more.
const FRINGE_GAP: int = 8  ## Magenta fringe: green this far under min(R, B), hue 270 to 345.


## The fixture PNG `name` (e.g. "src_hull.png") as an RGBA8 image, from the file's bytes.
static func load_fixture(name: String) -> Image:
	var image: Image = Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR + name))
	image.convert(Image.FORMAT_RGBA8)
	return image


## Mean, p99 and max channel error, the share over 12, the fringe count and the team pixel count.
static func measure(src: Image, truth: Image, recoloured: Image) -> Dictionary[String, float]:
	var s: PackedByteArray = src.get_data()
	var t: PackedByteArray = truth.get_data()
	var r: PackedByteArray = recoloured.get_data()
	var errors: Array[int] = []
	var over12: int = 0
	var fringe: int = 0
	var at: int = 0
	while at < len(s):
		if s[at + 3] >= TeamRecolour.OPAQUE_MIN:
			var moved: int = 0
			var err: int = 0
			for c: int in 3:
				moved = maxi(moved, absi(s[at + c] - t[at + c]))
				err = maxi(err, absi(r[at + c] - t[at + c]))
			if moved > TEAM_MOVE:
				errors.append(err)
				if err > 12:
					over12 += 1
			if _is_fringe(r[at], r[at + 1], r[at + 2]):
				fringe += 1
		at += 4
	errors.sort()
	var total: int = len(errors)
	var sum: int = 0
	for e: int in errors:
		sum += e
	var out: Dictionary[String, float] = {}
	out["team_px"] = float(total)
	out["mean"] = float(sum) / float(maxi(total, 1))
	out["p99"] = (
		float(errors[mini(total - 1, int(floorf(0.99 * float(total))))]) if total > 0 else 0.0
	)
	out["max"] = float(errors[total - 1]) if total > 0 else 0.0
	out["over12_share"] = float(over12) / float(maxi(total, 1))
	out["fringe"] = float(fringe)
	return out


## Pixels of `src` that carry the key and have min(R, B) above 0.995 in linear light: a clipped
## sentinel, which the bake refuses (ADR 0053 section 4).
static func clipped_sentinel(src: Image) -> int:
	var data: PackedByteArray = src.get_data()
	var a_s: Vector3 = TeamRecolour.albedo(TeamRecolour.SENTINEL_MID)
	var count: int = 0
	var at: int = 0
	while at < len(data):
		if data[at + 3] >= TeamRecolour.OPAQUE_MIN:
			var r: float = TeamRecolour.to_linear(float(data[at]) / 255.0)
			var g: float = TeamRecolour.to_linear(float(data[at + 1]) / 255.0)
			var b: float = TeamRecolour.to_linear(float(data[at + 2]) / 255.0)
			if TeamRecolour.key_weight(r, g, b, a_s) > 0.0 and maxf(r, b) > 0.995:
				count += 1
		at += 4
	return count


static func _is_fringe(r: int, g: int, b: int) -> bool:
	var hi: int = maxi(r, maxi(g, b))
	var lo: int = mini(r, mini(g, b))
	if hi == 0 or float(hi) / 255.0 <= 0.12:
		return false
	if float(hi - lo) / float(hi) <= 0.25 or g >= mini(r, b) - FRINGE_GAP:
		return false
	var hue: float = fposmod(
		rad_to_deg(atan2(sqrt(3.0) * float(g - b), float(2 * r - g - b))), 360.0
	)
	return hue > 270.0 and hue < 345.0
