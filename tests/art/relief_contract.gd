extends RefCounted
## The relief kit's canvas and origin contract (plan row P688, ADR 0055 section 10): one rule per
## kind, pinned so that the view (P686) codes against it. Not a test suite.
##   ground pieces (base, blend, shore, road, foam): 128 x 64, the diamond;
##   wall_top, wall_face, wall_rim of rock, wall_top of a top terrain: 128 x 136, origin (64, 104);
##   wall_rim and wall_rim_shade of a top terrain (grass, sand, scrub): 128 x 76, cut under the top
##   (48 rows and `TerrainKitDef.CREST_HEAD`, 28 since row 254, of head for the soft shadow, P688d
##   round 2), origin (64, 104 + CREST_HEAD); the shade is the crest's shadow alone (row 254);
##   rock/ramp and rock/ramp_corner: 128 wide, each key as tall as `RELIEF_HEIGHT` says (trimmed to
##   one empty row over the art), origin (64, height - 32).

const TOPS: Array[StringName] = [&"grass", &"sand", &"scrub"]
const WALL_KINDS: Array[StringName] = [
	&"wall_top", &"wall_face", &"wall_rim", &"wall_rim_shade", &"ramp", &"ramp_corner"
]
## 48 rows and the head the soft shadow needs (P688d round 2; 28 rows since row 254).
const CREST_SIZE: Vector2i = Vector2i(128, TerrainKitDef.CREST_ROWS + TerrainKitDef.CREST_HEAD)
const CREST_KINDS: Array[StringName] = [&"wall_rim", &"wall_rim_shade"]
const RAMP_DIRS: Array[String] = ["ne", "se", "sw", "nw"]
## Corner ramps made (n, e, w and, from P688d, the back corner s): each climb with
## its two arms, in the order of the kit, and the grid vector it climbs.
const CORNER_ARMS: Dictionary[String, Array] = {
	"n": ["ne", "nw"], "e": ["ne", "se"], "w": ["nw", "sw"], "s": ["se", "sw"]
}
const CORNER_CLIMB: Dictionary[String, Vector2i] = {
	"n": Vector2i(-1, -1), "e": Vector2i(1, -1), "w": Vector2i(-1, 1), "s": Vector2i(1, 1)
}
## The height of every ramp and corner piece, texels (P688c): trimmed from the top to one empty row
## over the art, so H = 32 + the rows over the ground centre and the origin is (64, H - 32) per key.
const RELIEF_HEIGHT: Dictionary[String, int] = {
	"ramp/ne_high_cheek": 130,
	"ramp/ne_high_plain": 130,
	"ramp/ne_low_cheek": 98,
	"ramp/ne_low_plain": 98,
	"ramp/ne_whole_cheek": 130,
	"ramp/ne_whole_plain": 130,
	"ramp/nw_high_cheek": 130,
	"ramp/nw_high_plain": 130,
	"ramp/nw_low_cheek": 98,
	"ramp/nw_low_plain": 98,
	"ramp/nw_whole_cheek": 130,
	"ramp/nw_whole_plain": 130,
	"ramp/se_high_cheek": 98,
	"ramp/se_high_plain": 98,
	"ramp/se_low_cheek": 66,
	"ramp/se_low_plain": 66,
	"ramp/se_whole_cheek": 126,
	"ramp/sw_high_cheek": 98,
	"ramp/sw_high_plain": 98,
	"ramp/sw_low_cheek": 66,
	"ramp/sw_low_plain": 66,
	"ramp/sw_whole_cheek": 126,
	"ramp/ne_low_back": 126,
	"ramp/ne_low_back_front": 126,
	"ramp/se_low_back": 126,
	"ramp/sw_low_back": 126,
	"ramp/nw_low_back": 126,
	"ramp/nw_low_back_front": 126,
	"ramp_corner/e_inner": 98,
	"ramp_corner/e_outer": 66,
	"ramp_corner/e_side_ne": 85,
	"ramp_corner/e_side_se": 66,
	"ramp_corner/n_inner": 130,
	"ramp_corner/n_outer": 85,
	"ramp_corner/n_side_ne": 98,
	"ramp_corner/n_side_nw": 98,
	"ramp_corner/w_inner": 98,
	"ramp_corner/w_outer": 66,
	"ramp_corner/w_side_nw": 85,
	"ramp_corner/w_side_sw": 66,
	"ramp_corner/s_inner": 84,
	"ramp_corner/s_outer": 66,
	"ramp_corner/s_side_se": 66,
	"ramp_corner/s_side_sw": 66,
}
const RAMP_SPANS: Array[String] = ["low", "high", "whole"]
## The props (plan row P689a, ADR 0055 sections 7 and 10), keyed by the cell's terrain: a sorted
## prop is a sprite whose origin is (width / 2, height - PROP_FOOT); a bridge piece is a diamond.
const PROP_FOOT: int = 40
const TREE_SIZE: Vector2i = Vector2i(160, 128)
const HOUSE_SIZE: Vector2i = Vector2i(176, 160)
const TREES: int = 6
const HOUSES: int = 4
const BRIDGE_VARIANTS: int = 2  ## 0 wood, 1 stone (Michael, 2026-11-29).
const AXES: Array[String] = ["ne_sw", "nw_se"]


