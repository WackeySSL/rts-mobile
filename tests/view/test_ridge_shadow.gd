extends GdUnitTestSuite
## The ridge's cast shadow on the ground (plan row P656c2b, Michael 2026-12-01 "shadow only"): a
## ridge look's ground layer has a shade layer over its edges, and every cell that is not rock with
## a rock neighbour at nw (x - 1), the side away from the light, gets the band along its nw edge
## (`nw_w` when the w diagonal is rock too); no other cell does. A kit that raises no rock has no
## shade layer. The two pieces darken only a band along their nw edge, and the Crags ground page
## keeps its rows.

const Rig: GDScript = preload("res://tests/view/support/ground_rig.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const CRAGS_KIT: String = "res://assets/art/terrain/looks/crags/kit.tres"
const MAP: String = "res://data/maps/curlew_crags.tres"
## Rock (#) with ground around it: (1, 1) and (1, 2) a pair, (5, 3) and (6, 3) a pair along x (a
## rock cell with rock at its nw takes no shadow), (3, 5) at the foot, and (7, 0) at the end of the
## first row (the next row's first cell has no nw neighbour: none, not a wrap).
const ROWS: PackedStringArray = [
	".......#",
	".#......",
	".#......",
	".....##.",
	"........",
	"...#....",
]
const PAGE_ROWS: int = 408  ## Curlew Crags' ground page: the 2 shadow pieces fit its 6 shelves.
const PAGE_ROWS_MAX: int = 512
## A shadow piece's texels lie this close to its nw edge (texels, 1x, across the edge): the band
## of the L0 step, 0.27 tile tall, cast 0.8 tile per tile of height along +x (`BakeMesh` flattens
## along x only), plus its lip stones (measured: 15.0).
const BAND_TEXELS_MAX: float = 16.0
const W_CORNER_TEXELS: int = 24  ## The columns near the w corner checked below it.
const W_CORNER_ROW: int = 35  ## From 3 rows below the w corner (32): nw_w's band only (measured).


func after_test() -> void:
	CommandQueue.clear()


func test_a_ridge_look_shades_the_cells_se_of_its_rock_and_no_other() -> void:
	var ground: GroundLayer = await _ground(ROWS, &"crags")
	var shade: TileMapLayer = ground.shade_layer()
	assert_object(shade).is_not_null()
	# Over the edges, under the fields (the ore stages) and the bridges.
	assert_int(shade.get_index()).is_equal(ground.edge_layer().get_index() + 1)
	var kit: TerrainKitDef = load(CRAGS_KIT) as TerrainKitDef
	var nw: Vector2i = ground.atlas().kit_coords(TerrainKitDef.key(&"rock", WallKit.SHADOW, &"nw"))
	var nw_w: Vector2i = ground.atlas().kit_coords(
		TerrainKitDef.key(&"rock", WallKit.SHADOW, &"nw_w")
	)
	assert_bool(kit.raised_walls).is_true()
	assert_that(nw).is_not_equal(Vector2i(-1, -1))
	assert_that(nw_w).is_not_equal(Vector2i(-1, -1))
	var expected: Dictionary[Vector2i, Vector2i] = {
		Vector2i(2, 1): nw_w,  # The pair's upper cell: its w diagonal (1, 2) is rock too.
		Vector2i(2, 2): nw,
		Vector2i(7, 3): nw,  # (6, 3) is rock with rock at its nw: no shadow on rock.
		Vector2i(4, 5): nw,
	}
	for row: int in ROWS.size():
		for col: int in ROWS[0].length():
			var at: Vector2i = Vector2i(col, row)
			assert_that(shade.get_cell_atlas_coords(at)).override_failure_message(str(at)).is_equal(
				expected.get(at, Vector2i(-1, -1))
			)


func test_a_kit_that_raises_no_rock_has_no_shade_layer() -> void:
	var ground: GroundLayer = await _ground(ROWS, &"")
	assert_object(ground.shade_layer()).is_null()
	ground = await _ground(ROWS, &"heron")  # A look kit of its own, flat rock.
	assert_object(ground.shade_layer()).is_null()
	# Crags' own kit with its shadow pieces, but not raised: no shadow either.
	var flat: TerrainKitDef = (load(CRAGS_KIT) as TerrainKitDef).duplicate()
	flat.raised_walls = false
	ground = await _ground(ROWS, &"", flat)
	assert_object(ground.shade_layer()).is_null()
	var raised: TerrainKitDef = (load(CRAGS_KIT) as TerrainKitDef).duplicate()
	ground = await _ground(ROWS, &"", raised)
	assert_object(ground.shade_layer()).is_not_null()


func test_the_pieces_darken_a_band_along_the_nw_edge_and_the_page_keeps_its_rows() -> void:
	var kit: TerrainKitDef = load(CRAGS_KIT) as TerrainKitDef
	for mask: StringName in [&"nw", &"nw_w"]:
		var key: StringName = TerrainKitDef.key(&"rock", WallKit.SHADOW, mask)
		var image: Image = (load(kit.dir.path_join(kit.pieces[key])) as Texture2D).get_image()
		assert_that(Vector2i(image.get_size())).is_equal(TerrainKitDef.TILE)
		var dark: int = 0
		for y: int in image.get_height():
			for x: int in image.get_width():
				var c: Color = image.get_pixel(x, y)
				if c.a < 0.05:
					continue
				dark += 1
				assert_float(c.v).override_failure_message(key).is_less(0.05)  # Black, alpha only.
				# Texels across the nw edge, the line from the w corner (0, 32) to the n one (64, 0).
				var across: float = (float(x) + 0.5) * 0.5 + (float(y) + 0.5) - 32.0
				(
					assert_float(across / sqrt(1.25))
					. override_failure_message("%s (%d, %d)" % [key, x, y])
					. is_less(BAND_TEXELS_MAX)
				)
		assert_int(dark).override_failure_message(key).is_greater(100)
		# Below the w corner (0, 32), along the sw edge: only `nw_w`'s band runs on there (the w
		# diagonal is rock); `nw` ends round before it (the rock's outer s corner).
		var below_w: int = 0
		for y: int in range(W_CORNER_ROW, image.get_height()):
			for x: int in W_CORNER_TEXELS:
				below_w += int(image.get_pixel(x, y).a >= 0.15)
		if mask == &"nw_w":
			assert_int(below_w).is_greater(30)
		else:
			assert_int(below_w).is_equal(0)
	var map: MapDef = load(MAP) as MapDef
	var ids: Array[StringName] = []
	for def: TerrainDef in map.terrain.terrains:
		ids.append(def.id)
	var art: GroundAtlas = GroundAtlas.build(ids, &"crags", GroundAtlas.LOOK_ROOT, kit)
	assert_int(art.kit_image().get_height()).is_equal(PAGE_ROWS)
	assert_int(PAGE_ROWS).is_less_equal(PAGE_ROWS_MAX)


## A ground layer on a map of `rows` whose look is `look`, filled; `kit` stands in for the
## standard kit (the kit of a map with no look).
func _ground(rows: PackedStringArray, look: StringName, kit: TerrainKitDef = null) -> GroundLayer:
	var scenario: ScenarioDef = Rig.scenario(rows)
	scenario.map.ground_look = look
	var runner: MatchRunner = auto_free(Rig.runner(scenario))
	var ground: GroundLayer = auto_free(GroundLayer.new())
	ground.runner = runner
	ground.kit = kit if kit != null else load(KIT) as TerrainKitDef
	add_child(ground)
	await await_idle_frame()
	return ground
