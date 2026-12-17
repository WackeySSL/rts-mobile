extends Node
## The render test of plan row P741 (ADR 0027 amendment P740): the relief pieces drawn as
## `RenderingServer` canvas items (`WallPieces`) against the `Sprite2D` nodes they replace, on a
## real renderer. CI only, through scripts/ci/run-render-tests.sh, under xvfb-run with the
## Compatibility renderer.
##
## Run: xvfb-run -a godot --path . --rendering-driver opengl3 \
##        --rendering-method gl_compatibility res://tests/render/render_wall_pieces.tscn
## A scene, not `-s`: `WallLayer` names `MatchRunner`, which needs the autoloads.
## The walls sandbox (`data/maps/walls_sandbox.tres`: plateaus, cliffs, ramps, woods, rock) with
## the standard kit's pieces, every cell seen; a third of the drawn cells dim and a seventh hidden,
## so both regions of the band and the hidden path are drawn. For each camera spot, the frame of
## the canvas items must equal the frame of `Sprite2D`s made today's way (a child per piece of a
## node at the row's place, in the pieces' draw order, `centered` off, the piece's offset, scale
## and region): at most 1/255 a channel, alpha included. Prints one `render_wall_pieces:` line per
## case and a last line `render_wall_pieces: OK <n> cases` or `FAIL`.
##
## No GdUnitTestSuite: gdUnit4 drops a script with no suite base, as render_team_recolour.gd.

const SANDBOX: String = "res://data/maps/walls_sandbox.tres"
const COLS: int = 32
const ROWS: int = 38
const SIZE: Vector2i = Vector2i(1280, 720)
## Camera spots in world px: plateau A, plateau B, plateaus C and D, the woods.
const SPOTS: Array[Vector2] = [
	Vector2(-64.0, 260.0), Vector2(704.0, 480.0), Vector2(-448.0, 950.0), Vector2(-32.0, 1080.0)
]
const MAX_DIFF: int = 1

var _cases: int = 0
var _failed: int = 0


func _ready() -> void:
	var root: Window = get_window()
	root.size = SIZE
	await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		_fail("no renderer: the display server is headless (run under xvfb-run)")
		_finish()
		return
	print(
		(
			"render_wall_pieces: renderer %s, %s"
			% [
				RenderingServer.get_current_rendering_driver_name(),
				RenderingServer.get_video_adapter_name()
			]
		)
	)
	var map: MapDef = load(SANDBOX) as MapDef
	var runner: MatchRunner = MatchRunner.new()
	runner.scenario = ScenarioDef.new()
	runner.scenario.map = map.duplicate()
	runner.scenario.map.relief = true
	runner.snapshot = _snapshot(map)
	root.add_child(runner)
	var sort: WorldSort = WorldSort.new()
	sort.runner = runner
	root.add_child(sort)
	var fog: FogLayer = FogLayer.new()
	fog.runner = runner
	root.add_child(fog)
	fog.set_process(false)
	fog.visible = false
	var layer: WallLayer = WallLayer.new()
	layer.runner = runner
	layer.world_sort = sort
	layer.fog = fog
	layer.walls_enabled = true
	root.add_child(layer)
	fog._process(0.0)
	layer._process(0.0)
	layer.set_process(false)
	var cells: int = COLS * ROWS
	var drawn: int = 0
	for cell: int in cells:
		if layer.drawn_at(cell) == 0:
			continue
		drawn += 1
		if drawn % 7 == 0:
			layer._set_state(cell, WallLayer.State.HIDDEN)
		elif drawn % 3 == 0:
			layer._set_state(cell, WallLayer.State.DIM)
	print("render_wall_pieces: %d pieces in %d rows" % [layer.piece_count(), layer.row_count()])
	var camera: Camera2D = Camera2D.new()
	root.add_child(camera)
	camera.make_current()
	var items: Array[Image] = []
	for spot: Vector2 in SPOTS:
		items.append(await _frame(camera, spot))
	for row: Node2D in _rows(layer, cells):
		row.visible = false  # The canvas items go with their row.
	var empty: Array[Image] = []
	for spot: Vector2 in SPOTS:
		empty.append(await _frame(camera, spot))
	var reference: Array[Node2D] = _sprites(layer, sort, cells)
	for index: int in SPOTS.size():
		var sprites: Image = await _frame(camera, SPOTS[index])
		_compare("spot %d %s" % [index, SPOTS[index]], items[index], sprites, empty[index])
	for node: Node2D in reference:
		node.free()
	layer.free()
	_finish()


