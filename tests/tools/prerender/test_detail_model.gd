extends GdUnitTestSuite
## The `_detail.tres` schema and reader (plan row P656a, ADR 0053 section 5): a committed fixture
## loads, builds the same triangles every time, mirrors and repeats its parts, and a seeded
## variation that depends on the seed in the data only.

const FIXTURE: String = "res://tests/tools/fixtures/prerender/fixture_box_detail.tres"
const BOX: int = 60  ## A bevelled box: six faces, ten triangles each.
const CYLINDER_8: int = 8 * 8  ## 8 segments, chamfered: eight triangles a segment.


func _built(model: DetailModel, part: StringName) -> BakeMesh:
	var m: BakeMesh = BakeMesh.new(model.art_id)
	model.build(part, m)
	return m


func test_the_fixture_reads_as_a_sound_model() -> void:
	var model: DetailModel = DetailModel.read(FIXTURE)
	assert_object(model).is_not_null()
	assert_array(model.problems()).is_empty()
	assert_array(model.part_names()).contains_exactly([&"hull", &"turret"])
	assert_str(String(model.art_id)).is_equal("fixture_box")


func test_a_part_builds_its_box_and_its_mirrored_repeated_cylinders() -> void:
	var model: DetailModel = DetailModel.read(FIXTURE)
	# One box, then a cylinder mirrored across y and repeated 3 times: 6 cylinders.
	assert_int(_built(model, &"hull").triangles).is_equal(BOX + 6 * CYLINDER_8)
	assert_int(_built(model, &"turret").triangles).is_equal(BOX)


func test_the_same_data_builds_the_same_mesh_and_the_seed_moves_the_jitter() -> void:
	var model: DetailModel = DetailModel.read(FIXTURE)
	var first: BakeMesh.Batch = _built(model, &"hull").batches[&"steel"]
	var again: BakeMesh.Batch = _built(model, &"hull").batches[&"steel"]
	assert_array(first.vertices).is_equal(again.vertices)
	var other: DetailModel = model.duplicate()
	other.variation_seed = model.variation_seed + 1
	var moved: BakeMesh.Batch = _built(other, &"hull").batches[&"steel"]
	assert_array(first.vertices).is_not_equal(moved.vertices)
	assert_int(first.vertices.size()).is_equal(moved.vertices.size())


func test_the_hash_is_a_pure_function_in_the_unit_interval() -> void:
	var seen: Dictionary = {}
	for i: int in 200:
		var h: float = DetailModel.hash01(42, i, i * 3)
		assert_float(h).is_between(0.0, 0.99999999)
		assert_float(DetailModel.hash01(42, i, i * 3)).is_equal(h)
		seen[snappedf(h, 0.01)] = true
	assert_int(seen.size()).is_greater(60)  # spread, not a constant


func test_problems_name_an_unknown_shape_a_missing_material_and_a_zero_count() -> void:
	var model: DetailModel = DetailModel.read(FIXTURE).duplicate(true)
	model.parts[0].shape = &"sphere"
	model.parts[1].material = &"gold"
	model.parts[2].count = 0
	var found: String = "\n".join(model.problems())
	assert_str(found).contains("part 0: unknown shape sphere")
	assert_str(found).contains("part 1: unknown material gold")
	assert_str(found).contains("part 2: count under 1")
	assert_str(found).not_contains("jitter")
	model.parts[0].jitter = -0.1
	model.parts[1].jitter = 1.5
	model.parts[2].jitter = 1.0  # The ends of the range are fine.
	found = "\n".join(model.problems())
	assert_str(found).contains("part 0: jitter -0.1 outside 0 to 1")
	assert_str(found).contains("part 1: jitter 1.5 outside 0 to 1")
	assert_str(found).not_contains("part 2: jitter")


