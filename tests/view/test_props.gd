extends GdUnitTestSuite
## Props in the view (plan P689b, ADR 0055 sections 7, 9 and 10): trees on woods cells and houses
## as sorted props of the relief band (lifted on high ground, the A6 fog states, out of the raised
## mask), bridge decks and piers in the ground layer (`PropKit` picks them by axis, one variant per
## whole bridge), the band's cap of 640 rows and the page fit at scale 1.0. The kit is the standard
## one (P689a's real pieces); the maps are crafted here.

const FogRig: GDScript = preload("res://tests/view/support/fog_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const TERRAIN: String = "res://data/terrain/standard.tres"
const SHADE: int = 140
## The relief band tallest first, without and with the props (P689a's kit, P686b's ramps), on the
## band's skyline (B9), lit only (P742); P656h's blend variants are in it (a plateau draws them).
## Re-pinned for B21 (the ramps' back wall pieces). Before: 364, 440 and 3196.
const RELIEF_ROWS: int = 428
## Row 254: the crests' taller head and shadow pieces (468 before).
const BAND_ROWS: int = 486
const PAGE_ROWS: int = 3242  ## CROSS_PAGE_ROWS + BAND_ROWS at scale 1.0 (3224 before row 254).
const CROSS_PAGE_ROWS: int = 2756  ## `test_iso_atlas_budget.gd`'s TODAY_CROSS.
const PAGE_ROWS_MAX: int = PageBudget.ROWS
## Woods (`^`) and houses (`H`) on low ground and on a plateau (rows 4 to 7, columns 1 to 6).
const PROP_ROWS: PackedStringArray = [
	"^^^^......",
	"^^^^...H..",
	"^^^^...H..",
	"..........",
	".^^^^^^...",
	".^^^^^^...",
	".^^^^^^...",
	".^^H^^^...",
]
const PROP_HEIGHTS: PackedStringArray = [
	"0000000000",
	"0000000000",
	"0000000000",
	"0000000000",
	"0111111000",
	"0111111000",
	"0111111000",
	"0111111000",
]
## A river three wide (columns 3 to 5) crossed by a 3 x 3 bridge along the columns.
const BRIDGE_ROWS: PackedStringArray = [
	"...~~~...",
	"...~~~...",
	"...===...",
	"...===...",
	"...===...",
	"...~~~...",
	"..H~~~...",
]

var _kit: TerrainKitDef
var _runner: MatchRunner
var _sort: WorldSort
var _fog: FogLayer
var _layer: WallLayer


func before_test() -> void:
	MenuRig.begin()
	_kit = load(KIT) as TerrainKitDef


func after_test() -> void:
	MenuRig.end()


# --- Piece choice ---


func test_a_woods_cell_has_one_to_three_hashed_trees_within_the_spread_back_to_front() -> void:
	var counts: Dictionary[int, bool] = {}
	var variants: Dictionary[int, bool] = {}
	for row: int in 30:
		for col: int in 30:
			var trees: Array[Vector3i] = PropKit.trees(_kit, col, row, [])
			assert_int(trees.size()).is_between(1, PropKit.TREES_MAX)
			assert_array(PropKit.trees(_kit, col, row, [])).is_equal(trees)  # Same every time.
			counts[trees.size()] = true
			var last: int = -(1 << 30)
			for tree: Vector3i in trees:
				variants[tree.x] = true
				assert_int(absi(tree.y)).is_less_equal(PropKit.TREE_SPREAD)
				assert_int(absi(tree.z)).is_less_equal(PropKit.TREE_SPREAD)
				assert_int(tree.y + tree.z).is_greater_equal(last)  # Back to front on screen.
				last = tree.y + tree.z
	assert_int(counts.size()).is_equal(3)
	assert_int(variants.size()).is_equal(_kit.variants_of(&"scrub", &"tree").size())


func test_an_edge_trees_spill_only_toward_the_open_neighbour() -> void:
	var se: Vector2i = TerrainKit.EDGE_STEPS[1]
	var past: int = 0
	for row: int in 30:
		for col: int in 30:
			for tree: Vector3i in PropKit.trees(_kit, col, row, [se]):
				assert_int(absi(tree.z)).is_less_equal(PropKit.TREE_SPREAD)
				assert_int(tree.y).is_between(
					-PropKit.TREE_SPREAD, PropKit.TREE_SPREAD + PropKit.TREE_SPILL
				)
				past += int(tree.y > PropKit.TREE_SPREAD)
	assert_int(past).is_greater(0)  # The wood's edge is uneven.


func test_a_house_cell_takes_one_hashed_ruin_and_every_ruin_is_used() -> void:
	var seen: Dictionary[StringName, bool] = {}
	for at: int in 64:
		var key: StringName = PropKit.house_key(_kit, at % 8, at / 8)
		assert_bool(_kit.pieces.has(key)).is_true()
		assert_that(PropKit.house_key(_kit, at % 8, at / 8)).is_equal(key)
		seen[key] = true
	assert_int(seen.size()).is_equal(4)


func test_a_bridge_takes_its_axis_rails_on_its_sides_and_piers_over_water() -> void:
	var map: Array = _bytes(BRIDGE_ROWS)
	var pieces: Dictionary[int, Array] = PropKit.bridge_pieces(_kit, map[0], 9, map[1], map[2])
	assert_int(pieces.size()).is_equal(9)
	var suffix: String = "_1" if String(pieces[2 * 9 + 3][0]).ends_with("_1") else ""
	# The run goes along the columns (nw_se): the ne side is row 2, the sw side row 4.
	for col: int in [3, 4, 5]:
		assert_that(pieces[2 * 9 + col]).is_equal(
			[_deck("nw_se_rail_ne" + suffix), _pier("nw_se_ne" + suffix)]
		)
		assert_that(pieces[3 * 9 + col]).is_equal([_deck("nw_se_plain" + suffix), &""])
		assert_that(pieces[4 * 9 + col]).is_equal(
			[_deck("nw_se_rail_sw" + suffix), _pier("nw_se_sw" + suffix)]
		)
	# The same bridge turned (the transpose) runs along the rows: ne_sw, rails nw and se.
	var turned: Array = _bytes(_transpose(BRIDGE_ROWS))
	var along: Dictionary[int, Array] = PropKit.bridge_pieces(
		_kit, turned[0], 7, turned[1], turned[2]
	)
	for cell: int in along:
		assert_str(String(along[cell][0])).starts_with("bridge/deck/ne_sw_")
	assert_str(String(along[3 * 7 + 2][0])).contains("rail_nw")
	assert_str(String(along[3 * 7 + 4][0])).contains("rail_se")


func test_one_variant_per_whole_bridge_and_both_variants_on_some_bridges() -> void:
	var suffixes: Dictionary[bool, bool] = {}
	for shift: int in 24:
		var rows: PackedStringArray = PackedStringArray()
		for line: String in BRIDGE_ROWS:
			rows.append(".".repeat(shift) + line)
		var map: Array = _bytes(rows)
		var cols: int = rows[0].length()
		var pieces: Dictionary[int, Array] = PropKit.bridge_pieces(
			_kit, map[0], cols, map[1], map[2]
		)
		var stone: bool = String(pieces[pieces.keys()[0]][0]).ends_with("_1")
		for cell: int in pieces:
			for key: StringName in pieces[cell]:
				if key != &"":
					assert_bool(String(key).ends_with("_1")).is_equal(stone)
		suffixes[stone] = true
	assert_int(suffixes.size()).is_equal(2)


# --- The sorted props ---


func test_props_stand_on_their_cells_lifted_on_high_ground_and_count_by_hash() -> void:
	_make(true)
	var snap: MatchSnapshot = _runner.snapshot
	var expected: int = 0
	for cell: int in snap.terrain.size():
		var at: Vector2i = Vector2i(cell % 10, cell / 10)
		var id: StringName = snap.terrain_ids[snap.terrain[cell]]
		var low: bool = snap.height[cell] == MapRelief.LOW
		var lift: float = 0.0 if low else 32.0
		var centre: Vector2 = IsoProjection.cell_centre_px(at.x, at.y) - Vector2(0.0, lift)
		var sprites: Array[Dictionary] = _layer.pieces_of(cell)
		if id == &"house":
			expected += 1
			var house: Dictionary = sprites[-1]
			assert_that(_key_of(house)).is_equal(PropKit.house_key(_kit, at.x, at.y))
			assert_that(house["row"].position + house["position"]).is_equal(centre)
			assert_that(house["offset"]).is_equal(-Vector2(88.0, 120.0))
		elif id == &"scrub":
			var trees: Array[Vector3i] = PropKit.trees(_kit, at.x, at.y, _open(snap, at))
			expected += trees.size()
			var tail: Array[Dictionary] = sprites.slice(sprites.size() - trees.size())
			for at_tree: int in trees.size():
				var tree: Vector3i = trees[at_tree]
				var sprite: Dictionary = tail[at_tree]
				assert_that(_key_of(sprite)).is_equal(StringName("scrub/tree/%d" % tree.x))
				assert_vector(sprite["row"].position + sprite["position"]).is_equal_approx(
					centre + IsoProjection.ground_to_px(tree.y, tree.z), Vector2(0.01, 0.01)
				)
				assert_that(sprite["offset"]).is_equal(-Vector2(80.0, 88.0))
			if low:
				assert_int(_layer.drawn_at(cell)).is_equal(WallLayer.DRAWN_PROP)
				assert_int(sprites.size()).is_equal(trees.size())
	assert_int(_layer.prop_count()).is_equal(expected)


func test_props_take_the_three_fog_states_and_stay_out_of_the_raised_mask() -> void:
	_make(false)  # Nothing seen.
	var low: int = 1 * 10 + 1  # (1, 1), low woods.
	var house: int = 1 * 10 + 7  # (7, 1), a low house.
	var high: int = 5 * 10 + 3  # (3, 5), woods on the plateau.
	for cell: int in [low, house, high]:
		assert_int(_layer.state_of(cell)).is_equal(WallLayer.State.HIDDEN)
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_bool(sprite["visible"]).is_false()
	var cells: Array[Vector2i] = [Vector2i(1, 1), Vector2i(7, 1), Vector2i(3, 5)]
	FogRig.flip(_runner.snapshot, 1, cells, true)
	_runner.ticked.emit(_runner.snapshot.tick)
	for cell: int in [low, house, high]:
		assert_int(_layer.state_of(cell)).is_equal(WallLayer.State.LIT)
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_bool(sprite["visible"]).is_true()
			assert_that(sprite["region_rect"]).is_equal(
				Rect2(_sort.atlas.wall_region(_key_of(sprite)))
			)
			assert_that(sprite["colour"]).is_equal(_tinted(cell, sprite, Color.WHITE))
	assert_int(_layer.cover_byte(low)).is_equal(0)  # A7: a prop hides no unit.
	assert_int(_layer.cover_byte(house)).is_equal(0)
	assert_int(_layer.cover_byte(high)).is_equal(255)  # The plateau's own cell.
	var before: int = _layer.write_count()
	FogRig.flip(_runner.snapshot, 1, cells, false)  # Seen once: dim.
	_runner.ticked.emit(_runner.snapshot.tick)
	var written: int = 0
	for cell: int in [low, house, high]:
		assert_int(_layer.state_of(cell)).is_equal(WallLayer.State.DIM)
		written += _layer.pieces_of(cell).size()
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_that(sprite["region_rect"]).is_equal(
				Rect2(_sort.atlas.wall_region(_key_of(sprite)))
			)
			var dim: Color = IsoAtlas.state_colour(true, _sort.wall_shade, _fog.fog_rgb)
			assert_that(sprite["colour"]).is_equal(_tinted(cell, sprite, dim))
	assert_int(_layer.write_count() - before).is_equal(written)  # One write per sprite.


## P893c: the perf arena's switch holds back the props alone (NO_PROPS: a fog change does not bring
## them back) or every piece (NONE: the row nodes hide), and ALL shows them as the fog says again.
func test_the_perf_show_holds_back_the_props_or_every_piece_and_gives_them_back() -> void:
	_make(true)
	var low: int = 1 * 10 + 1  # (1, 1), low woods.
	var house: int = 1 * 10 + 7  # (7, 1), a low house.
	var high: int = 5 * 10 + 3  # (3, 5), woods on the plateau.
	_layer.perf_show = WallLayer.PerfShow.NO_PROPS
	var props: int = 0
	var relief_shown: int = 0
	for cell: int in 10 * PROP_ROWS.size():  # Every piece of the map: props back, the rest drawn.
		for sprite: Dictionary in _layer.pieces_of(cell):
			var prop: bool = _is_prop(sprite["key"])
			assert_bool(sprite["visible"]).override_failure_message(str(sprite["key"])).is_equal(
				not prop
			)
			props += int(prop)
			relief_shown += int(not prop)
	assert_int(props).is_greater(0)
	assert_int(relief_shown).is_greater(0)  # The plateau and its cliffs still draw.
	var cells: Array[Vector2i] = [Vector2i(1, 1), Vector2i(7, 1), Vector2i(3, 5)]
	FogRig.flip(_runner.snapshot, 1, cells, false)  # Dim: a state write, props stay back.
	_runner.ticked.emit(_runner.snapshot.tick)
	for cell: int in [low, house, high]:
		for sprite: Dictionary in _layer.pieces_of(cell):
			if _is_prop(sprite["key"]):
				assert_bool(sprite["visible"]).is_false()
	_layer.perf_show = WallLayer.PerfShow.NONE
	assert_bool(_layer._rows.is_empty()).is_false()
	for node: Node2D in _layer._rows.values() + _layer._grounds.values():
		assert_bool(node.visible).is_false()
	_layer.perf_show = WallLayer.PerfShow.ALL
	for node: Node2D in _layer._rows.values() + _layer._grounds.values():
		assert_bool(node.visible).is_true()
	for cell: int in [low, house, high]:
		assert_int(_layer.state_of(cell)).is_equal(WallLayer.State.DIM)
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_bool(sprite["visible"]).is_true()
			var dim: Color = IsoAtlas.state_colour(true, _sort.wall_shade, _fog.fog_rgb)
			assert_that(sprite["colour"]).is_equal(_tinted(cell, sprite, dim))


## `colour` times the high ground's tint when `sprite` of `cell` is the high surface (row 254): the
## plateau's woods ground is, its trees are not.
func _tinted(cell: int, sprite: Dictionary, colour: Color) -> Color:
	if not WallLayer.is_high_surface(_layer.drawn_at(cell), sprite["key"]):
		return colour
	var tint: Color = ReliefLook.load_default().high_tint
	return Color(colour.r * tint.r, colour.g * tint.g, colour.b * tint.b, colour.a)


func _is_prop(key: StringName) -> bool:
	return String(key).begins_with("scrub/") or String(key).begins_with("house/")


func test_props_add_no_raised_neighbour_so_no_face_turns_toward_a_wood() -> void:
	_make(true)
	# (1, 3) is low ground in front of the low woods: nothing is drawn there and no prop is solid.
	assert_int(_layer.drawn_at(3 * 10 + 1)).is_equal(0)
	for cell: int in 40:
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_str(String(_key_of(sprite))).not_contains("wall_")


func test_the_band_holds_every_prop_within_640_rows_and_the_page_fits_at_full_scale() -> void:
	var pieces: Dictionary[StringName, Image] = (
		(auto_free(WallLayer.new()) as WallLayer).load_pieces(&"")
	)
	for key: StringName in PropKit.sorted_keys(_kit):
		assert_bool(pieces.has(key)).override_failure_message(key).is_true()
	assert_int(PropKit.sorted_keys(_kit).size()).is_equal(10)
	var relief: Dictionary[StringName, Image] = pieces.duplicate()
	for key: StringName in PropKit.sorted_keys(_kit):
		relief.erase(key)
	assert_int(IsoAtlas.band_rows(IsoAtlas.wall_band(relief))).is_equal(RELIEF_ROWS)
	var rows: int = IsoAtlas.band_rows(IsoAtlas.wall_band(pieces))
	assert_int(IsoAtlas.WALL_BAND_ROWS_MAX).is_equal(640)
	assert_int(rows).is_equal(BAND_ROWS)
	assert_int(rows).is_less_equal(IsoAtlas.WALL_BAND_ROWS_MAX)
	assert_int(CROSS_PAGE_ROWS + rows).is_equal(PAGE_ROWS)
	assert_int(PAGE_ROWS).is_less_equal(PAGE_ROWS_MAX)
	assert_int(CROSS_PAGE_ROWS + IsoAtlas.WALL_BAND_ROWS_MAX).is_less_equal(PAGE_ROWS_MAX)
	_make(true)
	assert_float(_sort.atlas.bake_scale()).is_equal(1.0)
	assert_int(_sort.atlas.wall_band_rows()).is_equal(BAND_ROWS)
	assert_int(_sort.atlas.page_px().y).is_less_equal(PAGE_ROWS_MAX)


# --- The ground layer ---


func test_a_bridge_draws_water_under_its_deck_and_pier_and_a_house_grass() -> void:
	var ground: GroundLayer = _ground(BRIDGE_ROWS)
	var map: Array = _bytes(BRIDGE_ROWS)
	var pieces: Dictionary[int, Array] = PropKit.bridge_pieces(_kit, map[0], 9, map[1], map[2])
	for cell: int in pieces:
		var at: Vector2i = Vector2i(cell % 9, cell / 9)
		assert_that(_key(ground, ground.deck_layer(), at)).is_equal(pieces[cell][0])
		assert_that(_key(ground, ground.pier_layer(), at)).is_equal(pieces[cell][1])
		assert_that(_key(ground, ground.base_layer(), at)).is_equal(
			TerrainKit.base_key(_kit, &"water", at.x, at.y)
		)
	var house: Vector2i = Vector2i(2, 6)
	assert_that(_key(ground, ground.base_layer(), house)).is_equal(
		TerrainKit.base_key(_kit, &"grass", house.x, house.y)
	)
	assert_bool(ground.covers_map()).is_true()
	# Water beside the deck flows under it: no shore toward the bridge.
	assert_that(_key(ground, ground.edge_layer(), Vector2i(4, 1))).is_equal(&"")


func test_bridges_keep_the_write_bound_each_piece_once_then_only_a_touched_bridge() -> void:
	var ground: GroundLayer = _ground(BRIDGE_ROWS)
	var cells: int = BRIDGE_ROWS.size() * 9
	assert_int(ground.write_count()).is_equal(cells)
	assert_int(ground.bridge_write_count()).is_equal(9 + 6)  # Nine decks, six piers.
	var world: World = ground.runner.world
	world.set_terrain(0, 1)  # (0, 0) grass to sand, far from the bridge.
	ground.runner.run_ticks(1)
	ground._process(0.0)
	assert_int(ground.write_count()).is_equal(cells + 1)
	assert_int(ground.bridge_write_count()).is_equal(15)
	world.set_terrain(3 * 9 + 2, 4)  # (2, 3), the bridge's nw end, to water: its row loses land.
	ground.runner.run_ticks(1)
	ground._process(0.0)
	assert_int(ground.write_count()).is_equal(cells + 2)
	assert_int(ground.bridge_write_count() - 15).is_between(0, 18)


# --- Helpers ---


## The wall layer on a crafted relief map of woods and houses with the real kit's pieces.
func _make(seen: bool) -> void:
	_runner = auto_free(MatchRunner.new())
	var map: MapDef = MapDef.new()
	map.rows = PROP_ROWS
	map.heights = PROP_HEIGHTS
	map.terrain = load(TERRAIN)
	map.relief = true
	_runner.scenario = ScenarioDef.new()
	_runner.scenario.map = map
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.match_serial = 1
	snap.map_cols = 10
	snap.map_rows = PROP_ROWS.size()
	var bytes: Array = _bytes(PROP_ROWS)
	snap.terrain = bytes[0]
	snap.terrain_ids = bytes[3]
	snap.height = MapRelief.derive(MapRelief.levels(map), snap.map_cols, snap.map_rows)
	snap.fog.configure(snap.map_cols, snap.map_rows, 1)
	if seen:
		for cell: int in snap.terrain.size():
			snap.fog.visible[cell] = 1
			snap.fog.explored[cell] = 1
	_runner.snapshot = snap
	_sort = auto_free(WorldSort.new())
	_sort.runner = _runner
	add_child(_sort)
	_fog = auto_free(FogLayer.new())
	_fog.runner = _runner
	add_child(_fog)
	_fog.set_process(false)
	_layer = auto_free(WallLayer.new())
	_layer.runner = _runner
	_layer.world_sort = _sort
	_layer.fog = _fog
	_layer.walls_enabled = true
	add_child(_layer)
	_fog._process(0.0)
	_layer._process(0.0)


func _ground(rows: PackedStringArray) -> GroundLayer:
	var map: MapDef = MapDef.new()
	map.rows = rows
	map.terrain = load(TERRAIN)
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = map
	scenario.rules = load("res://data/rules.tres")
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = scenario
	runner.start()
	var ground: GroundLayer = auto_free(GroundLayer.new())
	ground.runner = runner
	ground.kit = _kit
	add_child(ground)
	return ground


## [terrain bytes, the bridge index, the water index, the ids] of `rows` on the standard set.
func _bytes(rows: PackedStringArray) -> Array:
	var terrain_set: TerrainSetDef = load(TERRAIN) as TerrainSetDef
	var symbols: String = ""
	var ids: Array[StringName] = []
	for def: TerrainDef in terrain_set.terrains:
		symbols += def.symbol
		ids.append(def.id)
	var bytes: PackedByteArray = PackedByteArray()
	for line: String in rows:
		for at: int in line.length():
			bytes.append(symbols.find(line[at]))
	return [bytes, ids.find(&"bridge"), ids.find(&"water"), ids]


func _transpose(rows: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for col: int in rows[0].length():
		var line: String = ""
		for row: String in rows:
			line += row[col]
		out.append(line)
	return out


func _open(snap: MatchSnapshot, at: Vector2i) -> Array[Vector2i]:
	var open: Array[Vector2i] = []
	for step: Vector2i in TerrainKit.EDGE_STEPS:
		var next: Vector2i = at + step
		if next.x < 0 or next.x >= snap.map_cols or next.y < 0 or next.y >= snap.map_rows:
			continue
		if snap.terrain_ids[snap.terrain[next.y * snap.map_cols + next.x]] != &"scrub":
			open.append(step)
	return open


func _deck(mask: String) -> StringName:
	return StringName("bridge/deck/" + mask)


func _pier(mask: String) -> StringName:
	return StringName("bridge/pier/" + mask)


## The kit key of the piece a sprite shows, from its region on the band.
func _key_of(sprite: Dictionary) -> StringName:
	for key: StringName in _kit.pieces:
		if Rect2(_sort.atlas.wall_region(key)) == sprite["region_rect"]:
			return key
	return &""


## The kit key of the tile on `at` of `layer`, `&""` for none.
func _key(ground: GroundLayer, layer: TileMapLayer, at: Vector2i) -> StringName:
	var coords: Vector2i = layer.get_cell_atlas_coords(at)
	if coords == Vector2i(-1, -1):
		return &""
	for key: StringName in _kit.pieces:
		if ground.atlas().kit_coords(key) == coords:
			return key
	return &""
