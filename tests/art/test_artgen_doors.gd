extends GdUnitTestSuite
## The door parts of the generator (ADR 0060 section 8, plan row P799a): `door` (the +y wall)
## and `door_e` (the +x wall) are pose parts of a building, drawn only in their opening frames over
## the hull, which keeps the shut door; a frame `hide`s the rows of the opening not open yet. A
## door lies in its wall and casts no shadow. The gates themselves are P798 (the Motor Hall) and
## P799b (the Heavy Yard). The Motor Hall's sliding-slat gate (P798, approved by Michael
## 2026-11-30): two leaves that slide into the walls, opening from the middle out over three frames
## over a mint guide strip, at the exit's depth. And the Heavy Yard's roller shutter (P799b,
## approved by Michael 2026-11-30 from `claude/p799-shutter-proof`): a shut shutter of slats under
## a drum in the hull, and a `door` of three pre-rendered frames that opens it a third at a time
## from the floor, in the wall plane at the exit's depth. Its east twin (P809a, approved by Michael
## 2026-12-01): the same shutter in the east wall, a `door_e` of three frames, at the east exit's
## depth.

const HALL: String = "res://assets/art/models/renew/renew_factory.tres"
const HALL_DEF: String = "res://data/units/renew_factory.tres"
const DOOR_FRAMES: int = 3
## The Motor Hall's six columns of the opening (0.15 each, three a side), and how many each frame
## shows: two, four, six, from the middle out.
const HALL_COLUMNS: Array[int] = [2, 4, 6]
const PLANE_TOLERANCE: float = 0.02  ## Tiles: the door's boxes are 0.02 deep.
const YARD: String = "res://assets/art/models/fossil/vehicle_factory.tres"
const OIL: String = "res://assets/art/models/fossil/refinery.tres"
const OIL_DEF: String = "res://data/units/refinery.tres"
const SALT: String = "res://assets/art/models/renew/renew_refinery.tres"
const SALT_DEF: String = "res://data/units/renew_refinery.tres"
## The Salt Hall's mast stands on the hall's lid at this point (tiles from the footprint's middle).
const SALT_MAST: Vector2 = Vector2(0.45, 1.18)
## Tiles from the mast's axis within which a prim is the mast's, not the boom's or the hose's.
const SALT_MAST_REACH: float = 0.2
## Under the boom (z 1.1): the hose and the coupling.
const SALT_BOOM_FROM: float = 1.0
const ARM_FRAMES: int = 5  ## Rest, two swings, connected, pumping (ADR 0060 section 10).
## Above the mast's collar (z 0.6 to 0.7): what hangs from the boom.
const ARM_LOW_FROM: float = 0.7
const YARD_DEF: String = "res://data/units/vehicle_factory.tres"
## The depth of the Heavy Yard's door plane behind its exit cell's centre (plan P792/P796:
## `BuildingDef.door_depth_milli` 1140). The data's own value once P796 sets it above 0.
const YARD_DOOR_DEPTH_MILLI: int = 1140
## The depth of its east door plane behind the east exit cell's centre (P809s:
## `BuildingDef.door_depth_e_milli` 900). The data's own value once P809s adds the field.
const YARD_DOOR_DEPTH_E_MILLI: int = 900
## Tiles a door may reach past its exit column into each jamb (the shutter is 1.1 wide).
const JAMB: float = 0.06
const BASE: Array[String] = ["box hull concrete 0 0 0 1 1 0.5"]


func test_a_door_pose_is_a_buildings_and_goes_with_door_primitives() -> void:
	var good: ArtModel = _model(&"bld", ["box door interior 0 0.5 0 0.4 0.02 0.3 group=a"])
	good.poses = PackedStringArray(["door 2", "door 0 a hide"])
	assert_array(Array(good.problems())).is_empty()
	var vehicle: ArtModel = _model(&"veh", ["box door interior 0 0.5 0 0.4 0.02 0.3 group=a"])
	vehicle.poses = PackedStringArray(["door 2"])
	assert_str("\n".join(vehicle.problems())).contains("a door pose is a building's")
	var bare: ArtModel = _model(&"bld", ["box door interior 0 0.5 0 0.4 0.02 0.3 group=a"])
	assert_str("\n".join(bare.problems())).contains("door primitives and a door pose")
	var east: ArtModel = _model(&"bld", [])
	east.poses = PackedStringArray(["door_e 2"])
	assert_str("\n".join(east.problems())).contains("door_e primitives and a door_e pose")