func _quad_model() -> DetailModel:
	var model: DetailModel = DetailModel.new()
	model.art_id = &"quad_fixture"
	var steel: DetailMaterial = DetailMaterial.new()
	steel.id = &"steel"
	model.materials = [steel]
	var ground: DetailPart = DetailPart.new()
	ground.part = &"flat"
	ground.shape = &"quad"
	ground.material = &"steel"
	ground.size = Vector3(1.0, 1.0, 0.0)
	var post: DetailPart = DetailPart.new()
	post.part = &"flat"
	post.shape = &"cylinder"
	post.material = &"steel"
	post.b = Vector3(0.0, 0.0, 0.2)
	post.radius = 0.05
	post.segs = 6
	model.parts = [ground, post]
	return model


func test_a_quad_is_one_flat_face_with_no_sides_and_reaches_no_height() -> void:
	var model: DetailModel = _quad_model()
	assert_array(model.problems()).is_empty()
	var only_ground: BakeMesh = BakeMesh.new(&"quad_fixture")
	model.parts[0].emit(only_ground, false)
	assert_int(only_ground.triangles).is_equal(2)
	for normal: Vector3 in only_ground.batches[&"steel"].normals:
		assert_vector(normal).is_equal(Vector3.UP)
	assert_float(model.parts[0].top()).is_equal(0.0)
	assert_float(model.parts[1].top()).is_equal_approx(0.2, 0.0001)


func test_a_minimum_top_leaves_out_what_lies_on_the_ground() -> void:
	var model: DetailModel = _quad_model()
	var all: BakeMesh = BakeMesh.new(&"quad_fixture")
	model.build(&"flat", all)
	var tall: BakeMesh = BakeMesh.new(&"quad_fixture")
	model.build(&"flat", tall, 0.02)
	assert_int(all.triangles).is_greater(tall.triangles)
	assert_int(tall.triangles).is_equal(all.triangles - 2)


## The highest vertex z of `piece` as `build` emits it, every copy included (the batches hold
## Godot's frame, `BakeMesh.to_godot`: the grid's z is their y).
func _mesh_top(piece: DetailPart) -> float:
	var model: DetailModel = _quad_model()
	piece.part = &"probe"
	piece.material = &"steel"
	model.parts = [piece]
	var mesh: BakeMesh = BakeMesh.new(&"top_probe")
	model.build(&"probe", mesh)
	var high: float = -INF
	for v: Vector3 in mesh.batches[&"steel"].vertices:
		high = maxf(high, v.y)
	return high


func test_top_counts_a_tilted_cylinder_and_cone_by_their_end_discs() -> void:
	var lying: DetailPart = DetailPart.new()
	lying.shape = &"cylinder"
	lying.a = Vector3(0.0, 0.0, 0.01)
	lying.b = Vector3(0.5, 0.0, 0.01)
	lying.radius = 0.05
	lying.bevel = 0.0
	assert_float(lying.top()).is_equal_approx(0.06, 0.0001)
	assert_float(lying.top()).is_greater_equal(_mesh_top(lying) - 0.0001)
	var tilted: DetailPart = lying.duplicate()
	tilted.b = Vector3(0.3, 0.1, 0.4)
	tilted.radius2 = 0.02
	tilted.segs = 64
	assert_float(tilted.top()).is_equal_approx(_mesh_top(tilted), 0.002)
	var upright: DetailPart = lying.duplicate()
	upright.b = Vector3(0.0, 0.0, 0.2)
	assert_float(upright.top()).is_equal_approx(0.2, 0.0001)


func test_top_counts_a_tilted_torus_by_its_ring() -> void:
	var ring: DetailPart = DetailPart.new()
	ring.shape = &"torus"
	ring.a = Vector3(0.0, 0.0, 0.0)
	ring.b = Vector3(1.0, 0.0, 0.0)  # standing on edge
	ring.radius = 0.2
	ring.radius2 = 0.03
	ring.segs = 64
	ring.sides = 16
	assert_float(ring.top()).is_equal_approx(0.23, 0.0001)
	assert_float(ring.top()).is_equal_approx(_mesh_top(ring), 0.002)
	var flat: DetailPart = ring.duplicate()
	flat.b = Vector3(0.0, 0.0, 1.0)
	assert_float(flat.top()).is_equal_approx(0.03, 0.0001)


