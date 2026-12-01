extends GdUnitTestSuite
## The crater sheet's models and table (ADR 0059 section 3, plan row P761): a model's checks, its
## ground circle (the 2:1 ellipse of `ground_milli` round its anchor, the view's own ellipse at the
## art's 2x), its flat edge, and the agreement of the four models with `CraterRegions`.

const BakeCrater: GDScript = preload("res://tools/prerender/bake_crater.gd")
const MODELS: String = "res://assets/art/models/fx/craters"


func _model(id: String = "crater_a") -> BakeCraterModel:
	return (load(MODELS.path_join(id + ".tres")) as BakeCraterModel).duplicate() as BakeCraterModel


func test_the_four_models_are_sound() -> void:
	var models: Array[BakeCraterModel] = BakeCraterModel.read_all(MODELS)
	assert_int(models.size()).is_equal(4)
	for model: BakeCraterModel in models:
		assert_array(model.problems()).override_failure_message(model.crater_id).is_empty()


func test_the_ground_circle_is_the_view_s_ellipse_at_the_art_scale() -> void:
	for id: String in ["crater_a", "scorch_shell"]:
		var model: BakeCraterModel = _model(id)
		var view: Vector2 = IsoProjection.ellipse_px(model.ground_milli) / WorldSort.ART_SCALE
		assert_vector(model.ground_half_px()).is_equal_approx(view, Vector2(0.01, 0.01))
	# The craters' circle is the crater art's: radius 1500, as `DecalLayer` scales the art.
	for id: String in ["crater_a", "crater_b", "crater_c"]:
		assert_int(_model(id).ground_milli).override_failure_message(id).is_equal(
			DecalLayer.CRATER_ART_RADIUS_MILLI
		)


func test_the_ground_is_flat_from_the_circle_out_and_see_through_at_it() -> void:
	var model: BakeCraterModel = _model()
	for k: int in 36:
		var ang: float = TAU * float(k) / 36.0
		var x: float = cos(ang) * BakeCraterModel.FLAT_FROM
		var z: float = sin(ang) * BakeCraterModel.FLAT_FROM
		assert_float(model.height(x, z)).is_equal(0.0)
		assert_float(model.colour(cos(ang), sin(ang)).a).is_equal(0.0)
	assert_float(model.height(0.0, 0.0)).is_less(-0.1)  # The pit.
	assert_float(model.colour(0.0, 0.0).a).is_equal(1.0)


func test_the_noise_is_the_same_for_the_same_inputs_and_moves_with_the_seed() -> void:
	var model: BakeCraterModel = _model()
	var other: BakeCraterModel = _model("crater_b")
	assert_float(model.noise(3.3, 1.7, 2)).is_equal(model.noise(3.3, 1.7, 2))
	assert_float(model.noise(3.3, 1.7, 2)).is_between(0.0, 1.0)
	assert_float(model.noise(3.3, 1.7, 2)).is_not_equal(other.noise(3.3, 1.7, 2))


func test_a_circle_or_a_rim_that_reaches_the_cell_edge_is_refused() -> void:
	var model: BakeCraterModel = _model()
	model.ground_milli = 1700
	assert_str("\n".join(model.problems())).contains("reaches the cell's side")
	model = _model()
	model.anchor = Vector2(144, 70)
	assert_str("\n".join(model.problems())).contains("reaches the cell's top or bottom")
	model = _model()
	model.grid = 4
	model.debris = 99
	assert_str("\n".join(model.problems())).contains("grid 4").contains("debris 99")


func test_the_models_agree_with_the_game_table() -> void:
	var found: PackedStringArray = BakeCraterModel.table_problems(
		BakeCraterModel.read_all(MODELS),
		CraterRegions.RECTS,
		CraterRegions.ANCHORS,
		CraterRegions.GROUND
	)
	assert_array(found).is_empty()


func test_a_table_that_disagrees_is_named_line_by_line() -> void:
	var models: Array[BakeCraterModel] = [_model()]
	var rects: Dictionary = {&"crater_a": Rect2i(0, 0, 100, 100), &"ghost": Rect2i()}
	var anchors: Dictionary = {&"crater_a": Vector2(1, 1)}
	var found: String = "\n".join(
		BakeCraterModel.table_problems(models, rects, anchors, {&"crater_a": 900})
	)
	assert_str(found).contains("crater_a: rect")
	assert_str(found).contains("crater_a: anchor (1.0, 1.0) in the table")
	assert_str(found).contains("crater_a: ground 900 in the table, 1500 in the model")
	assert_str(found).contains("ghost: in the game's table, no model")
	var none: String = "\n".join(BakeCraterModel.table_problems(models, {}, {}, {}))
	assert_str(none).contains("crater_a: no row in the game's table")


func test_the_mesh_is_a_square_grid_with_the_see_through_corners_left_out() -> void:
	var model: BakeCraterModel = _model("scorch_shell")
	var mesh: ArrayMesh = BakeCrater.mesh(model)
	var count: int = mesh.surface_get_array_len(0)
	assert_int(count % 6).is_equal(0)
	assert_int(count).is_less(model.grid * model.grid * 6)  # The corners outside the circle.
	assert_int(count).is_greater(model.grid * model.grid * 6 / 2)


func test_every_model_file_writes_every_export_so_the_manifest_hash_sees_it() -> void:
	# A value left at the script's default is not in the file, so changing that default would move
	# no source hash in the manifest and `--check` could miss a stale sheet.
	var names: PackedStringArray = []
	for property: Dictionary in BakeCraterModel.new().get_property_list():
		if (
			property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE
			and property.usage & PROPERTY_USAGE_EDITOR
		):
			names.append(property.name)
	assert_array(names).contains(["earth", "soot", "rock", "rim_height", "seed"])
	for file: String in DirAccess.get_files_at(MODELS):
		if not file.ends_with(".tres"):
			continue
		var text: String = FileAccess.get_file_as_string(MODELS.path_join(file))
		for name: String in names:
			assert_str(text).override_failure_message("%s: %s" % [file, name]).contains(
				"\n%s = " % name
			)