static func is_wall(kind: StringName) -> bool:
	return kind in WALL_KINDS


## The canvas of the piece `terrain/kind/mask`.
static func size_of(terrain: StringName, kind: StringName, mask: String) -> Vector2i:
	if is_prop(terrain, kind):
		return prop_size(kind)
	if kind in CREST_KINDS and terrain in TOPS:
		return CREST_SIZE
	if kind == &"ramp" or kind == &"ramp_corner":
		return Vector2i(TerrainKitDef.TILE.x, RELIEF_HEIGHT["%s/%s" % [kind, mask]])
	if is_wall(kind):
		return TerrainKitDef.WALL_CANVAS
	return TerrainKitDef.TILE


## Where the cell's ground centre lies in the piece: the wall's (64, 104) and every other wall
## piece's foot-aligned (64, height - 32); a crest rim keeps (64, 104) although it is cut at 48.
static func origin_of(terrain: StringName, kind: StringName, mask: String) -> Vector2i:
	if kind in CREST_KINDS and terrain in TOPS:
		return TerrainKitDef.WALL_ORIGIN + Vector2i(0, TerrainKitDef.CREST_HEAD)
	var size: Vector2i = size_of(terrain, kind, mask)
	return Vector2i(size.x / 2, size.y - TerrainKitDef.TILE.y / 2)


## The ramp masks the kit must list: `<dir>_<span>_<col>`, 22 of them (no `whole_plain` towards se
## or sw: that ramp is edge-on to the camera and draws nothing), then B21's `<dir>_low_back` and
## `<dir>_low_back_front` of ne and nw (se and sw have no front stub): the plateau's face over a
## recessed ramp's low span; 28 in all.
static func ramp_masks() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for dir: String in RAMP_DIRS:
		for span: String in RAMP_SPANS:
			for col: String in ["cheek", "plain"]:
				if span == "whole" and col == "plain" and dir in ["se", "sw"]:
					continue
				found.append("%s_%s_%s" % [dir, span, col])
	for dir: String in RAMP_DIRS:
		found.append("%s_low_back" % dir)
		if dir in ["ne", "nw"]:
			found.append("%s_low_back_front" % dir)
	return found


## The 16 corner masks `<climb>_<part>`, in the kit's order: outer, each arm's side cell, inner.
static func corner_masks() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for climb: String in CORNER_ARMS:
		found.append(climb + "_outer")
		for arm: String in CORNER_ARMS[climb]:
			found.append("%s_side_%s" % [climb, arm])
		found.append(climb + "_inner")
	return found


## The lateral edges of an axis (the edges the run does not leave through).
static func lateral(axis: String) -> PackedStringArray:
	return PackedStringArray(["nw", "se"]) if axis == "ne_sw" else PackedStringArray(["ne", "sw"])


## Whether `kind` of `terrain` is a sorted prop.
static func is_prop(terrain: StringName, kind: StringName) -> bool:
	return (terrain == &"scrub" and kind == &"tree") or (terrain == &"house" and kind == &"ruin")


static func prop_size(kind: StringName) -> Vector2i:
	return TREE_SIZE if kind == &"tree" else HOUSE_SIZE


static func prop_origin(kind: StringName) -> Vector2i:
	var size: Vector2i = prop_size(kind)
	return Vector2i(size.x / 2, size.y - PROP_FOOT)


## The deck masks the kit must list: the wood bridge (variant 0) then the stone one (variant 1,
## the same masks with the suffix `_1`).
static func deck_masks() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for variant: int in BRIDGE_VARIANTS:
		for axis: String in AXES:
			found.append(_suffixed(axis + "_plain", variant))
			for edge: String in lateral(axis):
				found.append(_suffixed("%s_rail_%s" % [axis, edge], variant))
	return found


static func pier_masks() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for variant: int in BRIDGE_VARIANTS:
		for axis: String in AXES:
			for edge: String in lateral(axis):
				found.append(_suffixed("%s_%s" % [axis, edge], variant))
	return found


## Variant 0 is the bare mask, variant n the mask with the suffix `_n`.
static func _suffixed(mask: String, variant: int) -> String:
	return mask if variant == 0 else "%s_%d" % [mask, variant]
