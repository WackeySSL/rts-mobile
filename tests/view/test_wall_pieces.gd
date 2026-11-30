extends GdUnitTestSuite
## The relief pieces as canvas items (plan P741, ADR 0027 amendment P740), on the 8 x 6 wall rig:
## each row's pieces take draw indices 0, 1, ... in today's child order (cell by cell along the
## row, each cell face, top, rim); every item is freed on a rebuild, a new match and when the
## layer leaves (the owned-item counter comes back); a fog change writes one command set per
## piece and nothing when the state stands; and the code sets no material and keeps `clip_uv`
## off. That they draw what the `Sprite2D`s drew, pixel for pixel, is the render test
## tests/render/render_wall_pieces.gd (CI only).

const Rig: GDScript = preload("res://tests/view/support/wall_rig.gd")
const SOURCE: String = "res://game/view/WallPieces.gd"
const COLS: int = 8
const ROWS: int = 6

var _runner: MatchRunner
var _sort: WorldSort
var _fog: FogLayer
var _layer: WallLayer
var _owned_before: int = 0


func before_test() -> void:
	_owned_before = WallPieces.owned()
	_runner = auto_free(MatchRunner.new())
	_runner.snapshot = Rig.snapshot(true)
	_sort = auto_free(WorldSort.new())
	add_child(_sort)
	_fog = auto_free(FogLayer.new())
	_fog.runner = _runner
	add_child(_fog)
	_fog.set_process(false)


func _make() -> void:
	_layer = WallLayer.new()
	_layer.runner = _runner
	_layer.world_sort = _sort
	_layer.fog = _fog
	_layer.walls_enabled = true
	_layer.loader = func(_look: StringName) -> Dictionary[StringName, Image]: return Rig.pieces()
	add_child(_layer)
	_fog._process(0.0)
	_sort.bake(null)
	_layer._process(0.0)


func test_each_row_draws_its_pieces_in_todays_child_order() -> void:
	_make()
	var by_row: Dictionary = {}
	for d: int in COLS + ROWS - 1:  # Today's build order: diagonal by diagonal, column by column.
		for col: int in range(maxi(0, d - ROWS + 1), mini(d, COLS - 1) + 1):
			for piece: Dictionary in _layer.pieces_of((d - col) * COLS + col):
				var row: Node2D = piece["row"]
				assert_object(row).is_same(_layer.row_node(d))
				var seen: Array = by_row.get_or_add(row, [])
				assert_int(piece["draw_index"]).is_equal(seen.size())
				seen.append(piece["key"])
				assert_bool((piece["item"] as RID).is_valid()).is_true()
	assert_int(by_row.size()).is_equal(_layer.row_count())
	var total: int = 0
	for row: Node2D in by_row:
		assert_int(row.get_child_count()).is_equal(0)  # No node per piece.
		total += (by_row[row] as Array).size()
	assert_int(total).is_equal(_layer.piece_count())
	_layer.free()


func test_items_are_freed_on_a_rebuild_a_new_match_and_when_the_layer_leaves() -> void:
	_make()
	var made: int = _layer.piece_count()
	assert_int(made).is_greater(0)
	assert_int(WallPieces.owned() - _owned_before).is_equal(made)
	_runner.snapshot.terrain[0] = 1  # New rock: a rebuild.
	_runner.snapshot.map_version += 1
	_layer._process(0.0)
	assert_int(WallPieces.owned() - _owned_before).is_equal(_layer.piece_count())
	_runner.snapshot.match_serial += 1  # A new match.
	_layer._process(0.0)
	assert_int(WallPieces.owned() - _owned_before).is_equal(_layer.piece_count())
	_layer.free()
	assert_int(WallPieces.owned()).is_equal(_owned_before)


func test_a_fog_change_writes_one_command_set_per_piece_and_none_when_it_stands() -> void:
	_make()
	var cell: int = 18  # (2, 2): a face and a top.
	var pieces: int = _layer.pieces_of(cell).size()
	assert_int(pieces).is_greater(0)
	var before: int = _layer.write_count()
	_layer._set_state(cell, WallLayer.State.DIM)
	assert_int(_layer.write_count() - before).is_equal(pieces)
	for piece: Dictionary in _layer.pieces_of(cell):
		assert_bool(piece["visible"]).is_true()
		var region: Rect2 = Rect2(_sort.atlas.wall_region(piece["key"]))
		assert_that(piece["region_rect"]).is_equal(region)  # Lit and dim share the region.
		assert_that(piece["colour"]).is_equal(IsoAtlas.state_colour(true, _sort.wall_shade))
	_layer._set_state(cell, WallLayer.State.DIM)  # It stands: no write.
	assert_int(_layer.write_count() - before).is_equal(pieces)
	_layer._set_state(cell, WallLayer.State.HIDDEN)
	for piece: Dictionary in _layer.pieces_of(cell):
		assert_bool(piece["visible"]).is_false()
	_layer.free()


func test_the_items_take_no_material_and_keep_clip_uv_off() -> void:
	var code: String = FileAccess.get_file_as_string(SOURCE)
	for banned: String in ["canvas_item_set_material", "set_use_parent_material", "modulate"]:
		assert_bool(code.contains(banned)).override_failure_message(banned).is_false()
	# The draw call: the state colour, not transposed, clip_uv off (`Sprite2D`'s default).
	assert_bool(code.contains("region, colour, false, false")).is_true()
	assert_bool(code.contains("func _process")).is_false()  # Nothing runs per frame.
	assert_bool(code.contains("func _physics_process")).is_false()


func test_a_dim_piece_draws_the_dim_colour_and_a_lit_piece_white() -> void:
	_make()
	var cell: int = 18
	var pieces: int = _layer.pieces_of(cell).size()
	var dim: Color = IsoAtlas.state_colour(true, _sort.wall_shade)
	assert_float(dim.r).is_equal_approx(1.0 - _sort.wall_shade / 255.0, 0.0001)
	assert_that(dim).is_equal(Color(dim.r, dim.r, dim.r, 1.0))
	var steps: Array[int] = [WallLayer.State.DIM, WallLayer.State.LIT, WallLayer.State.DIM]
	for state: int in steps:
		var before: int = _layer.write_count()
		_layer._set_state(cell, state)
		assert_int(_layer.write_count() - before).is_equal(pieces)  # One command set a piece.
		for piece: Dictionary in _layer.pieces_of(cell):
			assert_that(piece["colour"]).is_equal(
				dim if state == WallLayer.State.DIM else Color.WHITE
			)
			assert_that(piece["region_rect"]).is_equal(Rect2(_sort.atlas.wall_region(piece["key"])))
	_layer.free()


func test_a_frame_with_no_fog_change_writes_nothing() -> void:
	_make()
	var before: int = _layer.write_count()
	for frame: int in 5:
		_layer._process(0.0)
	assert_int(_layer.write_count()).is_equal(before)
	_layer.free()


func test_the_page_holds_no_dim_key() -> void:
	_make()
	for key: StringName in Rig.pieces():
		assert_bool(_sort.atlas.wall_region(key).has_area()).is_true()
	(
		assert_bool(
			IsoAtlas.wall_band(Rig.pieces()).keys().any(
				func(name: StringName) -> bool: return String(name).begins_with("dim:")
			)
		)
		. is_false()
	)
	_layer.free()
