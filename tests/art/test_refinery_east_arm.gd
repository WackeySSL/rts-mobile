extends GdUnitTestSuite
## The refineries' east bays (plan row P807, ADR 0060 section 10 and answer 5): a refinery facing
## EAST shows its arm on the +x wall, the `door_e` part (`BuildingDoors.part_for`), baked like the
## south arm (P805, P803). The Oil Works' east arm is its south arm turned a quarter about the
## footprint's middle; the Salt Hall's is a fitting of its own (Michael's look check of #1257):
## a mast standing on the battery rack by the east edge, its boom parked along the racks. Both
## couplings land on the turned dock cell (`Buildings.turned`).

const OIL: String = "res://assets/art/models/fossil/refinery.tres"
const OIL_DEF: String = "res://data/units/refinery.tres"
const SALT: String = "res://assets/art/models/renew/renew_refinery.tres"
const SALT_DEF: String = "res://data/units/renew_refinery.tres"
const ARM_FRAMES: int = 5  ## Rest, two swings, connected, pumping (ADR 0060 section 10).
## Above the mast's collar: what hangs from the boom.
const ARM_LOW_FROM: float = 0.7
## Tiles from the mast's axis within which a prim is the mast's (its collar, hub, lamp).
const MAST_REACH: float = 0.2
## Tiles the folded arm may reach past its dock row into each jamb.
const JAMB: float = 0.06
## The parts the Salt Hall's east arm adds after the south arm's (the mast's foot on the rack).
const SALT_MOUNT_PRIMS: int = 1
## Tiles the connected arm's coupling may lie from the bay point the tanker parks on
## (`DockView.bay_of`), seen from above. Measured on #1257: both south arms and the Oil Works' east
## arm about 0.05-0.06.
const COUPLING_TO_BAY: float = 0.1
## The Salt Hall's east arm, measured 0.36: its 0.68 boom swings from the rack top and couples on
## the tanker's rear top edge, not its middle (Michael's ok on #1257). The bound keeps it there.
const SALT_EAST_COUPLING_TO_BAY: float = 0.4


## P807, the east bays: both refineries carry a `door_e` arm of five frames on the sheet, each
## file on disk, for a refinery facing EAST (`BuildingDoors.part_for`).
func test_both_refineries_have_an_east_arm_of_five_frames() -> void:
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	for id: StringName in [&"refinery", &"renew_refinery"]:
		var sheet: IsoSheetDef = index.sheet(id)
		assert_bool(sheet.has_part(ArtPrim.DOOR_E)).override_failure_message(id).is_true()
		assert_int(sheet.frame_count(ArtPrim.DOOR_E)).is_equal(ARM_FRAMES)
		for frame: int in ARM_FRAMES:
			var path: String = sheet.path(ArtPrim.DOOR_E, -1, frame)
			assert_str(path).ends_with("%s_door_e_f%d.png" % [id, frame])
			assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()


## The Oil Works' east arm is its south arm turned a quarter about the footprint's middle,
## (x, y) -> (y, -x), as `Buildings.turned` turns the dock tile: frame by frame the same parts in
## the same materials, each at the turned point (only the mast and its collar start higher, on the
## east roof), so the lamps, the swing and the hose drop keep their sequence.
func test_the_oil_works_east_arm_is_its_south_arm_turned_a_quarter() -> void:
	var model: ArtModel = load(OIL) as ArtModel
	assert_int(model.pose_frames(ArtPrim.DOOR_E)).is_equal(ARM_FRAMES)
	for frame: int in ARM_FRAMES:
		var south: Array[ArtPrim] = model.frame_prims(ArtPrim.DOOR, frame)
		var east: Array[ArtPrim] = model.frame_prims(ArtPrim.DOOR_E, frame)
		assert_int(east.size()).is_equal(south.size())
		for at: int in south.size():
			var from: Vector3 = south[at].aabb().get_center()
			var to: Vector3 = east[at].aabb().get_center()
			var tag: String = "f%d: %s" % [frame, east[at].line]
			assert_str(String(east[at].material)).is_equal(String(south[at].material))
			assert_float(to.x).override_failure_message(tag).is_equal_approx(from.y, 1e-3)
			assert_float(to.y).override_failure_message(tag).is_equal_approx(-from.x, 1e-3)