func test_a_door_lies_on_the_y_wall_and_a_door_e_on_the_x_wall() -> void:
	var back: ArtModel = _model(&"bld", ["box door interior 0 -0.5 0 0.4 0.02 0.3"])
	back.poses = PackedStringArray(["door 2"])
	assert_str("\n".join(back.problems())).contains("a door lies on the +y wall")
	var west: ArtModel = _model(&"bld", ["box door_e interior -0.5 0 0 0.02 0.4 0.3"])
	west.poses = PackedStringArray(["door_e 2"])
	assert_str("\n".join(west.problems())).contains("a door_e lies on the +x wall")
	var east: ArtModel = _model(&"bld", ["box door_e interior 0.5 0 0 0.02 0.4 0.3"])
	east.poses = PackedStringArray(["door_e 2"])
	assert_array(Array(east.problems())).is_empty()


func test_hide_is_a_door_move_and_still_not_an_anim_move() -> void:
	assert_object(ArtMove.parse("door 0 a hide")).is_not_null()
	assert_object(ArtMove.parse("door_e 1 a hide")).is_not_null()
	assert_object(ArtMove.parse("anim 0 a hide")).is_null()
	assert_object(ArtMove.parse("walk 0 a hide")).is_null()
	assert_object(ArtMove.parse("door 0 a char 50")).is_null()


func test_a_frame_leaves_out_its_hidden_rows_and_the_shadow_has_no_door() -> void:
	var model: ArtModel = _model(
		&"bld",
		[
			"box door interior 0 0.5 0 0.4 0.02 0.1 group=a",
			"box door interior 0 0.5 0.1 0.4 0.02 0.1 group=b",
		]
	)
	model.poses = PackedStringArray(["door 2", "door 0 b hide"])
	assert_int(model.frame_prims(ArtPrim.DOOR, 0).size()).is_equal(1)
	assert_int(model.frame_prims(ArtPrim.DOOR, 1).size()).is_equal(2)
	assert_array(model.frame_parts()).is_equal([&"hull", &"door", &"shadow"])
	assert_array(model.directions(ArtPrim.DOOR)).is_equal([-1])
	for prim: ArtPrim in model.shadow_prims():
		assert_str(prim.part).is_equal("hull")


## The shipped sheet has the parts the view reads (P797's `BuildingDoors`: `door` for SOUTH,
## `door_e` for EAST, frames `_f<K>`), three frames each, every file on disk.
func test_the_motor_hall_sheet_has_both_gates_of_three_frames() -> void:
	var sheet: IsoSheetDef = (load(IsoIndex.PATH) as IsoIndex).sheet(&"renew_factory")
	for part: StringName in ArtPrim.DOORS:
		assert_bool(sheet.has_part(part)).override_failure_message(part).is_true()
		assert_int(sheet.frame_count(part)).override_failure_message(part).is_equal(DOOR_FRAMES)
		for frame: int in DOOR_FRAMES:
			var path: String = sheet.path(part, -1, frame)
			# A pre-rendered building's frames are `.png` (ADR 0053 section 5, P645a).
			var ext: String = "png" if sheet.png else "svg"
			assert_str(path).ends_with("renew_factory_%s_f%d.%s" % [part, frame, ext])
			assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()


## Each frame of each Motor Hall gate opens it wider from the middle out, the leaves sliding into
## the walls: each frame shows the columns of the one before and two more, symmetric about the
## middle of its wall (x for the +y wall's `door`, y for the +x wall's `door_e`, P809b), a mint
## guide strip in every column.
func test_the_motor_hall_gates_slide_open_from_the_middle_out() -> void:
	var model: ArtModel = load(HALL) as ArtModel
	for part: StringName in ArtPrim.DOORS:
		assert_int(model.pose_frames(part)).override_failure_message(part).is_equal(DOOR_FRAMES)
		var along: int = 0 if part == ArtPrim.DOOR else 1  # The axis the wall runs along.
		var before: Dictionary[float, bool] = {}
		for frame: int in DOOR_FRAMES:
			var label: String = "%s f%d" % [part, frame]
			var columns: Dictionary[float, bool] = {}  # Column centre -> has a mint strip.
			var sum: float = 0.0
			for prim: ArtPrim in model.frame_prims(part, frame):
				var at: float = snappedf(prim.aabb().get_center()[along], 0.001)
				columns[at] = columns.get(at, false) or prim.material == &"mint"
			for at: float in columns:
				sum += at
				(
					assert_bool(columns[at])
					. override_failure_message("%s %s has no strip" % [label, at])
					. is_true()
				)
			assert_int(columns.size()).override_failure_message(label).is_equal(HALL_COLUMNS[frame])
			assert_float(sum).override_failure_message(label).is_equal_approx(0.0, 0.001)
			for at: float in before:
				(
					assert_bool(columns.has(at))
					. override_failure_message("%s lost %s" % [label, at])
					. is_true()
				)
			before = columns


