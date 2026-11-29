class_name RingSize
extends RefCounted
## How big a selection mark is and how it is drawn (UF2; Michael picked option C, 2026-11-29), the
## one answer of `UnitLayer`, `AirLayer` and `TankerCargo`. The mark is an L-tick at each corner of
## a 2:1 ground diamond round the unit, drawn under the sprites: four sprites of the neutral select
## sheet (`assets/art/svg/ui/select/`, `IsoAtlas.MARK_SHEET`) on the sorted page, so they batch with
## the world. Its horizontal semi-axis follows the drawn footprint of the unit's art, read from the
## sheet's frame boxes (`IsoSheetDef.frame_box`), not tuned by unit: the footprint plus `MARGIN_DP`,
## at least `UnitLayer.RING_MIN_DP`, grown by `DIAMOND_GROW` so the corners stand clear of the hull.
## The strokes are dp on the screen at every zoom: a tick sprite is scaled by the world px of a dp,
## and its arm is the frame (`ARM_DP`) nearest to `TICK_SHARE` of the diamond's edge on the screen.

## Clear ground, in dp on the screen at any zoom, between the hull's widest point and the diamond.
const MARGIN_DP: float = 4.0
## The diamond's corners reach a little past the ellipse of the same semi-axis.
const DIAMOND_GROW: float = 1.12
## A tick's arm as a share of the diamond's edge, which picks the frame.
const TICK_SHARE: float = 0.3
## The arm of each frame of the select sheet's two parts, dp (frame k has ARM_DP[k]).
const ARM_DP: Array[float] = [6.0, 9.0, 12.0, 16.0, 20.0, 25.0, 30.0]
## The diamond's edge over its horizontal semi-axis: sqrt(1 + 1/4).
const EDGE_PER_SEMI: float = 1.118033988749895
## The two parts: the left and right corner (`SIDE`), the top and bottom corner (`END`).
const SIDE: StringName = &"tick_side"
const END: StringName = &"tick_end"
## Per corner (east, south, west, north): its place as a share of (semi, semi), its part and its
## mirror. The west and south ticks are the east and north frames mirrored about the corner.
const CORNER_AT: Array[Vector2] = [
	Vector2(1.0, 0.0), Vector2(0.0, 0.5), Vector2(-1.0, 0.0), Vector2(0.0, -0.5)
]
const CORNER_PART: Array[StringName] = [SIDE, END, SIDE, END]
const CORNER_FLIP: Array[Vector2] = [
	Vector2(1.0, 1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)
]
## The parts that draw the body on the ground: not the turret (it sits on the hull), the shadow or
## an building's `anim`.
const BODY_PARTS: Array[StringName] = [&"hull", &"walk", &"idle"]

static var _footprints: Dictionary[int, float] = {}


## The half width, world px at zoom 1, of the widest drawn body frame of `sheet` over every heading
## and pose, from its ground point; a body that reaches below the ground point by `b` counts as
## `2 * b` wide, for the ground diamond is half as tall as wide. 0 for no sheet.
static func footprint_px(sheet: IsoSheetDef) -> float:
	if sheet == null:
		return 0.0
	# Per sheet instance, not per art name: a crafted sheet (a test fixture) may carry the name of a
	# shipped one, and must not hand its footprint to it. Object ids are not reused within a run
	# (a reused slot gets a new validator), so a freed fixture leaves no entry that could match.
	var key: int = sheet.get_instance_id()
	if _footprints.has(key):
		return _footprints[key]
	var widest: float = 0.0
	for part: StringName in BODY_PARTS:
		if not sheet.has_part(part):
			continue
		for dir: int in sheet.directions(part):
			for frame: int in sheet.frame_count(part):
				widest = maxf(widest, frame_half_px(sheet, part, dir, frame))
	_footprints[key] = widest
	return widest


## The half width of one frame as `footprint_px` counts it, world px at zoom 1.
static func frame_half_px(sheet: IsoSheetDef, part: StringName, dir: int, frame: int) -> float:
	var box: Rect2i = sheet.frame_box(part, dir, frame)
	var origin: Vector2i = sheet.origin(part)
	var side: int = maxi(origin.x - box.position.x, box.end.x - origin.x)
	var below: int = box.end.y - origin.y
	return float(maxi(side, 2 * below)) * WorldSort.ART_SCALE


## The diamond's horizontal semi-axis, world px, for a unit of `sheet` (null for none), where one
## dp is `unit` world px. The vertical one is half of it.
static func semi_px(sheet: IsoSheetDef, unit: float) -> float:
	var clear: float = maxf(footprint_px(sheet) + MARGIN_DP * unit, UnitLayer.RING_MIN_DP * unit)
	return clear * DIAMOND_GROW


## The frame (index into ARM_DP) of a diamond of `semi` world px where a dp is `unit` world px.
static func arm_frame(semi: float, unit: float) -> int:
	var want: float = TICK_SHARE * EDGE_PER_SEMI * semi / maxf(unit, 0.0001)
	var best: int = 0
	for at: int in ARM_DP.size():
		if absf(ARM_DP[at] - want) < absf(ARM_DP[best] - want):
			best = at
	return best


## Sets `ring` to a diamond of `semi` world px, a dp being `unit` world px, from the select sheet
## of `sort` for `owner_id`. The ticks are dressed again only when the atlas or the owner changed
## or a pool released their page, and show another frame only when the arm changes; the rest is a
## scale and a position. Without the select sheet on the atlas the ticks hide (the ring still says
## selected).
static func apply(
	ring: UnitLayer.Ring, semi: float, unit: float, sort: WorldSort, owner_id: int
) -> void:
	ring.radius = semi
	ring.unit = unit
	var sheet: IsoSheetDef = sort.mark_sheet()
	if sheet == null or sort.atlas.is_empty():
		for tick: Sprite2D in ring.ticks:
			tick.visible = false
		return
	var frame: int = arm_frame(semi, unit)
	var redress: bool = (
		ring.atlas != sort.atlas or ring.ticks[0].texture == null or ring.owner_id != owner_id
	)
	for corner: int in UnitLayer.Ring.CORNERS:
		var tick: Sprite2D = ring.ticks[corner]
		var part: StringName = CORNER_PART[corner]
		if redress:
			sort.dress(tick, sheet, part)
			ring.dress_scale[corner] = tick.scale
		if redress or frame != ring.frame:
			sort.show_base(tick, sort.neutral_base(part, owner_id), frame)
		tick.scale = ring.dress_scale[corner] * CORNER_FLIP[corner] * unit
		tick.position = CORNER_AT[corner] * semi
	ring.atlas = sort.atlas
	ring.frame = frame
	ring.owner_id = owner_id