## The Salt Hall's east arm is built for its +x side (Michael rejected the turned copy, whose mast
## stood in the east pan): the mast stands on a hull part's top, clear of every hull part, and
## frame by frame it shows the south arm's parts in the same materials and order, so the lamps,
## the swing and the hose drop keep their sequence.
func test_the_salt_hall_east_arm_stands_on_the_hull_not_in_it() -> void:
	var model: ArtModel = load(SALT) as ArtModel
	var mast: AABB = model.frame_prims(ArtPrim.DOOR_E, 0)[0].aabb()
	var core: AABB = mast.grow(-1e-3)  # Resting on a face is not standing in it.
	var foot: Vector3 = Vector3(mast.get_center().x, mast.get_center().y, mast.position.z)
	var stands_on: String = ""
	for prim: ArtPrim in model.primitives(&"hull"):
		var box: AABB = prim.aabb()
		assert_bool(core.intersects(box)).override_failure_message(prim.line).is_false()
		var under: bool = (
			is_equal_approx(box.end.z, foot.z)
			and Rect2(box.position.x, box.position.y, box.size.x, box.size.y).has_point(
				Vector2(foot.x, foot.y)
			)
		)
		stands_on = prim.line if under else stands_on
	assert_str(stands_on).override_failure_message(str(foot)).is_not_empty()
	for frame: int in ARM_FRAMES:
		var south: Array[ArtPrim] = model.frame_prims(ArtPrim.DOOR, frame)
		var east: Array[ArtPrim] = model.frame_prims(ArtPrim.DOOR_E, frame)
		assert_int(east.size()).is_equal(south.size() + SALT_MOUNT_PRIMS)
		for at: int in south.size():
			var tag: String = "f%d: %s" % [frame, east[at].line]
			assert_str(String(east[at].material)).override_failure_message(tag).is_equal(
				String(south[at].material)
			)


## The connected east arm (frames 3 and 4) ends over the east bay: its coupling lies in the turned
## dock cell's row and depth. The Oil Works' folded arm stays inside the footprint in that row;
## the Salt Hall's lies inside the footprint along its east edge.
func test_each_east_arm_reaches_the_turned_dock_cell_and_folds_inside() -> void:
	for pair: Array in [[OIL, OIL_DEF], [SALT, SALT_DEF]]:
		var def: BuildingDef = load(pair[1]) as BuildingDef
		var n: int = def.footprint.x
		var dock: Vector2i = Buildings.turned(def.dock, n, Buildings.Facing.EAST)
		var from_x: float = dock.x - n / 2.0
		var from_y: float = dock.y - n / 2.0
		var model: ArtModel = load(pair[0]) as ArtModel
		for frame: int in [3, 4]:
			var coupling: ArtPrim = _coupling(model.frame_prims(ArtPrim.DOOR_E, frame))
			assert_object(coupling).override_failure_message(pair[0]).is_not_null()
			var at: Vector3 = coupling.aabb().get_center()
			var tag: String = "%s f%d %s" % [pair[0].get_file(), frame, at]
			(
				assert_bool(at.x > from_x and at.x < from_x + 1.0)
				. override_failure_message(tag)
				. is_true()
			)
			(
				assert_bool(at.y > from_y and at.y < from_y + 1.0)
				. override_failure_message(tag)
				. is_true()
			)
		for prim: ArtPrim in model.frame_prims(ArtPrim.DOOR_E, 0):
			var box: AABB = prim.aabb()
			if pair[0] == SALT:
				var half: float = n / 2.0
				(
					assert_bool(box.position.x >= -half and box.end.x <= half)
					. override_failure_message(prim.line)
					. is_true()
				)
				(
					assert_bool(box.position.y >= -half and box.end.y <= half)
					. override_failure_message(prim.line)
					. is_true()
				)
				continue
			(
				assert_bool(box.position.y >= from_y - JAMB and box.end.y <= from_y + 1.0 + JAMB)
				. override_failure_message(prim.line)
				. is_true()
			)
			assert_bool(box.end.x < from_x).override_failure_message(prim.line).is_true()