## Each gate lies in its wall in the exit cell's column, at that facing's depth: the SOUTH exit
## cell's centre is `door_depth_milli` in front of the `door`, the EAST exit cell's (the exit
## turned, ADR 0060 section 9) `door_depth_e_milli` in front of the `door_e` (P809s), so a tank
## born in either doorway drives out of the gate the art draws.
func test_the_motor_hall_gates_lie_in_their_walls_at_the_exit_depths() -> void:
	var def: BuildingDef = load(HALL_DEF) as BuildingDef
	var n: int = def.footprint.x
	assert_int(def.door_depth_milli).is_greater(0)  # P796 turned the drive-out on.
	assert_int(def.door_depth_e_milli).is_greater(0)  # P809s: the east wall's own depth.
	var model: ArtModel = load(HALL) as ArtModel
	# [part, the exit centre across the wall, the column's start along it, the depth, the axes].
	var gates: Array[Array] = [
		[ArtPrim.DOOR, def.exit.y + 0.5 - n / 2.0, def.exit.x - n / 2.0, def.door_depth_milli, 1],
		[ArtPrim.DOOR_E, n + 0.5 - n / 2.0, def.exit.x - n / 2.0, def.door_depth_e_milli, 0],
	]
	for gate: Array in gates:
		var across: int = gate[4]
		var along: int = 1 - across
		for prim: ArtPrim in model.primitives(gate[0]):
			var box: AABB = prim.aabb()
			var label: String = prim.line
			(
				assert_float(gate[1] - box.get_center()[across])
				. override_failure_message(label)
				. is_equal_approx(gate[3] / 1000.0, PLANE_TOLERANCE)
			)
			(
				assert_bool(box.position[along] >= gate[2] and box.end[along] <= gate[2] + 1.0)
				. override_failure_message(label)
				. is_true()
			)


## The Heavy Yard's sheet has the parts the view reads: `door` and `door_e` (P809a), three
## pre-rendered frames each on disk.
func test_the_heavy_yard_sheet_has_both_gates_of_three_frames() -> void:
	var sheet: IsoSheetDef = (load(IsoIndex.PATH) as IsoIndex).sheet(&"vehicle_factory")
	for part: StringName in ArtPrim.DOORS:
		assert_bool(sheet.has_part(part)).override_failure_message(part).is_true()
		assert_int(sheet.frame_count(part)).override_failure_message(part).is_equal(DOOR_FRAMES)
		for frame: int in DOOR_FRAMES:
			var path: String = sheet.path(part, -1, frame)
			assert_str(path).ends_with("vehicle_factory_%s_f%d.png" % [part, frame])
			assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()


## Each frame opens more of each shutter from the floor up, the last all of it: the lit strip
## first, then the dark hall, and never a row above one that is still shut.
func test_the_heavy_yard_shutters_open_from_the_floor_a_third_at_a_time() -> void:
	var model: ArtModel = load(YARD) as ArtModel
	for part: StringName in ArtPrim.DOORS:
		assert_int(model.pose_frames(part)).override_failure_message(part).is_equal(DOOR_FRAMES)
		var top: float = 0.0
		var bottom: float = INF
		for prim: ArtPrim in model.primitives(part):
			top = maxf(top, prim.aabb().end.z)
			bottom = minf(bottom, prim.z0)
		var reach: Array[float] = []
		for frame: int in DOOR_FRAMES:
			var label: String = "%s f%d" % [part, frame]
			var low: float = INF
			var high: float = 0.0
			var lit: bool = false
			for prim: ArtPrim in model.frame_prims(part, frame):
				low = minf(low, prim.z0)
				high = maxf(high, prim.aabb().end.z)
				lit = lit or prim.material == &"lamp"
			assert_float(low).override_failure_message(label).is_equal_approx(bottom, 0.001)
			assert_bool(lit).override_failure_message("%s has no lit strip" % label).is_true()
			reach.append((high - bottom) / (top - bottom))
		assert_float(reach[0]).override_failure_message(part).is_between(0.25, 0.4)
		assert_float(reach[1]).override_failure_message(part).is_between(0.6, 0.75)
		assert_float(reach[2]).override_failure_message(part).is_equal_approx(1.0, 0.001)


