extends GdUnitTestSuite
## The rock outcrops of a map look (plan row P656c2b round 4, `RockScatter`, `RockLayer`): placed
## by the static map cells alone, mirror images in both halves, never on or within 0.2 tile of
## ground a unit may cross, spread across the rock with groups and gaps instead of one a cell, small
## ones on one-cell rock lines (round 4b), and drawn only for a kit with outcrop pieces (Curlew
## Crags).

const Rig: GDScript = preload("res://tests/view/support/ground_rig.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const CRAGS_KIT: String = "res://assets/art/terrain/looks/crags/kit.tres"
const MAPS: Array[String] = ["curlew_crags", "kestrel_flats", "heron_fords"]
const VARIANTS: int = 5  ## Large outcrops.
const SMALL: int = 2  ## Small ones, where a large one does not fit (round 4b).
## A rock line one cell wide has a rock in each cell or in a neighbour along it (one every 3 cells).
const THIN_NEAR: int = 1
## Measured on Curlew Crags: its outcrops, and the bounds the test holds them to.
const CRAGS_MIN: int = 60
const CRAGS_MAX: int = 900
## A spot this far (milli-tiles) or more from its cell's centre on an axis is "toward a border".
const OFF_CENTRE: int = 300
const OFF_CENTRE_SHARE_MIN: float = 0.25  ## Of the outcrops: not one in the middle of each cell.


func after_test() -> void:
	CommandQueue.clear()


## The map's terrain indexes, its size, symmetry and the index of rock.
func _grid(map_name: String) -> Dictionary:
	var map: MapDef = load("res://data/maps/%s.tres" % map_name) as MapDef
	var symbols: String = ""
	var rock: int = -1
	for def: TerrainDef in map.terrain.terrains:
		if def.id == &"rock":
			rock = symbols.length()
		symbols += def.symbol
	var terrain: PackedByteArray = PackedByteArray()
	for line: String in map.rows:
		for ch: String in line:
			terrain.append(maxi(symbols.find(ch), 0))
	return {
		"terrain": terrain,
		"cols": map.rows[0].length(),
		"rows": map.rows.size(),
		"rock": rock,
		"symmetry": map.symmetry,
	}


func _places(g: Dictionary) -> Array[Vector3i]:
	return RockScatter.places(g.terrain, g.cols, g.rows, g.rock, g.symmetry, VARIANTS, SMALL)


func test_the_outcrops_of_one_half_are_the_mirror_images_of_the_other() -> void:
	for map_name: String in MAPS:
		var g: Dictionary = _grid(map_name)
		var places: Array[Vector3i] = _places(g)
		var seen: Dictionary[Vector3i, int] = {}
		for place: Vector3i in places:
			seen[place] = seen.get(place, 0) + 1
		for place: Vector3i in places:
			var image: Vector3i = (
				Vector3i(place.y, place.x, place.z)
				if g.symmetry == MapRelief.SYM_TRANSPOSE
				else Vector3i(g.cols * 1000 - 1 - place.x, g.rows * 1000 - 1 - place.y, place.z)
			)
			(
				assert_bool(seen.has(image))
				. override_failure_message("%s: %s has no image %s" % [map_name, place, image])
				. is_true()
			)
	# A grid whose halves differ: an outcrop is kept only with its image, so they stay symmetric.
	var g: Dictionary = _grid("curlew_crags")
	var bent: PackedByteArray = g.terrain.duplicate()
	for cell: int in bent.size() / 2:
		if bent[cell] == g.rock and cell % 7 == 0:
			bent[cell] = 0
	var cols: int = g.cols
	var places: Array[Vector3i] = RockScatter.places(
		bent, cols, g.rows, g.rock, g.symmetry, VARIANTS, SMALL
	)
	var keys: Dictionary[Vector3i, bool] = {}
	for place: Vector3i in places:
		keys[place] = true
	for place: Vector3i in places:
		(
			assert_bool(
				keys.has(Vector3i(cols * 1000 - 1 - place.x, g.rows * 1000 - 1 - place.y, place.z))
			)
			. is_true()
		)


func test_no_outcrop_lies_on_or_within_its_clearance_of_ground_a_unit_may_cross() -> void:
	for map_name: String in MAPS:
		var g: Dictionary = _grid(map_name)
		for place: Vector3i in _places(g):
			var reach: int = (
				(RockScatter.REACH if place.z < VARIANTS else RockScatter.SMALL_REACH)
				+ RockScatter.CLEAR
			)
			for dy: int in [-reach, 0, reach]:
				for dx: int in [-reach, 0, reach]:
					var col: int = floori(float(place.x + dx) / 1000.0)
					var row: int = floori(float(place.y + dy) / 1000.0)
					var inside: bool = col >= 0 and row >= 0 and col < g.cols and row < g.rows
					(
						assert_bool(inside and g.terrain[row * g.cols + col] == g.rock)
						. override_failure_message(
							"%s: %s near (%d, %d)" % [map_name, place, col, row]
						)
						. is_true()
					)


func test_the_rocks_spread_with_groups_and_gaps_not_one_a_cell() -> void:
	var g: Dictionary = _grid("curlew_crags")
	var places: Array[Vector3i] = _places(g)
	print("curlew_crags outcrops: %d" % places.size())
	assert_int(places.size()).is_between(CRAGS_MIN, CRAGS_MAX)
	assert_array(_places(g)).is_equal(places)  # The same map, the same rocks.
	var per_cell: Dictionary[int, int] = {}
	var off_centre: int = 0
	var variants: Dictionary[int, bool] = {}
	for place: Vector3i in places:
		var cell: int = (place.y / 1000) * g.cols + place.x / 1000
		per_cell[cell] = per_cell.get(cell, 0) + 1
		var dx: int = absi(place.x % 1000 - 500)
		var dy: int = absi(place.y % 1000 - 500)
		off_centre += int(maxi(dx, dy) >= OFF_CENTRE)
		variants[place.z] = true
	# Groups: some cells hold two; gaps: some cells that could hold one hold none.
	assert_bool(per_cell.values().has(2)).is_true()
	var open_rock: int = 0
	for cell: int in g.terrain.size():
		if g.terrain[cell] == g.rock and _all_rock_around(g, cell) and not per_cell.has(cell):
			open_rock += 1
	assert_int(open_rock).is_greater(0)
	assert_float(float(off_centre) / places.size()).is_greater(OFF_CENTRE_SHARE_MIN)
	assert_int(variants.size()).is_equal(VARIANTS + SMALL)


func test_only_a_kit_with_outcrop_pieces_draws_them_and_they_are_on_its_page() -> void:
	var crags: TerrainKitDef = load(CRAGS_KIT) as TerrainKitDef
	assert_int(crags.masks[RockScatter.OUTCROP].size()).is_equal(VARIANTS)
	assert_int(crags.masks[RockScatter.OUTCROP_SMALL].size()).is_equal(SMALL)
	# Kestrel Flats draws the standard kit, which has rock but no outcrop pieces: none.
	for map_name: String in ["curlew_crags", "kestrel_flats"]:
		var scenario: ScenarioDef = ScenarioDef.new()
		scenario.map = load("res://data/maps/%s.tres" % map_name)
		scenario.rules = load(Rig.RULES)
		var runner: MatchRunner = auto_free(Rig.runner(scenario))
		var ground: GroundLayer = auto_free(GroundLayer.new())
		ground.runner = runner
		ground.kit = load(KIT) as TerrainKitDef
		add_child(ground)
		await await_idle_frame()
		var count: int = ground.rock_layer().count()
		if map_name == "curlew_crags":
			assert_int(count).is_equal(_places(_grid(map_name)).size())
			for kind: StringName in [RockScatter.OUTCROP, RockScatter.OUTCROP_SMALL]:
				for mask: String in crags.masks[kind]:
					var key: StringName = TerrainKitDef.key(&"rock", kind, mask)
					assert_that(ground.atlas().kit_coords(key)).is_not_equal(Vector2i(-1, -1))
		else:
			assert_int(_places(_grid(map_name)).size()).is_greater(0)  # It has open rock.
			assert_int(count).is_equal(0)
		remove_child(ground)


## Round 4b (Michael, 2026-11-30): a rock line one cell wide gets small rocks, at least one every
## 3 cells; a small rock stands only where a large one would not fit.
func test_a_one_cell_rock_line_has_a_rock_every_few_cells_and_small_ones_only_where_needed(
) -> void:
	var g: Dictionary = _grid("curlew_crags")
	var places: Array[Vector3i] = _places(g)
	var holding: Dictionary[int, bool] = {}
	var small: int = 0
	for place: Vector3i in places:
		holding[(place.y / 1000) * g.cols + place.x / 1000] = true
		if place.z >= VARIANTS:
			small += 1
			var room: bool = _fits(g, place.x, place.y, RockScatter.REACH)
			assert_bool(room).override_failure_message("small at %s" % place).is_false()
	assert_int(small).is_greater(0)
	var thin: int = 0
	for cell: int in g.terrain.size():
		if g.terrain[cell] != g.rock or not _thin(g, cell % g.cols, cell / g.cols):
			continue
		thin += 1
		var col: int = cell % g.cols
		var row: int = cell / g.cols
		var near: bool = false
		for step: Vector2i in [
			Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)
		]:
			var c: int = col + step.x * THIN_NEAR
			var r: int = row + step.y * THIN_NEAR
			if c >= 0 and r >= 0 and c < g.cols and r < g.rows:
				near = near or holding.has(r * g.cols + c)
		(
			assert_bool(near)
			. override_failure_message("thin rock (%d, %d) has no rock" % [col, row])
			. is_true()
		)
	print("curlew_crags thin rock cells: %d, small rocks: %d" % [thin, small])
	assert_int(thin).is_greater(0)


