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
			assert_str(path).ends_with("renew_factory_%s_f%d.svg" % [part, frame])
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


func _model(category: StringName, extra: Array) -> ArtModel:
	var model: ArtModel = ArtModel.new()
	model.art_id = &"door_probe"
	model.faction = &"fossil"
	model.category = category
	model.footprint = 1 if category == &"bld" else 0
	model.prims = PackedStringArray(BASE + extra)
	return model