## Each door lies in its wall in its exit cell's column, at that facing's depth: the SOUTH exit
## cell's centre is `door_depth_milli` in front of the `door`, the EAST exit cell's (the exit
## turned, ADR 0060 section 9) `door_depth_e_milli` in front of the `door_e`, so a tank born in
## either doorway drives out of the gate the art draws.
func test_the_heavy_yard_doors_lie_in_their_walls_at_the_exit_depths() -> void:
	var def: BuildingDef = load(YARD_DEF) as BuildingDef
	var n: int = def.footprint.x
	# 0 until P796 turns the drive-out on; then the data's own depth.
	var depth: int = def.door_depth_milli if def.door_depth_milli > 0 else YARD_DOOR_DEPTH_MILLI
	# Absent until P809s adds the east wall's own depth; then the data's own value.
	var raw_e: Variant = def.get(&"door_depth_e_milli")
	var depth_e: int = raw_e if raw_e is int and raw_e > 0 else YARD_DOOR_DEPTH_E_MILLI
	var model: ArtModel = load(YARD) as ArtModel
	# [part, the exit centre across the wall, the column's start along it, the depth, the axis].
	var gates: Array[Array] = [
		[ArtPrim.DOOR, def.exit.y + 0.5 - n / 2.0, def.exit.x - n / 2.0, depth, 1],
		[ArtPrim.DOOR_E, n + 0.5 - n / 2.0, def.exit.x - n / 2.0, depth_e, 0],
	]
	for gate: Array in gates:
		var across: int = gate[4]
		var along: int = 1 - across
		for prim: ArtPrim in model.primitives(gate[0]):
			var box: AABB = prim.aabb()
			var label: String = prim.line
			(
				assert_float(gate[1] - box.get_center()[across])
				. override_failure_message(label)
				. is_equal_approx(gate[3] / 1000.0, PLANE_TOLERANCE)
			)
			(
				assert_bool(
					box.position[along] >= gate[2] - JAMB and box.end[along] <= gate[2] + 1.0 + JAMB
				)
				. override_failure_message(label)
				. is_true()
			)


## The Oil Works' arm (P805, ADR 0060 section 10): five frames on the sheet, each file on disk.
func test_the_oil_works_sheet_has_an_arm_of_five_frames() -> void:
	var sheet: IsoSheetDef = (load(IsoIndex.PATH) as IsoIndex).sheet(&"refinery")
	assert_bool(sheet.has_part(ArtPrim.DOOR)).is_true()
	assert_int(sheet.frame_count(ArtPrim.DOOR)).is_equal(ARM_FRAMES)
	for frame: int in ARM_FRAMES:
		var path: String = sheet.path(ArtPrim.DOOR, -1, frame)
		assert_str(path).ends_with("refinery_door_f%d.png" % frame)
		assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()


## The lamps tell the sequence: none lit folded and swinging, the coupling lit when connected, and
## the pump lamp and the hose pulse added in the last frame. The hose drops only when connected.
func test_the_oil_works_arm_lights_the_coupling_then_the_pump_and_drops_its_hose_late() -> void:
	var model: ArtModel = load(OIL) as ArtModel
	assert_int(model.pose_frames(ArtPrim.DOOR)).is_equal(ARM_FRAMES)
	var lamps: Array[int] = []
	var hanging: Array[int] = []
	for frame: int in ARM_FRAMES:
		var lit: int = 0
		var low: int = 0
		for prim: ArtPrim in model.frame_prims(ArtPrim.DOOR, frame):
			lit += 1 if prim.material == &"lamp" else 0
			low += (
				1 if prim.aabb().position.z > ARM_LOW_FROM and prim.aabb().position.z < 0.9 else 0
			)
		lamps.append(lit)
		hanging.append(low)
	assert_array(lamps).is_equal([0, 0, 0, 1, 3])
	for frame: int in [0, 1, 2]:
		assert_int(hanging[frame]).is_equal(0)
	assert_int(hanging[3]).is_greater(0)