func _thin(g: Dictionary, col: int, row: int) -> bool:
	return (
		not _rock_at(g, col - 1, row) and not _rock_at(g, col + 1, row)
		or not _rock_at(g, col, row - 1) and not _rock_at(g, col, row + 1)
	)


func _rock_at(g: Dictionary, col: int, row: int) -> bool:
	return (
		col >= 0
		and row >= 0
		and col < g.cols
		and row < g.rows
		and g.terrain[row * g.cols + col] == g.rock
	)


## Whether an outcrop of `reach` at (x, y), with the clearance, lies on rock alone.
func _fits(g: Dictionary, x: int, y: int, reach: int) -> bool:
	var r: int = reach + RockScatter.CLEAR
	for row: int in range(floori(float(y - r) / 1000.0), floori(float(y + r) / 1000.0) + 1):
		for col: int in range(floori(float(x - r) / 1000.0), floori(float(x + r) / 1000.0) + 1):
			if not _rock_at(g, col, row):
				return false
	return true


func _all_rock_around(g: Dictionary, cell: int) -> bool:
	var col: int = cell % g.cols
	var row: int = cell / g.cols
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var c: int = col + dx
			var r: int = row + dy
			if c < 0 or r < 0 or c >= g.cols or r >= g.rows:
				return false
			if g.terrain[r * g.cols + c] != g.rock:
				return false
	return true
