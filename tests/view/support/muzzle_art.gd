extends RefCounted
## Fixtures of the muzzle suites (P896). Not a test suite. The baked turret (or head) frames of a
## shipped sheet, read from their files, and the barrel tip found in them: the farthest opaque pixel
## inside a thin band along the line a muzzle point is predicted on. Pixels are the sheets' (2x art),
## measured from the part's anchor (the turn pivot), so world px are half of them.

## The shipped types with a turning barrel: [faction, category, art id, part].
const TYPES: Array = [
	[&"fossil", &"veh", &"light_tank", &"turret"],
	[&"fossil", &"veh", &"heavy_tank", &"turret"],
	[&"fossil", &"veh", &"artillery", &"turret"],
	[&"renew", &"veh", &"renew_tank", &"turret"],
	[&"renew", &"veh", &"renew_artillery", &"turret"],
	[&"renew", &"veh", &"renew_scout", &"turret"],
	[&"fossil", &"bld", &"defence_turret", &"head"],
	[&"fossil", &"bld", &"fossil_aa", &"head"],
	[&"renew", &"bld", &"renew_defence", &"head"],
	[&"renew", &"bld", &"renew_aa", &"head"],
]
const BAND_ART_PX: float = 6.0  ## Half the band round the barrel line, art px (3 world px).


static func sheet_of(row: Array) -> IsoSheetDef:
	var path: String = "res://assets/art/iso/%s/%s/%s_sheet.tres" % [row[0], row[1], row[2]]
	return load(path) as IsoSheetDef


## The frame of `part` facing `dir`, as RGBA8.
static func frame(sheet: IsoSheetDef, part: StringName, dir: int) -> Image:
	var path: String = sheet.path(part, dir)
	var image: Image = Image.new()
	if sheet.png:
		image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
	else:
		image.load_svg_from_string(FileAccess.get_file_as_string(path), 1.0)
	image.convert(Image.FORMAT_RGBA8)
	return image


## The grid angle of frame `dir` (east 0, as `UnitLayer.frame_of` gives it).
static func angle_of(dir: int) -> float:
	return float(dir - UnitLayer.D_EAST) * TAU / 16.0


## The screen vector (world px) of `tiles` of ground along grid angle `angle`.
static func projected(angle: float, tiles: float) -> Vector2:
	return Vector2((cos(angle) - sin(angle)) * 32.0, (cos(angle) + sin(angle)) * 16.0) * tiles


## The reach, in art px along the screen line of a barrel of `barrel` (tiles, rise px) in frame
## `dir`, of the farthest opaque pixel within the band; -1 when no pixel is in the band.
static func tip_art_px(sheet: IsoSheetDef, part: StringName, dir: int, barrel: Vector2) -> float:
	var image: Image = frame(sheet, part, dir)
	var anchor: Vector2 = Vector2(sheet.anchor(part))
	var line: Vector2 = projected(angle_of(dir), barrel.x)
	var unit: Vector2 = line.normalized() if line.length() > 0.001 else Vector2.RIGHT
	var origin: Vector2 = Vector2(0.0, -barrel.y * 2.0)
	var best: float = -1.0
	for y: int in image.get_height():
		for x: int in image.get_width():
			if image.get_pixel(x, y).a < 0.5:
				continue
			var at: Vector2 = Vector2(x + 0.5, y + 0.5) - anchor - origin
			if absf(at.cross(unit)) <= BAND_ART_PX:
				best = maxf(best, at.dot(unit))
	return best