## The connected arm (frames 3 and 4) ends over the bay: its coupling (the lowest primitive above
## the mast's collar) lies in the dock cell's column and depth, and the folded arm stays over the
## dock roof, in front of nothing behind the dock cell.
func test_the_oil_works_arm_reaches_the_dock_cell_and_folds_over_the_roof() -> void:
	var def: BuildingDef = load(OIL_DEF) as BuildingDef
	var n: int = def.footprint.x
	var from_x: float = def.dock.x - n / 2.0
	var from_y: float = def.dock.y - n / 2.0
	var model: ArtModel = load(OIL) as ArtModel
	for frame: int in [3, 4]:
		var coupling: ArtPrim = null
		for prim: ArtPrim in model.frame_prims(ArtPrim.DOOR, frame):
			if prim.aabb().position.z <= ARM_LOW_FROM:
				continue
			if coupling == null or prim.aabb().position.z < coupling.aabb().position.z:
				coupling = prim
		var at: Vector3 = coupling.aabb().get_center()
		(
			assert_bool(at.x > from_x and at.x < from_x + 1.0)
			. override_failure_message("f%d x %f" % [frame, at.x])
			. is_true()
		)
		(
			assert_bool(at.y > from_y and at.y < from_y + 1.0)
			. override_failure_message("f%d y %f" % [frame, at.y])
			. is_true()
		)
	for prim: ArtPrim in model.frame_prims(ArtPrim.DOOR, 0):
		var box: AABB = prim.aabb()
		assert_bool(box.position.x >= from_x - JAMB and box.end.x <= from_x + 1.0 + JAMB).is_true()
		assert_bool(box.end.y < from_y).override_failure_message(prim.line).is_true()


## The Salt Hall's arm (P803, as P805): five frames on the sheet, each file on disk.
func test_the_salt_hall_sheet_has_an_arm_of_five_frames() -> void:
	var sheet: IsoSheetDef = (load(IsoIndex.PATH) as IsoIndex).sheet(&"renew_refinery")
	assert_bool(sheet.has_part(ArtPrim.DOOR)).is_true()
	assert_int(sheet.frame_count(ArtPrim.DOOR)).is_equal(ARM_FRAMES)
	for frame: int in ARM_FRAMES:
		var path: String = sheet.path(ArtPrim.DOOR, -1, frame)
		assert_str(path).ends_with("renew_refinery_door_f%d.png" % frame)
		assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()


## Facet's lamps are mint: none lit folded and swinging, the coupling ring lit when connected, and
## the pump lamp and the hose pulse added in the last frame. The pale brine hose drops only when
## connected; folded and swinging, nothing hangs under the boom.
func test_the_salt_hall_arm_lights_mint_in_sequence_and_drops_its_brine_hose_late() -> void:
	var model: ArtModel = load(SALT) as ArtModel
	assert_int(model.pose_frames(ArtPrim.DOOR)).is_equal(ARM_FRAMES)
	var lamps: Array[int] = []
	var hanging: Array[int] = []
	var brine: Array[int] = []
	for frame: int in ARM_FRAMES:
		var lit: int = 0
		var low: int = 0
		var hose: int = 0
		for prim: ArtPrim in model.frame_prims(ArtPrim.DOOR, frame):
			lit += 1 if prim.material == &"mint" else 0
			if _off_salt_mast(prim) and prim.aabb().position.z < SALT_BOOM_FROM:
				low += 1
				hose += 1 if prim.material == &"brine" else 0
		lamps.append(lit)
		hanging.append(low)
		brine.append(hose)
	assert_array(lamps).is_equal([0, 0, 0, 1, 3])
	assert_array(hanging.slice(0, 3)).is_equal([0, 0, 0])
	assert_array(brine).is_equal([0, 0, 0, 1, 1])
	for prim: ArtPrim in model.primitives(ArtPrim.DOOR):
		(
			assert_bool(
				prim.material in [&"ceramic", &"titanium", &"graphite", &"team", &"brine", &"mint"]
			)
			. override_failure_message(prim.line)
			. is_true()
		)


