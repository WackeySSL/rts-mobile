extends GdUnitTestSuite
## The placement ghost and the wall layer's hand-over of the relief (ADR 0055 section 9, plan
## P687): the ghost's cells, picture, glyph and word are drawn lifted onto a plateau, a site on high
## ground is placed where it is seen, and `WallLayer` gives the sorted world its relief on a relief
## map only. The ghost runs on the main scene as `test_ghost_layer.gd` does.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/input/support/placement_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const SANDBOX: String = "res://data/maps/walls_sandbox.tres"
const COLS: int = 32  # The sandbox as P686b left it (32 x 38).
const ROWS: int = 38
const AT: Vector2i = Vector2i(11, 7)

var _window_size_before: Vector2i
var _main: Node2D
var _runner: MatchRunner
var _placement: PlacementController
var _layer: GhostLayer
var _sort: WorldSort


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	get_window().size = ScreenSizes.LANDSCAPE[0]
	await await_idle_frame()
	_main = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	(_main.get_node("MatchRunner") as MatchRunner).scenario = Rig.scenario()
	add_child(_main)
	await await_idle_frame()
	_runner = _main.get_node("MatchRunner")
	_runner.paused = true
	Rig.make_ready(_runner.snapshot, _runner.snapshot.type_ids.find(Rig.PLANT))
	Rig.explore(_runner.snapshot)
	_placement = _main.get_node("PlacementController")
	_layer = _main.get_node("GhostLayer")
	_sort = _main.get_node("WorldSort")


func after_test() -> void:
	MenuRig.end()


## A plateau under the whole map but its first and last two rows and columns.
func _plateau() -> ReliefField:
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(32 * 32)
	for row: int in range(2, 30):
		for col: int in range(2, 30):
			levels[row * 32 + col] = MapRelief.HIGH
	return ReliefField.make(levels, 32, 32)


func test_the_ghost_is_drawn_a_lift_above_the_ground_it_stands_on() -> void:
	_placement.begin(Rig.plant(_runner.snapshot))
	_placement.tile = AT
	_layer.refresh()
	var ground: Vector2i = _placement.centre_ground()
	var flat: Vector2 = IsoProjection.ground_to_px(ground.x, ground.y)
	assert_vector(_layer._centre()).is_equal(flat)
	_sort.set_relief(_plateau())
	assert_vector(_layer._centre()).is_equal(flat - Vector2(0.0, Relief.LIFT_PX))
	for cell: Vector2i in _layer.cells():  # Every cell of the footprint is on the plateau.
		assert_int(_layer._lift_of(cell.x * 1000 + 500, cell.y * 1000 + 500)).is_equal(
			Relief.LIFT_PX
		)
	_sort.set_relief(ReliefField.new())
	assert_vector(_layer._centre()).is_equal(flat)


func test_a_flat_map_draws_the_ghost_where_it_always_did() -> void:
	_placement.begin(Rig.plant(_runner.snapshot))
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(_sort.relief.flat()).is_true()
	var ground: Vector2i = _placement.centre_ground()
	assert_vector(_layer._centre()).is_equal(IsoProjection.ground_to_px(ground.x, ground.y))
	assert_int(_layer.last_marks).is_greater(0)


func test_the_wall_layer_gives_the_sorted_world_the_relief_of_a_relief_map_only() -> void:
	for relief: bool in [false, true]:
		var runner: MatchRunner = auto_free(MatchRunner.new())
		runner.scenario = ScenarioDef.new()
		runner.scenario.map = (load(SANDBOX) as MapDef).duplicate()
		runner.scenario.map.relief = relief
		runner.snapshot = _snapshot()
		var sort: WorldSort = auto_free(WorldSort.new())
		sort.runner = runner
		add_child(sort)
		var fog: FogLayer = auto_free(FogLayer.new())
		fog.runner = runner
		add_child(fog)
		fog.set_process(false)
		var walls: WallLayer = auto_free(WallLayer.new())
		walls.runner = runner
		walls.world_sort = sort
		walls.fog = fog
		walls.walls_enabled = true
		add_child(walls)
		fog._process(0.0)
		walls._process(0.0)
		assert_bool(sort.relief.flat()).is_equal(not relief)
		assert_int(sort.relief_version).is_equal(1)
		var on_top: Vector2i = Vector2i(6500, 6500)  # Inside plateau A.
		assert_int(sort.relief.lift_at(on_top.x, on_top.y)).is_equal(
			Relief.LIFT_PX if relief else 0
		)
		if relief:
			# A tap on a unit's lifted feet is the ground point it stands at (the round trip).
			var feet: Vector2 = IsoProjection.ground_to_px(on_top.x, on_top.y)
			feet.y -= Relief.LIFT_PX
			assert_vector(Vector2(walls.ground_at(feet))).is_equal_approx(
				Vector2(on_top), Vector2.ONE * 2.0
			)


## The sandbox as a snapshot: terrain, the derived height layer and a fog for player 1.
func _snapshot() -> MatchSnapshot:
	var map: MapDef = load(SANDBOX) as MapDef
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.match_serial = 1
	snap.map_cols = COLS
	snap.map_rows = ROWS
	var symbols: String = ""
	for def: TerrainDef in map.terrain.terrains:
		snap.terrain_ids.append(def.id)
		symbols += def.symbol
	snap.terrain.resize(COLS * ROWS)
	for row: int in ROWS:
		for col: int in COLS:
			snap.terrain[row * COLS + col] = symbols.find(map.rows[row][col])
	snap.height = MapRelief.derive(MapRelief.levels(map), COLS, ROWS)
	snap.fog.configure(COLS, ROWS, 1)
	for cell: int in COLS * ROWS:
		snap.fog.visible[cell] = 1
		snap.fog.explored[cell] = 1
	return snap
