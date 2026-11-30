extends GdUnitTestSuite
## The door parts of the generator (ADR 0060 section 8, plan row P799a): `door` (the +y wall)
## and `door_e` (the +x wall) are pose parts of a building, drawn only in their opening frames over
## the hull, which keeps the shut door; a frame `hide`s the rows of the opening not open yet. A
## door lies in its wall and casts no shadow. The gates themselves are P798 (the Motor Hall) and
## P799b (the Heavy Yard).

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


func _model(category: StringName, extra: Array) -> ArtModel:
	var model: ArtModel = ArtModel.new()
	model.art_id = &"door_probe"
	model.faction = &"fossil"
	model.category = category
	model.footprint = 1 if category == &"bld" else 0
	model.prims = PackedStringArray(BASE + extra)
	return model