## Today's nodes: per row, a node at its place (and its z and filter) holding a `Sprite2D` per
## piece in draw order.
func _sprites(layer: WallLayer, sort: WorldSort, cells: int) -> Array[Node2D]:
	var by_row: Dictionary = {}
	for cell: int in cells:
		for piece: Dictionary in layer.pieces_of(cell):
			var list: Array = by_row.get_or_add(piece["row"], [])
			list.append(piece)
	var made: Array[Node2D] = []
	for row: Node2D in by_row:
		var node: Node2D = Node2D.new()
		node.position = row.position
		# The crest shadows' group (row 254) lies at its own z with nearest filtering: mirror it.
		node.z_index = row.z_index
		node.z_as_relative = row.z_as_relative
		node.texture_filter = row.texture_filter
		sort.add_child(node)
		made.append(node)
		var pieces: Array = by_row[row]
		pieces.sort_custom(
			func(a: Dictionary, b: Dictionary) -> bool: return a["draw_index"] < b["draw_index"]
		)
		for piece: Dictionary in pieces:
			var sprite: Sprite2D = Sprite2D.new()
			sprite.texture = piece["texture"]
			sprite.region_enabled = true
			sprite.region_rect = piece["region_rect"]
			sprite.modulate = piece["colour"]  # What a Sprite2D did for the dim state (P742).
			sprite.centered = false
			sprite.scale = piece["scale"]
			sprite.offset = piece["offset"]
			sprite.position = piece["position"]
			sprite.visible = piece["visible"]
			node.add_child(sprite)
	return made


func _rows(layer: WallLayer, cells: int) -> Array[Node2D]:
	var rows: Array[Node2D] = []
	for cell: int in cells:
		for piece: Dictionary in layer.pieces_of(cell):
			if not rows.has(piece["row"]):
				rows.append(piece["row"])
	return rows


func _frame(camera: Camera2D, spot: Vector2) -> Image:
	var root: Window = get_window()
	camera.position = spot
	for i: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _snapshot(map: MapDef) -> MatchSnapshot:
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


## `items` against `sprites`; `empty` is the frame with no wall, so a spot that shows none fails.
func _compare(label: String, items: Image, sprites: Image, empty: Image) -> void:
	_cases += 1
	if items.get_size() != sprites.get_size():
		_fail("%s: sizes %s and %s" % [label, items.get_size(), sprites.get_size()])
		return
	items.convert(Image.FORMAT_RGBA8)
	sprites.convert(Image.FORMAT_RGBA8)
	empty.convert(Image.FORMAT_RGBA8)
	var none: PackedByteArray = empty.get_data()
	var a: PackedByteArray = items.get_data()
	var b: PackedByteArray = sprites.get_data()
	var worst: int = 0
	var off: int = 0
	var painted: int = 0
	for i: int in a.size():
		var diff: int = absi(a[i] - b[i])
		worst = maxi(worst, diff)
		off += 1 if diff > MAX_DIFF else 0
	for i: int in range(0, a.size(), 4):
		var wall: bool = a[i] != none[i] or a[i + 1] != none[i + 1] or a[i + 2] != none[i + 2]
		painted += 1 if wall else 0
	if painted == 0:
		_fail("%s: nothing drawn (the camera missed the walls)" % label)
		return
	if worst > MAX_DIFF:
		_fail("%s: %d channels differ, worst %d/255" % [label, off, worst])
		return
	print("render_wall_pieces: ok %s (%d px of wall, worst %d/255)" % [label, painted, worst])


func _fail(text: String) -> void:
	_failed += 1
	print("render_wall_pieces: FAIL " + text)


func _finish() -> void:
	if _failed == 0 and _cases > 0:
		print("render_wall_pieces: OK %d cases" % _cases)
		get_tree().quit(0)
	else:
		print("render_wall_pieces: FAIL")
		get_tree().quit(1)
