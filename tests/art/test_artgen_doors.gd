extends GdUnitTestSuite
## The door parts of the generator (ADR 0060 section 8, plan row P799a): `door` (the +y wall)
## and `door_e` (the +x wall) are pose parts of a building, drawn only in their opening frames over
## the hull, which keeps the shut door; a frame `hide`s the rows of the opening not open yet. A
## door lies in its wall and casts no shadow. The gates themselves are P798 (the Motor Hall) and
## P799b (the Heavy Yard). The Motor Hall's sliding-slat gate (P798, Michael, 2026-11-30, from
## `docs/proof/p798/` on `claude/p798-slats-proof`): two leaves that slide into the walls, opening
## from the middle out over three frames over a mint guide strip, at the exit's depth.

const HALL: String = "res://assets/art/models/renew/renew_factory.tres"
const HALL_DEF: String = "res://data/units/renew_factory.tres"
const DOOR_FRAMES: int = 3
## The depth of the Motor Hall's door plane behind its exit cell's centre (plan P792/P796:
## `BuildingDef.door_depth_milli` 1000). The data's own value once P796 sets it above 0.
const HALL_DOOR_DEPTH_MILLI: int = 1000
const PLANE_TOLERANCE: float = 0.02  ## Tiles: the door's boxes are 0.02 deep.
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


## The shipped sheet has the part the view reads (P797's `BuildingDoors`: `door`, frames `_f<K>`),
## three frames, each file on disk.
func test_the_motor_hall_sheet_has_a_door_of_three_frames() -> void:
	var sheet: IsoSheetDef = (load(IsoIndex.PATH) as IsoIndex).sheet(&"renew_factory")
	assert_bool(sheet.has_part(ArtPrim.DOOR)).is_true()
	assert_bool(sheet.has_part(ArtPrim.DOOR_E)).is_false()
	assert_int(sheet.frame_count(ArtPrim.DOOR)).is_equal(DOOR_FRAMES)
	for frame: int in DOOR_FRAMES:
		var path: String = sheet.path(ArtPrim.DOOR, -1, frame)
		assert_str(path).ends_with("renew_factory_door_f%d.svg" % frame)
		assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()


## Each frame of the Motor Hall's gate opens it wider from the middle out, the leaves sliding into
## the walls: symmetric about the middle, a mint guide strip in every frame, the last all of it.
func test_the_motor_hall_gate_slides_open_from_the_middle_out() -> void:
	var model: ArtModel = load(HALL) as ArtModel
	assert_int(model.pose_frames(ArtPrim.DOOR)).is_equal(DOOR_FRAMES)
	var full: float = 0.0
	for prim: ArtPrim in model.primitives(ArtPrim.DOOR):
		full = maxf(full, prim.aabb().end.x)
	var reach: Array[float] = []
	for frame: int in DOOR_FRAMES:
		var low: float = INF
		var high: float = -INF
		var mint: bool = false
		for prim: ArtPrim in model.frame_prims(ArtPrim.DOOR, frame):
			low = minf(low, prim.aabb().position.x)
			high = maxf(high, prim.aabb().end.x)
			mint = mint or prim.material == &"mint"
		var label: String = "f%d" % frame
		assert_float(low + high).override_failure_message(label).is_equal_approx(0.0, 0.001)
		assert_bool(mint).override_failure_message(label + " has no guide strip").is_true()
		reach.append(high / full)
	assert_float(reach[0]).is_between(0.25, 0.4)
	assert_float(reach[1]).is_between(0.6, 0.75)
	assert_float(reach[2]).is_equal_approx(1.0, 0.001)


## The gate lies in the +y wall in the exit cell's column, at the exit's depth: the exit cell's
## centre is `door_depth_milli` in front of the door plane, so a tank born in the doorway drives out
## of the gate the art draws.
func test_the_motor_hall_door_lies_in_its_wall_at_the_exit_depth() -> void:
	var def: BuildingDef = load(HALL_DEF) as BuildingDef
	var n: int = def.footprint.x
	# 0 until P796 turns the drive-out on; then the data's own depth.
	var depth: int = def.door_depth_milli if def.door_depth_milli > 0 else HALL_DOOR_DEPTH_MILLI
	var want: float = depth / 1000.0
	var exit_y: float = def.exit.y + 0.5 - n / 2.0
	var from_x: float = def.exit.x - n / 2.0
	for prim: ArtPrim in (load(HALL) as ArtModel).primitives(ArtPrim.DOOR):
		var box: AABB = prim.aabb()
		var label: String = prim.line
		assert_float(exit_y - box.get_center().y).override_failure_message(label).is_equal_approx(
			want, PLANE_TOLERANCE
		)
		(
			assert_bool(box.position.x >= from_x and box.end.x <= from_x + 1.0)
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
