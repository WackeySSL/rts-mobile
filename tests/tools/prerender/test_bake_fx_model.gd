extends GdUnitTestSuite
## The effect flipbooks' model and table (ADR 0059 section 3, plan row P760): a model's checks and
## base anchor, and the agreement of the models with the game's `FxRegions` table, on the fixture
## model (tests/tools/fixtures/prerender/fx/, a code-made puff, not art) and on the real folder,
## which P762 fills.

const FIXTURES: String = "res://tests/tools/fixtures/prerender/fx"
const FIXTURE: String = "res://tests/tools/fixtures/prerender/fx/fixture_puff_fx.tres"
const MODELS: String = "res://assets/art/models/fx"


func _fixture() -> BakeFxModel:
	return (load(FIXTURE) as BakeFxModel).duplicate() as BakeFxModel


func test_the_fixture_model_is_sound_and_its_anchor_is_its_base_in_texels() -> void:
	var model: BakeFxModel = _fixture()
	assert_array(model.problems()).is_empty()
	assert_vector(model.anchor_px()).is_equal_approx(Vector2(24.0, 41.28), Vector2(0.001, 0.001))


func test_the_puff_sits_on_its_base_at_birth_and_rises_with_age() -> void:
	var model: BakeFxModel = _fixture()
	assert_float(model.lift_px(0.0)).is_equal(model.radius_px(0.0))  # Its bottom on the anchor.
	assert_float(model.lift_px(1.0)).is_greater(model.lift_px(0.0) + model.rise * model.cell - 0.01)


func test_counts_out_of_range_are_named() -> void:
	var model: BakeFxModel = _fixture()
	model.frames = 0
	model.cell = 200
	var found: PackedStringArray = model.problems()
	assert_str("\n".join(found)).contains("frames 0").contains("cell 200")


func test_a_shade_tint_channel_outside_0_to_2_is_named() -> void:
	var model: BakeFxModel = _fixture()
	assert_object(model.shade_tint).is_equal(Color(1.0, 1.0, 1.0))  # White: the bake as before.
	model.shade_tint = Color(2.0, 0.0, 1.0)  # Both edges pass.
	assert_array(model.problems()).is_empty()
	for bad: Color in [Color(2.01, 1.0, 1.0), Color(1.0, -0.01, 1.0), Color(1.0, 1.0, 3.0)]:
		model.shade_tint = bad
		assert_str("\n".join(model.problems())).override_failure_message(str(bad)).contains(
			"shade_tint"
		)


func test_a_puff_that_can_reach_a_cell_edge_is_refused() -> void:
	var model: BakeFxModel = _fixture()
	model.radius = Vector2(0.3, 0.45)
	assert_str("\n".join(model.problems())).contains("reaches the cell's")
	model = _fixture()
	model.base = Vector2(0.1, 0.86)
	assert_str("\n".join(model.problems())).contains("reaches the cell's side")


func test_the_fixture_folder_agrees_with_a_table_that_lists_it() -> void:
	var anchors: Dictionary = {&"fixture_puff": _fixture().anchor_px()}
	assert_array(BakeFxModel.table_problems(FIXTURES, anchors, 48, 4)).is_empty()


func test_a_table_that_disagrees_with_the_models_is_named_line_by_line() -> void:
	var moved: Dictionary = {&"fixture_puff": Vector2(24.0, 40.0), &"ghost": Vector2(1.0, 1.0)}
	var found: String = "\n".join(BakeFxModel.table_problems(FIXTURES, moved, 96, 16))
	assert_str(found).contains("fixture_puff: anchor (24.0, 40.0) in the table")
	assert_str(found).contains("fixture_puff: 4 frames of 48 px, the table's are 16 of 96")
	assert_str(found).contains("ghost: in the game's table, no model")
	var none: String = "\n".join(BakeFxModel.table_problems(FIXTURES, {}, 48, 4))
	assert_str(none).contains("fixture_puff: no row in the game's table")


func test_the_real_models_agree_with_the_game_table() -> void:
	(
		assert_array(
			BakeFxModel.table_problems(MODELS, FxRegions.ANCHORS, FxRegions.CELL, FxRegions.FRAMES)
		)
		. is_empty()
	)


func test_the_table_gives_a_frame_its_cell_and_paths_in_the_fx_folder() -> void:
	assert_object(FxRegions.region(3)).is_equal(Rect2i(3 * 96, 0, 96, 96))
	assert_object(FxRegions.region(99)).is_equal(Rect2i(15 * 96, 0, 96, 96))  # Clamped.
	assert_str(FxRegions.path(&"smoke")).is_equal("res://assets/art/fx/smoke.png")
	assert_bool(ArtManifest.OWNED.has(FxRegions.DIR)).is_true()