func test_top_counts_the_highest_copy_of_a_repeat_and_its_jitter() -> void:
	var stack: DetailPart = DetailPart.new()
	stack.shape = &"box"
	stack.a = Vector3(0.0, 0.0, 0.0)
	stack.size = Vector3(0.1, 0.1, 0.02)
	stack.bevel = 0.0
	stack.count = 4
	stack.step = Vector3(0.0, 0.0, 0.05)
	assert_float(stack.top()).is_equal_approx(0.01 + 0.15, 0.0001)
	assert_float(stack.top()).is_equal_approx(_mesh_top(stack), 0.0001)
	stack.jitter = 0.4
	assert_float(stack.top()).is_equal_approx(0.16 + 0.01, 0.0001)
	assert_float(stack.top()).is_greater_equal(_mesh_top(stack) - 0.0001)
	var down: DetailPart = stack.duplicate()
	down.step = Vector3(0.0, 0.0, -0.05)
	down.jitter = 0.0
	assert_float(down.top()).is_equal_approx(0.01, 0.0001)
	down.jitter = 0.4  # A falling stack: only the first copy's jitter lifts it, half a step at most.
	assert_float(down.top()).is_equal_approx(0.01 + 0.01, 0.0001)
	assert_float(down.top()).is_greater_equal(_mesh_top(down) - 0.0001)


func test_top_counts_a_rising_bar_by_its_box_corners() -> void:
	var rising: DetailPart = DetailPart.new()
	rising.shape = &"bar"
	rising.a = Vector3(0.0, 0.0, 0.0)
	rising.b = Vector3(0.3, 0.1, 0.4)
	rising.size = Vector3(1.0, 0.06, 0.04)
	rising.bevel = 0.0
	assert_float(rising.top()).is_greater(0.4)
	assert_float(rising.top()).is_equal_approx(_mesh_top(rising), 0.0001)
	var steep: DetailPart = rising.duplicate()
	steep.b = Vector3(0.01, 0.0, 0.5)  # the other branch of the bar's frame
	assert_float(steep.top()).is_equal_approx(_mesh_top(steep), 0.0001)
	var level: DetailPart = rising.duplicate()
	level.a = Vector3(0.0, 0.0, 0.1)
	level.b = Vector3(0.5, 0.2, 0.1)
	assert_float(level.top()).is_equal_approx(0.12, 0.0001)
	assert_float(level.top()).is_equal_approx(_mesh_top(level), 0.0001)


func test_top_counts_a_dome_facing_sideways_by_its_base_rim() -> void:
	var side: DetailPart = DetailPart.new()
	side.shape = &"dome"
	side.a = Vector3(0.0, 0.0, 0.05)
	side.b = Vector3(1.0, 0.0, 0.0)
	side.radius = 0.1
	side.segs = 64
	assert_float(side.top()).is_equal_approx(0.15, 0.0001)
	assert_float(side.top()).is_equal_approx(_mesh_top(side), 0.002)
	var leaning: DetailPart = side.duplicate()
	leaning.b = Vector3(1.0, 0.0, 1.0)
	leaning.radius2 = 1.5
	assert_float(leaning.top()).is_equal_approx(_mesh_top(leaning), 0.002)
	var upright: DetailPart = side.duplicate()
	upright.b = Vector3(0.0, 0.0, 1.0)
	assert_float(upright.top()).is_equal_approx(0.05 + 0.1 * BakeShapes.DOME_RISE, 0.0001)
	assert_float(upright.top()).is_equal_approx(_mesh_top(upright), 0.0001)
