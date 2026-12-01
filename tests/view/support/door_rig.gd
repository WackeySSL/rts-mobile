extends RefCounted
## Fixtures of the door suite (plan P797, ADR 0060 section 8). A crafted Heavy Yard sheet
## (`vehicle_factory`, Derrick League) in `tests/view/fixtures/doors/` stands in for the shipped one
## (`WorldSort.extra_sheets`): the shipped hull's sizes and anchors, a `dmg2` patch, a shadow and
## the two door parts, `door` (the +y wall) and `door_e` (the +x wall), three frames each of a door
## 64 x 48 anchored at the footprint centre. No art: plain shapes. Not a test suite.

const FIXTURES: String = "res://tests/view/fixtures/doors"
const ART_ID: StringName = &"vehicle_factory"
const DOOR_FRAMES: int = 3
const ARM_FIXTURES: String = "res://tests/view/fixtures/arms"
const ARM_ID: StringName = &"refinery"
## The arm's frames (P801, ADR 0060 section 10): folded, two swing steps, the connected hose and
## the pump lamp, as P802's art will have them.
const ARM_FRAMES: int = 5


## The crafted sheet; `with_east` false leaves `door_e` out (a sheet with one door).
static func sheet(with_east: bool = true) -> IsoSheetDef:
	var made: IsoSheetDef = IsoSheetDef.new()
	made.art_id = ART_ID
	made.faction = &"fossil"
	made.category = &"bld"
	made.footprint = 3
	made.root = FIXTURES
	if with_east:
		made.parts = PackedStringArray(["hull", "door", "door_e", "dmg2", "shadow"])
		made.counts = PackedInt32Array([1, 1, 1, 1, 1])
		made.frames = PackedInt32Array([1, DOOR_FRAMES, DOOR_FRAMES, 1, 1])
		made.sizes = PackedInt32Array([384, 346, 64, 48, 64, 48, 378, 258, 456, 230])
		made.anchors = PackedInt32Array([192, 153, 32, 40, 32, 40, 189, 98, 228, 19])
	else:
		made.parts = PackedStringArray(["hull", "door", "dmg2", "shadow"])
		made.counts = PackedInt32Array([1, 1, 1, 1])
		made.frames = PackedInt32Array([1, DOOR_FRAMES, 1, 1])
		made.sizes = PackedInt32Array([384, 346, 64, 48, 378, 258, 456, 230])
		made.anchors = PackedInt32Array([192, 153, 32, 40, 189, 98, 228, 19])
	made.bar_lift_px = 124
	made.pick_lift_px = 62
	made.cuts = PackedInt32Array([0, 309])
	return made


## A crafted Oil Works sheet (`refinery`, Derrick League) whose `door` part is its arm, with the
## shipped sheet's `dock` emitter point (the bay on the south wall). No art: plain shapes.
static func arm_sheet() -> IsoSheetDef:
	var made: IsoSheetDef = sheet(false)
	made.art_id = ARM_ID
	made.root = ARM_FIXTURES
	made.frames = PackedInt32Array([1, ARM_FRAMES, 1, 1])
	made.emitters = PackedStringArray(["dock"])
	made.emitter_points = PackedVector2Array([Vector2(-121.6, 60.8)])
	return made
