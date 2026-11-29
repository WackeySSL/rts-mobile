extends RefCounted
## The relief kit's canvas and origin contract (plan row P688, ADR 0055 section 10): one rule per
## kind, pinned so that the view (P686) codes against it. Not a test suite.
##   ground pieces (base, blend, shore, road, foam): 128 x 64, the diamond;
##   wall_top, wall_face, wall_rim of rock, wall_top of a top terrain: 128 x 136, origin (64, 104);
##   wall_rim of a top terrain (grass, sand, scrub): 128 x 48 cut under the top, origin (64, 104);
##   rock/ramp: 128 x 104 for span low, 128 x 136 for high and whole, origin (64, height - 32).

const TOPS: Array[StringName] = [&"grass", &"sand", &"scrub"]
const WALL_KINDS: Array[StringName] = [&"wall_top", &"wall_face", &"wall_rim", &"ramp"]
const CREST_SIZE: Vector2i = Vector2i(128, 48)
const LOW_SIZE: Vector2i = Vector2i(128, 104)
const RAMP_DIRS: Array[String] = ["ne", "se", "sw", "nw"]
const RAMP_SPANS: Array[String] = ["low", "high", "whole"]


static func is_wall(kind: StringName) -> bool:
	return kind in WALL_KINDS


## The canvas of the piece `terrain/kind/mask`.
static func size_of(terrain: StringName, kind: StringName, mask: String) -> Vector2i:
	if kind == &"wall_rim" and terrain in TOPS:
		return CREST_SIZE
	if kind == &"ramp":
		return LOW_SIZE if mask.contains("_low_") else TerrainKitDef.WALL_CANVAS
	if is_wall(kind):
		return TerrainKitDef.WALL_CANVAS
	return TerrainKitDef.TILE


## Where the cell's ground centre lies in the piece: the wall's (64, 104) and every other wall
## piece's foot-aligned (64, height - 32); a crest rim keeps (64, 104) although it is cut at 48.
static func origin_of(terrain: StringName, kind: StringName, mask: String) -> Vector2i:
	if kind == &"wall_rim" and terrain in TOPS:
		return TerrainKitDef.WALL_ORIGIN
	var size: Vector2i = size_of(terrain, kind, mask)
	return Vector2i(size.x / 2, size.y - TerrainKitDef.TILE.y / 2)


## The ramp masks the kit must list: `<dir>_<span>_<col>`, 22 of them (no `whole_plain` towards se
## or sw: that ramp is edge-on to the camera and draws nothing).
static func ramp_masks() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for dir: String in RAMP_DIRS:
		for span: String in RAMP_SPANS:
			for col: String in ["cheek", "plain"]:
				if span == "whole" and col == "plain" and dir in ["se", "sw"]:
					continue
				found.append("%s_%s_%s" % [dir, span, col])
	return found
