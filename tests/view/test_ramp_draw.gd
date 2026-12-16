extends GdUnitTestSuite
## Ramps in the sorted world (ADR 0055 amendment R6, plan P686b): the piece tables of `RampKit`
## (every direction, span and cheek, every corner part, the arms, the fallbacks) and `WallLayer`'s
## ramp cells on the sandbox (one piece each, origins, fog states, one page, the fallback count).
## The corner art (P688c, P688d) is in the kit; the kit of `_make(true)` is the standard one plus
## FIXTURE corner pieces at the canvas sizes of R5 (flat colour), so the tests code against the keys
## only.

const FogRig: GDScript = preload("res://tests/view/support/fog_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const SANDBOX: String = "res://data/maps/walls_sandbox.tres"
const COLS: int = 32
const ROWS: int = 38
const N: int = MapRelief.DIR_N
const E: int = MapRelief.DIR_E
const S: int = MapRelief.DIR_S
const W: int = MapRelief.DIR_W
const STRAIGHT: int = MapRelief.SHAPE_STRAIGHT
const CORNER: int = MapRelief.SHAPE_CORNER
## The sandbox's ramp cells: A 3 x 2, B 2 x 3, C 8 x 2 and 2 x 2, D four corners of 12 each.
const RAMP_CELLS: int = 6 + 6 + 16 + 4 + 48
const CORNER_SQUARE_CELLS: int = 16
const BAND_ROWS_MAX: int = 640
const MAP_SIZE: int = 12
const WAYS: PackedStringArray = ["ne", "se", "sw", "nw"]  ## By `N`, `E`, `S`, `W`.
const JUT: int = 0  ## The plateau beside the high span only: today's ramps.
const RECESSED: int = 1  ## The plateau beside both spans, on both sides.
const BACK_ONLY: int = 2  ## The plateau on the min side only, over both spans.
## The fixture corner pieces are tiny, not R5's 128 x 104 and 128 x 136: the band (lit only, P742,
## on B9's skyline) already takes 300 rows with the 22 straight ramps and 368 with P689b's
## props, so the real corner sizes may not fit the 640 cap (the ADR note): P688c's budget has to
## settle it. Tiny ones fit the band's free room.
const FIXTURE_SIZE: Vector2i = Vector2i(16, 16)
const CORNER_KEYS: Array[String] = [
	"n_outer",
	"e_outer",
	"w_outer",
	"s_outer",
	"n_side_ne",
	"n_side_nw",
	"e_side_ne",
	"e_side_se",
	"w_side_nw",
	"w_side_sw",
	"s_side_se",
	"s_side_sw",
	"n_inner",
	"e_inner",
	"w_inner",
	"s_inner",
]

var _kit: TerrainKitDef
var _runner: MatchRunner
var _sort: WorldSort
var _fog: FogLayer
var _layer: WallLayer


func before_test() -> void:
	MenuRig.begin()
	_kit = _fixture_kit()


func after_test() -> void:
	MenuRig.end()


# --- The piece tables ---


## Cell (col, row) -> the key's mask, for the straight ramps in a 3 x 2 (N, S) or 2 x 3 (E, W) box
## at (4, 4). The spans and cheeks are derived by hand from P688's kit notes.
func _straight_tables() -> Dictionary[int, Dictionary]:
	return {
		N:
		{
			Vector2i(4, 4): "ne_high_cheek",
			Vector2i(5, 4): "ne_high_plain",
			Vector2i(6, 4): "ne_high_plain",
			Vector2i(4, 5): "ne_low_plain",
			Vector2i(5, 5): "ne_low_plain",
			Vector2i(6, 5): "ne_low_cheek",
		},
		E:
		{
			Vector2i(4, 4): "se_low_plain",
			Vector2i(4, 5): "se_low_plain",
			Vector2i(4, 6): "se_low_cheek",
			Vector2i(5, 4): "se_high_cheek",
			Vector2i(5, 5): "se_high_plain",
			Vector2i(5, 6): "se_high_plain",
		},
		S:
		{
			Vector2i(4, 4): "sw_low_plain",
			Vector2i(5, 4): "sw_low_plain",
			Vector2i(6, 4): "sw_low_cheek",
			Vector2i(4, 5): "sw_high_cheek",
			Vector2i(5, 5): "sw_high_plain",
			Vector2i(6, 5): "sw_high_plain",
		},
		W:
		{
			Vector2i(5, 4): "nw_low_plain",
			Vector2i(5, 5): "nw_low_plain",
			Vector2i(5, 6): "nw_low_cheek",
			Vector2i(4, 4): "nw_high_cheek",
			Vector2i(4, 5): "nw_high_plain",
			Vector2i(4, 6): "nw_high_plain",
		},
	}


func _ramp(x0: int, y0: int, w: int, h: int, dir: int, shape: int, depth: int) -> PackedInt32Array:
	return PackedInt32Array([x0, y0, w, h, dir, shape, depth])


func _wanted(ramps: PackedInt32Array, cell: Vector2i) -> String:
	return String(RampKit.wanted(ramps, 0, cell.x, cell.y)).trim_prefix("rock/ramp/")


func test_a_straight_ramp_takes_its_direction_span_and_cheek_in_all_four_directions() -> void:
	var tables: Dictionary[int, Dictionary] = _straight_tables()
	for dir: int in tables:
		var vertical: bool = dir == N or dir == S
		var ramps: PackedInt32Array = _ramp(
			4, 4, 3 if vertical else 2, 2 if vertical else 3, dir, STRAIGHT, 2
		)
		var table: Dictionary = tables[dir]
		for cell: Vector2i in table:
			assert_str(_wanted(ramps, cell)).is_equal(table[cell])
			assert_str(String(RampKit.piece(_kit, ramps, 0, cell.x, cell.y))).is_equal(
				"rock/ramp/" + String(table[cell])
			)
			assert_bool(RampKit.is_fallback(_kit, ramps, 0, cell.x, cell.y)).is_false()


func test_cheeks_stand_on_the_two_ends_only_at_any_width() -> void:
	for width: int in [2, 3, 5, 8]:
		var ramps: PackedInt32Array = _ramp(4, 4, width, 2, N, STRAIGHT, 2)
		var cheeks: Array[Vector2i] = []
		for row: int in [4, 5]:
			for col: int in range(4, 4 + width):
				var mask: String = _wanted(ramps, Vector2i(col, row))
				assert_bool(mask.begins_with("ne_%s_" % ("high" if row == 4 else "low"))).is_true()
				if mask.ends_with("_cheek"):
					cheeks.append(Vector2i(col, row))
		assert_array(cheeks).contains_exactly([Vector2i(4, 4), Vector2i(3 + width, 5)])


func test_a_one_cell_ramp_is_whole_and_one_towards_the_camera_is_edge_on_not_a_fallback() -> void:
	var north: PackedInt32Array = _ramp(4, 4, 3, 1, N, STRAIGHT, 1)
	assert_str(_wanted(north, Vector2i(4, 4))).is_equal("ne_whole_cheek")
	assert_str(_wanted(north, Vector2i(5, 4))).is_equal("ne_whole_plain")
	var east: PackedInt32Array = _ramp(4, 4, 1, 3, E, STRAIGHT, 1)
	assert_str(_wanted(east, Vector2i(4, 4))).is_equal("se_whole_cheek")
	assert_str(_wanted(east, Vector2i(4, 5))).is_equal("se_whole_plain")
	assert_str(String(RampKit.piece(_kit, east, 0, 4, 5))).is_equal("")  # No piece: edge on.
	assert_bool(RampKit.is_fallback(_kit, east, 0, 4, 5)).is_false()
	assert_bool(RampKit.is_fallback(_kit, east, 0, 4, 4)).is_false()


## A 12 x 12 height layer for the ramp box `ramps`: RAMP in the box, HIGH beside it as `mode` says.
func _heights(ramps: PackedInt32Array, mode: int) -> PackedByteArray:
	var height: PackedByteArray = PackedByteArray()
	height.resize(MAP_SIZE * MAP_SIZE)
	var x0: int = ramps[0]
	var y0: int = ramps[1]
	var w: int = ramps[2]
	var h: int = ramps[3]
	var dir: int = ramps[4]
	var vertical: bool = dir == N or dir == S
	var length: int = h if vertical else w
	for row: int in range(y0 - 1, y0 + h + 1):
		for col: int in range(x0 - 1, x0 + w + 1):
			var inside: bool = col >= x0 and col < x0 + w and row >= y0 and row < y0 + h
			var lateral: int = col if vertical else row
			var first: int = x0 if vertical else y0
			var last: int = first + (w if vertical else h) - 1
			if inside:
				height[row * MAP_SIZE + col] = MapRelief.RAMP
			elif lateral == first - 1 or lateral == last + 1:
				var k: int = _climbed(ramps, dir, col, row)
				var wanted: bool = k * 2 >= length if mode == JUT else true
				if mode == BACK_ONLY and lateral == last + 1:
					wanted = false
				if wanted and k >= 0 and k < length:
					height[row * MAP_SIZE + col] = MapRelief.HIGH
	return height


func _climbed(ramps: PackedInt32Array, dir: int, col: int, row: int) -> int:
	match dir:
		N:
			return ramps[1] + ramps[3] - 1 - row
		S:
			return row - ramps[1]
		E:
			return col - ramps[0]
	return ramps[0] + ramps[2] - 1 - col


func _key_with(ramps: PackedInt32Array, height: PackedByteArray, cell: Vector2i) -> String:
	var key: StringName = RampKit.wanted(ramps, 0, cell.x, cell.y, height, MAP_SIZE)
	return String(key).trim_prefix("rock/ramp/")


func test_a_ramp_cut_into_the_plateau_takes_the_back_wall_on_its_low_span_in_all_four_ways(
) -> void:
	for dir: int in [N, E, S, W]:
		var vertical: bool = dir == N or dir == S
		var ramps: PackedInt32Array = _ramp(
			4, 4, 3 if vertical else 2, 2 if vertical else 3, dir, STRAIGHT, 2
		)
		var length: int = 2
		var last: int = 4 + (ramps[2] if vertical else ramps[3]) - 1
		for mode: int in [JUT, RECESSED, BACK_ONLY]:
			var height: PackedByteArray = _heights(ramps, mode)
			for row: int in range(4, 4 + ramps[3]):
				for col: int in range(4, 4 + ramps[2]):
					var low: bool = _climbed(ramps, dir, col, row) * 2 < length
					var lateral: int = col if vertical else row
					var expected: String = "plain"
					if not low and lateral == 4:
						expected = "cheek"
					elif low and lateral == 4 and mode != JUT:
						expected = "back"
					elif low and lateral == last and mode != RECESSED:
						expected = "cheek"
					assert_str(_key_with(ramps, height, Vector2i(col, row))).is_equal(
						"%s_%s_%s" % [WAYS[dir], "low" if low else "high", expected]
					)


func test_a_one_wide_ramp_cut_in_on_the_back_side_only_takes_back_and_front_on_its_low_span(
) -> void:
	for dir: int in [N, E, S, W]:
		var vertical: bool = dir == N or dir == S
		var ramps: PackedInt32Array = _ramp(
			4, 4, 1 if vertical else 2, 2 if vertical else 1, dir, STRAIGHT, 2
		)
		var height: PackedByteArray = _heights(ramps, BACK_ONLY)
		var low: Vector2i = Vector2i(4, 4)
		for cell: Vector2i in [Vector2i(4, 4), Vector2i(4 + int(not vertical), 4 + int(vertical))]:
			if _climbed(ramps, dir, cell.x, cell.y) == 0:
				low = cell
		# `se` and `sw` have no front stub (P688d): their back wall alone is the piece.
		var kind: String = "back_front" if dir == N or dir == W else "back"
		assert_str(_key_with(ramps, height, low)).is_equal("%s_low_%s" % [WAYS[dir], kind])


func test_the_back_wall_comes_from_the_neighbour_heights_never_without_them() -> void:
	var ramps: PackedInt32Array = _ramp(4, 4, 3, 2, N, STRAIGHT, 2)
	# No heights: today's keys, a jutting ramp.
	assert_str(_wanted(ramps, Vector2i(4, 5))).is_equal("ne_low_plain")
	assert_str(_wanted(ramps, Vector2i(6, 5))).is_equal("ne_low_cheek")
	assert_str(_wanted(ramps, Vector2i(4, 4))).is_equal("ne_high_cheek")
	# Off the map or low ground on the min side: no back wall.
	var height: PackedByteArray = _heights(ramps, RECESSED)
	height[5 * MAP_SIZE + 3] = MapRelief.LOW
	assert_str(_key_with(ramps, height, Vector2i(4, 5))).is_equal("ne_low_plain")
	var edge: PackedInt32Array = _ramp(0, 4, 3, 2, N, STRAIGHT, 2)
	assert_str(_key_with(edge, _heights(edge, RECESSED), Vector2i(0, 5))).is_equal("ne_low_plain")


func test_a_corner_arm_cut_into_the_plateau_takes_the_back_wall_at_its_far_end() -> void:
	# The corner n box at (2, 2), 4 x 4, two deep: its ne arm is the two columns at the left (low row
	# 5), its nw arm the two rows at the top (low column 5). Plateau beside the far ends.
	var ramps: PackedInt32Array = _ramp(2, 2, 4, 4, MapRelief.CORNER_NW, CORNER, 2)
	var height: PackedByteArray = PackedByteArray()
	height.resize(MAP_SIZE * MAP_SIZE)
	for row: int in range(2, 6):
		for col: int in range(2, 6):
			height[row * MAP_SIZE + col] = MapRelief.RAMP
	for at: int in [1, 3]:
		height[(4 + int(at == 3)) * MAP_SIZE + 1] = MapRelief.HIGH
		height[1 * MAP_SIZE + 4 + int(at == 3)] = MapRelief.HIGH
	assert_str(_key_with(ramps, height, Vector2i(2, 5))).is_equal("ne_low_back")
	assert_str(_key_with(ramps, height, Vector2i(2, 4))).is_equal("ne_high_cheek")
	assert_str(_key_with(ramps, height, Vector2i(3, 5))).is_equal("ne_low_plain")
	assert_str(_key_with(ramps, height, Vector2i(5, 2))).is_equal("nw_low_back")
	assert_str(_key_with(ramps, height, Vector2i(4, 2))).is_equal("nw_high_cheek")
	# Without heights, today's keys.
	assert_str(_wanted(ramps, Vector2i(2, 5))).is_equal("ne_low_plain")
	assert_str(_wanted(ramps, Vector2i(5, 2))).is_equal("nw_low_plain")


## The three corners of the canonical 4 x 4 box at (2, 2), two deep, as the amendment's diagram has
## the n corner. Expected masks are derived by hand: the part of the square cell, the arm's straight
## key with its span by the row along the arm, a cheek only at the arm's far end.
func _corner_tables() -> Dictionary[int, Dictionary]:
	return {
		MapRelief.CORNER_NW:
		{
			Vector2i(5, 5): "n_outer",
			Vector2i(4, 4): "n_inner",
			Vector2i(4, 5): "n_side_ne",
			Vector2i(5, 4): "n_side_nw",
			Vector2i(2, 4): "ne_high_cheek",
			Vector2i(3, 4): "ne_high_plain",
			Vector2i(2, 5): "ne_low_plain",
			Vector2i(3, 5): "ne_low_plain",
			Vector2i(4, 2): "nw_high_cheek",
			Vector2i(4, 3): "nw_high_plain",
			Vector2i(5, 2): "nw_low_plain",
			Vector2i(5, 3): "nw_low_plain",
		},
		MapRelief.CORNER_NE:
		{
			Vector2i(2, 5): "e_outer",
			Vector2i(3, 4): "e_inner",
			Vector2i(3, 5): "e_side_ne",
			Vector2i(2, 4): "e_side_se",
			Vector2i(4, 4): "ne_high_plain",
			Vector2i(5, 4): "ne_high_plain",
			Vector2i(4, 5): "ne_low_plain",
			Vector2i(5, 5): "ne_low_cheek",
			Vector2i(2, 2): "se_low_plain",
			Vector2i(2, 3): "se_low_plain",
			Vector2i(3, 2): "se_high_cheek",
			Vector2i(3, 3): "se_high_plain",
		},
		MapRelief.CORNER_SE:
		{
			Vector2i(2, 2): "s_outer",
			Vector2i(3, 3): "s_inner",
			Vector2i(3, 2): "s_side_sw",
			Vector2i(2, 3): "s_side_se",
			Vector2i(4, 2): "sw_low_plain",
			Vector2i(5, 2): "sw_low_cheek",
			Vector2i(4, 3): "sw_high_plain",
			Vector2i(5, 3): "sw_high_plain",
			Vector2i(2, 4): "se_low_plain",
			Vector2i(2, 5): "se_low_cheek",
			Vector2i(3, 4): "se_high_plain",
			Vector2i(3, 5): "se_high_plain",
		},
		MapRelief.CORNER_SW:
		{
			Vector2i(5, 2): "w_outer",
			Vector2i(4, 3): "w_inner",
			Vector2i(4, 2): "w_side_sw",
			Vector2i(5, 3): "w_side_nw",
			Vector2i(2, 2): "sw_low_plain",
			Vector2i(3, 2): "sw_low_plain",
			Vector2i(2, 3): "sw_high_cheek",
			Vector2i(3, 3): "sw_high_plain",
			Vector2i(4, 4): "nw_high_plain",
			Vector2i(4, 5): "nw_high_plain",
			Vector2i(5, 4): "nw_low_plain",
			Vector2i(5, 5): "nw_low_cheek",
		},
	}


func test_a_corner_square_takes_its_corner_key_by_part_and_arm_cells_their_arms_straight_key(
) -> void:
	var tables: Dictionary[int, Dictionary] = _corner_tables()
	var seen: Dictionary[String, bool] = {}
	for corner: int in tables:
		var ramps: PackedInt32Array = _ramp(2, 2, 4, 4, corner, CORNER, 2)
		var table: Dictionary = tables[corner]
		assert_int(table.size()).is_equal(12)
		for cell: Vector2i in table:
			var mask: String = String(table[cell])
			var key: String = (
				"rock/ramp_corner/"
				if mask.contains("outer") or mask.contains("inner") or mask.contains("_side_")
				else "rock/ramp/"
			)
			assert_str(String(RampKit.wanted(ramps, 0, cell.x, cell.y))).is_equal(key + mask)
			assert_str(String(RampKit.piece(_kit, ramps, 0, cell.x, cell.y))).is_equal(key + mask)
			assert_bool(RampKit.is_fallback(_kit, ramps, 0, cell.x, cell.y)).is_false()
			seen[mask] = true
	for part: String in CORNER_KEYS:
		assert_bool(seen.has(part)).is_true()  # All 16 corner pieces are chosen somewhere.


func test_a_corner_of_depth_three_falls_back_to_the_arms_plain_piece_and_counts() -> void:
	var deep: PackedInt32Array = _ramp(2, 2, 5, 5, MapRelief.CORNER_SE, CORNER, 3)
	var count: int = 0
	for row: int in range(2, 7):
		for col: int in range(2, 7):
			if col >= 5 and row >= 5:
				continue  # The notch.
			var square: bool = col < 5 and row < 5
			var fallback: bool = RampKit.is_fallback(_kit, deep, 0, col, row)
			count += int(fallback)
			assert_bool(fallback).is_equal(square)
	assert_int(count).is_equal(9)  # One per square cell; the arms draw their own pieces.
	# The square's substitute is the N/S arm's plain piece of the cell's band.
	assert_str(String(RampKit.piece(_kit, deep, 0, 2, 2))).is_equal("rock/ramp/sw_low_plain")
	assert_str(String(RampKit.piece(_kit, deep, 0, 4, 4))).is_equal("rock/ramp/sw_high_plain")
	# A kit without the straight piece draws nothing for the cell and counts it.
	var bare: TerrainKitDef = _kit.duplicate()
	bare.pieces = {}
	assert_str(String(RampKit.piece(bare, deep, 0, 2, 2))).is_equal("")
	assert_bool(RampKit.is_fallback(bare, deep, 0, 2, 2)).is_true()


func test_the_band_keys_hold_the_straight_and_corner_pieces_the_kit_has() -> void:
	var keys: Array[StringName] = WallKit.relief_keys(_kit)
	var corners: int = 0
	var straights: int = 0
	for key: StringName in keys:
		corners += int(String(key).begins_with("rock/ramp_corner/"))
		straights += int(String(key).begins_with("rock/ramp/"))
	assert_int(corners).is_equal(16)
	# Re-pinned for B21 (the ramps' back wall pieces). Before: 22.
	assert_int(straights).is_equal(28)
	# The standard kit has all four corners, the back corner s too (P688d).
	var standard: Array[StringName] = WallKit.relief_keys(load(KIT) as TerrainKitDef)
	assert_array(standard).contains([&"rock/ramp_corner/n_outer", &"rock/ramp_corner/s_outer"])
	assert_array(standard).contains([&"rock/ramp_corner/s_inner"])


# --- The sandbox ---


func test_the_sandbox_is_valid_and_every_ramp_cell_draws_one_piece_with_no_fallback() -> void:
	assert_array(_map().validate()).is_empty()
	_make()
	var cells: int = 0
	for cell: int in COLS * ROWS:
		if _layer.drawn_at(cell) == WallLayer.DRAWN_RAMP:
			cells += 1
			assert_int(_layer.pieces_of(cell).size()).is_equal(1)
	assert_int(cells).is_equal(RAMP_CELLS)
	assert_int(_layer.ramp_fallbacks()).is_equal(0)
	assert_int(_layer.ramp_index().size()).is_equal(COLS * ROWS)


func test_a_ramp_piece_stands_at_its_ground_centre_at_its_own_size_on_the_one_page() -> void:
	_make()
	var checked: int = 0
	for cell: int in COLS * ROWS:
		if _layer.drawn_at(cell) != WallLayer.DRAWN_RAMP:
			continue
		var col: int = cell % COLS
		var row: int = cell / COLS
		var sprite: Dictionary = _layer.pieces_of(cell)[0]
		var key: StringName = _key_of(sprite)
		assert_str(String(key)).starts_with("rock/ramp")
		var size: Vector2i = _sort.atlas.wall_region(key).size
		var at: Vector2 = sprite["row"].position + sprite["position"]
		# No lift: the slope's rise is inside the piece.
		assert_that(at).is_equal(IsoProjection.cell_centre_px(col, row))
		assert_that(sprite["offset"]).is_equal(-Vector2(WallKit.origin(key, size)))
		# The slope is ground (row 246): it hangs from its diagonal's ground node, sunk under the
		# row, so a unit anywhere on the cell draws over it (`test_ramp_sort.gd`).
		assert_object(sprite["row"]).is_not_same(_layer.row_node(col + row))
		assert_float(sprite["row"].position.y).is_equal(
			(col + row + 1) * 16.0 - WallLayer.GROUND_SINK_PX
		)
		assert_object(sprite["texture"]).is_same(_sort.atlas.texture(IsoAtlas.PAGE_SORTED))
		checked += 1
	assert_int(checked).is_equal(RAMP_CELLS)
	# R5's corner canvases: outer and side 128 x 104, inner 128 x 136 (origin y = height - 32).
	assert_that(WallKit.origin(&"rock/ramp_corner/n_outer", Vector2i(128, 104))).is_equal(
		Vector2i(64, 72)
	)
	assert_that(WallKit.origin(&"rock/ramp_corner/n_inner", Vector2i(128, 136))).is_equal(
		Vector2i(64, 104)
	)


func test_the_band_and_the_sorted_page_still_fit_with_the_ramps_and_corners() -> void:
	_make()
	assert_int(_sort.atlas.wall_band_rows()).is_between(1, BAND_ROWS_MAX)
	assert_int(_sort.atlas.page_px(IsoAtlas.PAGE_SORTED).y).is_less_equal(IsoAtlas.PAGE_MAX_PX)
	# The cross-faction page.
	assert_int(_sort.atlas.wall_band_rows() + 2816).is_less_equal(PageBudget.ROWS)


## The standard kit has the back-corner (s) art since P688d: the sandbox's s corner draws its own
## four pieces, so the whole sandbox reaches 0 fallbacks.
func test_the_standard_kit_has_the_back_corner_art_so_the_sandbox_has_no_fallback() -> void:
	_make(false)
	assert_int(_layer.ramp_fallbacks()).is_equal(0)
	for cell: int in COLS * ROWS:
		if _layer.drawn_at(cell) == WallLayer.DRAWN_RAMP:
			assert_int(_layer.pieces_of(cell).size()).is_equal(1)  # Every cell still draws.


func test_a_crafted_corner_of_depth_three_counts_one_fallback_per_square_cell() -> void:
	# Plateau A's back corner: box (3, 3)-(7, 7), the notch (6, 6)-(7, 7) high, a 3 x 3 square.
	var map: MapDef = _map().duplicate()
	var heights: PackedStringArray = map.heights.duplicate()
	for row: int in range(3, 8):
		var text: String = heights[row]
		for col: int in range(3, 8):
			if col < 6 or row < 6:
				text = text.substr(0, col) + "r" + text.substr(col + 1)
		heights[row] = text
	map.heights = heights
	_make(true, true, map)
	assert_int(_layer.ramp_fallbacks()).is_equal(9)
	for row: int in range(3, 6):
		for col: int in range(3, 6):
			var cell: int = row * COLS + col
			assert_int(_layer.drawn_at(cell)).is_equal(WallLayer.DRAWN_RAMP)
			assert_int(_layer.pieces_of(cell).size()).is_equal(1)  # The arm's plain piece.


# --- Fog ---


func test_a_ramp_piece_has_the_three_fog_states_and_the_mask_stays_off_it() -> void:
	_make(true, false)  # Nothing seen: hidden.
	var ramp: int = 10 * COLS + 7  # Plateau A's 3-wide ramp, middle column.
	var corner: int = 34 * COLS + 26  # The n corner's inner cell.
	for cell: int in [ramp, corner]:
		assert_int(_layer.state_of(cell)).is_equal(WallLayer.State.HIDDEN)
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_bool(sprite["visible"]).is_false()
	var seen: Array[Vector2i] = [Vector2i(7, 10), Vector2i(26, 34)]
	FogRig.flip(_runner.snapshot, 1, seen, true)
	_runner.ticked.emit(_runner.snapshot.tick)
	for cell: int in [ramp, corner]:
		assert_int(_layer.state_of(cell)).is_equal(WallLayer.State.LIT)
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_that(sprite["region_rect"]).is_equal(
				Rect2(_sort.atlas.wall_region(_key_of(sprite)))
			)
			assert_that(sprite["colour"]).is_equal(Color.WHITE)
	FogRig.flip(_runner.snapshot, 1, seen, false)
	_runner.ticked.emit(_runner.snapshot.tick)
	for cell: int in [ramp, corner]:
		assert_int(_layer.state_of(cell)).is_equal(WallLayer.State.DIM)
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_that(sprite["region_rect"]).is_equal(
				Rect2(_sort.atlas.wall_region(_key_of(sprite)))
			)
			assert_that(sprite["colour"]).is_equal(
				IsoAtlas.state_colour(true, _sort.wall_shade, _fog.fog_rgb)
			)
	assert_int(_layer.cover_byte(ramp)).is_equal(0)  # Ramps are not in the raised mask (A7).


func test_the_ramp_index_is_held_once_and_a_frame_with_no_change_rebuilds_nothing() -> void:
	_make()
	var index: PackedInt32Array = _layer.ramp_index()
	var sprites: int = _layer.piece_count()
	var writes: int = _layer.write_count()
	_runner.snapshot.map_version += 1
	_layer._process(0.0)
	assert_int(_layer.piece_count()).is_equal(sprites)
	assert_int(_layer.write_count()).is_equal(writes)
	assert_array(_layer.ramp_index()).is_equal(index)
	assert_int(Relief.ramp_at(_layer._ramps, 7, 10, index, COLS)).is_greater_equal(0)


# --- Helpers ---


func _map() -> MapDef:
	return load(SANDBOX) as MapDef


## The standard kit plus the 16 corner keys, each pointing at an existing PNG (the images are
## replaced by `_pieces`): fixture pieces until P688c's art lands.
func _fixture_kit() -> TerrainKitDef:
	var kit: TerrainKitDef = (load(KIT) as TerrainKitDef).duplicate()
	kit.pieces = kit.pieces.duplicate()
	kit.masks = kit.masks.duplicate()
	kit.masks[RampKit.CORNER] = PackedStringArray(CORNER_KEYS)
	for mask: String in CORNER_KEYS:
		var key: StringName = TerrainKitDef.key(RampKit.TERRAIN, RampKit.CORNER, StringName(mask))
		kit.pieces[key] = "rock_wall_ramp_low_ne_plain.png"
	return kit


## `load_pieces` of the fixture kit, with each corner piece a flat image of R5's canvas.
func _pieces(_look: StringName) -> Dictionary[StringName, Image]:
	var layer: WallLayer = auto_free(WallLayer.new())
	layer.kit = _kit
	var pieces: Dictionary[StringName, Image] = layer.load_pieces(&"")
	for mask: String in CORNER_KEYS:
		var image: Image = Image.create(FIXTURE_SIZE.x, FIXTURE_SIZE.y, false, Image.FORMAT_RGBA8)
		image.fill(Color8(120, 100, 80, 255))
		pieces[TerrainKitDef.key(RampKit.TERRAIN, RampKit.CORNER, StringName(mask))] = image
	return pieces


func _snapshot(seen: bool, map: MapDef) -> MatchSnapshot:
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
	if seen:
		for cell: int in COLS * ROWS:
			snap.fog.visible[cell] = 1
			snap.fog.explored[cell] = 1
	return snap


## The wall layer on the sandbox (or `map`): with the fixture corner pieces, or the standard kit.
func _make(corners: bool = true, seen: bool = true, map: MapDef = null) -> void:
	var source: MapDef = map if map != null else _map()
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = ScenarioDef.new()
	_runner.scenario.map = source.duplicate()
	_runner.scenario.map.relief = true
	_runner.snapshot = _snapshot(seen, source)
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
	if corners:
		_layer.kit = _kit
		_layer.loader = _pieces
	add_child(_layer)
	_fog._process(0.0)
	_layer._process(0.0)


## The kit key of the piece a sprite shows, found from its region on the band.
func _key_of(sprite: Dictionary) -> StringName:
	var keys: Array[StringName] = WallKit.all_keys(_kit) + WallKit.relief_keys(_kit)
	for key: StringName in keys:
		if Rect2(_sort.atlas.wall_region(key)) == sprite["region_rect"]:
			return key
	return &""
