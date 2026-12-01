extends GdUnitTestSuite
## `BakeShapes.cone`, the corner ramp's surface (plan row P688c, ADR 0055 R4 and R5): a rounded
## cone round the apex (quarter circles, not a mitred crease), the exact lift at every vertex of the
## mesh, no hole between the tone levels, and every corner piece of the rock model covering its
## whole tile.

const MAT: StringName = &"track"
const CLIMB: Vector2 = Vector2(-1.0, -1.0)
const APEX: Vector2 = Vector2(-0.5, -0.5)  ## the inner cell's own apex: the slope covers the tile.
const LEVELS: int = 64
const GRID: int = 32
const RISE: float = 0.8164966
const MODEL: String = "res://assets/art/models/terrain/rock_detail.tres"


func _lift(x: float, y: float) -> float:
	return BakeShapes.cone_lift(Vector2.ZERO, CLIMB, 2.0, x, y)


## The contours in the square are quarter circles round the apex, not the square contours of a
## mitred crease (lift from min(u, v)): the corner point of a one-tile square is as high as the
## point on the axis the same distance away, and the foot is 2 tiles from the apex.
func test_the_contours_are_circles_round_the_apex_not_a_mitre() -> void:
	assert_float(_lift(1.0, 1.0)).is_equal_approx(1.0 - sqrt(2.0) / 2.0, 1e-6)
	assert_float(_lift(1.0, 1.0)).is_equal_approx(_lift(sqrt(2.0), 0.0), 1e-6)
	assert_float(_lift(0.0, 0.0)).is_equal_approx(1.0, 1e-6)
	assert_float(_lift(1.5, 1.5)).is_equal_approx(0.0, 1e-6)  # past the foot's circle
	assert_float(_lift(-1.0, 0.5)).is_equal_approx(0.75, 1e-6)  # beside the cone: the arm's plane
	assert_float(_lift(0.5, -1.0)).is_equal_approx(0.75, 1e-6)


func _cone_mesh(level_from: int, level_to: int) -> BakeMesh:
	var m: BakeMesh = BakeMesh.new(&"cone_fixture")
	for level: int in range(level_from, level_to + 1):
		BakeShapes.cone(m, MAT, APEX, CLIMB, 2.0, RISE, level, LEVELS, GRID)
	return m


## The mesh stands exactly on the function: every vertex at the height `rise * lift`, over the tile
## and its 0.01 overlap, and the levels together are the whole grid, once each (no hole, no double).
func test_every_vertex_stands_on_the_surface_and_the_levels_tile_the_square() -> void:
	var m: BakeMesh = _cone_mesh(0, LEVELS)
	assert_int(m.triangles).is_equal(2 * GRID * GRID)
	var batch: BakeMesh.Batch = m.batches[MAT]
	for v: Vector3 in batch.vertices:  # Godot frame: x, up, z (the model's y)
		assert_float(absf(v.x)).is_less_equal(0.51 + 1e-5)
		assert_float(absf(v.z)).is_less_equal(0.51 + 1e-5)
		var at: float = RISE * BakeShapes.cone_lift(APEX, CLIMB, 2.0, v.x, v.z)
		assert_float(v.y).is_equal_approx(at, 1e-5)
	# Independent pins (R4, D = 2) at the mesh's four corners, 0.51 out: the apex side is the full
	# rise, the two side corners 1 - 1.01 / 2, the far one 1 - 1.01 sqrt(2) / 2. A wrong sign on the
	# climb moves them.
	var pins: Dictionary[Vector2, float] = {
		Vector2(-0.51, -0.51): 1.0,
		Vector2(0.51, -0.51): 0.495,
		Vector2(-0.51, 0.51): 0.495,
		Vector2(0.51, 0.51): 0.2859,
	}
	for corner: Vector2 in pins:
		var found: bool = false
		for v: Vector3 in batch.vertices:
			if absf(v.x - corner.x) < 1e-5 and absf(v.z - corner.y) < 1e-5:
				found = true
				assert_float(v.y).is_equal_approx(RISE * pins[corner], 1e-4)
		assert_bool(found).is_true()


## A level that is left out leaves a hole: the model must list every level its quads reach, so each
## corner piece of the rock model emits all 2 x 32 x 32 triangles of its cone.
func test_every_corner_piece_of_the_model_covers_its_whole_tile() -> void:
	var model: DetailModel = DetailModel.read(MODEL)
	var seen: Dictionary[StringName, BakeMesh] = {}
	for piece: DetailPart in model.parts:
		if piece.shape == &"cone":
			if not seen.has(piece.part):
				seen[piece.part] = BakeMesh.new(&"corner_fixture")
			piece.emit(seen[piece.part], false)
	assert_int(seen.size()).is_equal(16)
	for name: StringName in seen:
		assert_str(String(name)).starts_with("wall_corner_")
		var m: BakeMesh = seen[name]
		assert_int(m.triangles).is_equal(2 * GRID * GRID)