## The view's picks need no new code: `BuildingDoors.part_for(EAST)` names `door_e`, which both
## refinery sheets now have, and `DockView.bay_of` turns the sheet's `dock` emitter to a point in
## the turned dock cell, where the east arm's coupling hangs.
func test_the_view_picks_the_east_arm_and_the_east_bay_of_both_refineries() -> void:
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	assert_str(String(BuildingDoors.part_for(Buildings.Facing.EAST))).is_equal(
		String(ArtPrim.DOOR_E)
	)
	for pair: Array in [[&"refinery", OIL_DEF], [&"renew_refinery", SALT_DEF]]:
		var sheet: IsoSheetDef = index.sheet(pair[0])
		assert_bool(sheet.has_part(BuildingDoors.part_for(Buildings.Facing.EAST))).is_true()
		var def: BuildingDef = load(pair[1]) as BuildingDef
		var n: int = def.footprint.x
		var origin: Vector2i = Vector2i(10, 10)  # Footprint origin, in tiles.
		var centre: Vector2i = origin * 1000 + Vector2i.ONE * (n * 500)
		var bay: Vector2i = DockView.bay_of(sheet, centre, Buildings.Facing.EAST)
		var cell: Vector2i = origin + Buildings.turned(def.dock, n, Buildings.Facing.EAST)
		var tag: String = "%s bay %s, cell %s" % [pair[0], bay, cell]
		assert_int(bay.x / 1000).override_failure_message(tag).is_equal(cell.x)
		assert_int(bay.y / 1000).override_failure_message(tag).is_equal(cell.y)


## The connected arm (frames 3 and 4) couples onto the tanker: on both refineries and both walls
## (`door` facing SOUTH, `door_e` facing EAST) the coupling lies within `COUPLING_TO_BAY` (the Salt
## Hall's east arm: `SALT_EAST_COUPLING_TO_BAY`) of the point `DockView.bay_of` parks the tanker
## on, not merely somewhere in the dock cell.
func test_each_arm_couples_near_the_bay_the_tanker_parks_on() -> void:
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	var walls: Dictionary = {
		Buildings.Facing.SOUTH: ArtPrim.DOOR, Buildings.Facing.EAST: ArtPrim.DOOR_E
	}
	for pair: Array in [[&"refinery", OIL], [&"renew_refinery", SALT]]:
		var sheet: IsoSheetDef = index.sheet(pair[0])
		var model: ArtModel = load(pair[1]) as ArtModel
		for facing: int in walls:
			var bay: Vector2i = DockView.bay_of(sheet, Vector2i.ZERO, facing)
			var bay_tiles: Vector2 = Vector2(bay) / 1000.0
			for frame: int in [3, 4]:
				var coupling: ArtPrim = _coupling(model.frame_prims(walls[facing], frame))
				assert_object(coupling).override_failure_message(String(pair[0])).is_not_null()
				var at: Vector3 = coupling.aabb().get_center()
				var off: float = Vector2(at.x, at.y).distance_to(bay_tiles)
				var tag: String = (
					"%s %s f%d: coupling %s, bay %s, %.2f tiles"
					% [pair[0], walls[facing], frame, at, bay_tiles, off]
				)
				var bound: float = (
					SALT_EAST_COUPLING_TO_BAY
					if pair[1] == SALT and facing == Buildings.Facing.EAST
					else COUPLING_TO_BAY
				)
				assert_float(off).override_failure_message(tag).is_less_equal(bound)


## The lowest prim hanging from the boom (above the mast's collar, off the mast's axis): the
## coupling. The first prim of a frame is the mast.
func _coupling(prims: Array[ArtPrim]) -> ArtPrim:
	var mast: Vector3 = prims[0].aabb().get_center()
	var coupling: ArtPrim = null
	for prim: ArtPrim in prims:
		var off: Vector3 = prim.aabb().get_center() - mast
		if prim.aabb().position.z <= ARM_LOW_FROM or Vector2(off.x, off.y).length() < MAST_REACH:
			continue
		if coupling == null or prim.aabb().position.z < coupling.aabb().position.z:
			coupling = prim
	return coupling