## The connected arm (frames 3 and 4) ends over the bay: its coupling (the lowest primitive off the
## mast) lies in the dock cell's column and depth, and the folded arm stays in the dock column of
## the hall's lid, in front of nothing behind the dock cell (ADR 0053's free column, P645a).
func test_the_salt_hall_arm_reaches_the_dock_cell_and_folds_over_the_lid() -> void:
	var def: BuildingDef = load(SALT_DEF) as BuildingDef
	var n: int = def.footprint.x
	var from_x: float = def.dock.x - n / 2.0
	var from_y: float = def.dock.y - n / 2.0
	var model: ArtModel = load(SALT) as ArtModel
	for frame: int in [3, 4]:
		var coupling: ArtPrim = null
		for prim: ArtPrim in model.frame_prims(ArtPrim.DOOR, frame):
			if not _off_salt_mast(prim):
				continue
			if coupling == null or prim.aabb().position.z < coupling.aabb().position.z:
				coupling = prim
		var at: Vector3 = coupling.aabb().get_center()
		(
			assert_bool(at.x > from_x and at.x < from_x + 1.0)
			. override_failure_message("f%d x %f" % [frame, at.x])
			. is_true()
		)
		(
			assert_bool(at.y > from_y and at.y < from_y + 1.0)
			. override_failure_message("f%d y %f" % [frame, at.y])
			. is_true()
		)
	for prim: ArtPrim in model.frame_prims(ArtPrim.DOOR, 0):
		var box: AABB = prim.aabb()
		assert_bool(box.position.x >= from_x - JAMB and box.end.x <= from_x + 1.0 + JAMB).is_true()
		assert_bool(box.end.y < from_y).override_failure_message(prim.line).is_true()


## The Salt Hall's arm adds no emitter and moves none (P804's pumping steam keeps its points).
func test_the_salt_hall_arm_keeps_the_emitters() -> void:
	var model: ArtModel = load(SALT) as ArtModel
	(
		assert_array(model.emitters)
		. is_equal(
			PackedStringArray(
				[
					"steam -0.85 -0.75 0.84 group=br_a",
					"steam 0 -0.75 0.66 group=br_b",
					"damage 0.0 -0.75 0.7",
					"dmg_gas -1.18 -1.18 1.0",
					"burn2 0.56 0.75 0.5 group=k2",
					"burn2 -0.6 1.21 0.5 group=k2",
					"burn2 -0.85 -0.75 0.84 group=k2",
					"dock 0 1.9 0",
				]
			)
		)
	)


## In KRITISK the Heavy Yard's south shutter chars and stays (B24, the lead's rule of 2026-12-01:
## a gate burns like the wall it sits in): every hull prim of the shut shutter, its seams, drum and
## end plates is in `gate_s`, which dmg2 chars 100 and never hides. The team lintel over it stays
## out of `gate_s` and keeps its colour, so KRITISK keeps the owner's key share (P163's band).
func test_the_heavy_yard_south_shutter_chars_with_its_wall_in_kritisk() -> void:
	var model: ArtModel = load(YARD) as ArtModel
	var shutter: int = 0
	var lintel: int = 0
	for prim: ArtPrim in model.primitives(&"hull"):
		var centre: Vector3 = prim.aabb().get_center()
		if absf(centre.y - 0.88) > 0.04 or absf(centre.x) > 0.65:
			continue
		if prim.material == &"team":
			lintel += 1
			assert_str(String(prim.group)).override_failure_message(prim.line).is_not_equal(
				"gate_s"
			)
		else:
			shutter += 1
			assert_str(String(prim.group)).override_failure_message(prim.line).is_equal("gate_s")
	assert_int(shutter).is_equal(15)  # 6 slats, 6 seams, the drum, 2 end plates.
	assert_int(lintel).is_equal(1)
	var charred: bool = false
	for line: String in model.poses:
		var move: ArtMove = ArtMove.parse(line)
		if move == null or move.part != &"dmg2" or move.group != &"gate_s":
			continue
		assert_str(String(move.kind)).override_failure_message(line).is_equal("char")
		charred = charred or move.char_percent == 100.0
	assert_bool(charred).is_true()


func _model(category: StringName, extra: Array) -> ArtModel:
	var model: ArtModel = ArtModel.new()
	model.art_id = &"door_probe"
	model.faction = &"fossil"
	model.category = category
	model.footprint = 1 if category == &"bld" else 0
	model.prims = PackedStringArray(BASE + extra)
	return model


## A Salt Hall arm prim away from the mast's axis: the boom, the hose and its coupling.
func _off_salt_mast(prim: ArtPrim) -> bool:
	var at: Vector3 = prim.aabb().get_center()
	return Vector2(at.x, at.y).distance_to(SALT_MAST) > SALT_MAST_REACH
