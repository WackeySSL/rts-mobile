extends GdUnitTestSuite
## The bridge between the generator's 37 exact edge patterns (`MapOutline`, ADR 0055 amendment
## P694c) and the kit's shore pieces (`TerrainKit.edge_key`): each of the 37 neighbourhoods gets
## exactly its own piece (or none, for the base), each of the other 219 gets a substitute, and the
## class of every water cell of 20 generated maps agrees with the key the kit picks for it.
##
## P656g adds the rock and coloured half.
## Not covered yet: rock edges and shores coloured by the neighbouring land terrain (P656g's keys)
## have no `TerrainKit` rule on this base, so the coloured-key half of the coverage test lands with
## whichever of P656g and P696 is later (plan, "How the edge pieces cover every generated outline").

const KIT: String = "res://assets/art/terrain/kit.tres"
const WATER: StringName = &"water"
const LAND: StringName = &"grass"
const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]


## The neighbours of a water cell with neighbourhood `n`: land where its bit is set.
func _around(n: int, from: int, count: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for i: int in count:
		out.append(LAND if n & (1 << (from + i)) != 0 else WATER)
	return out


func _key(kit: TerrainKitDef, n: int) -> StringName:
	return TerrainKit.edge_key(kit, WATER, _around(n, 0, 4), _around(n, 4, 4))


## Whether the cell is a ramp frame cell or a 4-neighbour of one (exempt from the outline rules).
func _beside_a_frame(result: MapGen.Result, cell: int) -> bool:
	var size: int = result.cols
	if result.kept[cell] == 1:
		return true
	for step: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var x: int = cell % size + step.x
		var y: int = cell / size + step.y
		if x >= 0 and y >= 0 and x < size and y < size and result.kept[y * size + x] == 1:
			return true
	return false


func test_each_of_the_37_patterns_gets_its_own_shore_piece_and_the_other_219_a_substitute() -> void:
	var kit: TerrainKitDef = load(KIT)
	var exact: int = 0
	var substituted: int = 0
	for n: int in 256:
		var name: StringName = MapOutline.exact_key(n)
		var key: StringName = _key(kit, n)
		if name == &"base":
			assert_that(key).is_equal(&"")
			exact += 1
		elif name != &"":
			assert_that(key).is_equal(StringName("water/shore/" + name))
			exact += 1
		else:
			# No exact piece: the kit substitutes one that exists, never the empty key.
			assert_str(key).is_not_empty()
			assert_bool(kit.pieces.has(key)).is_true()
			substituted += 1
	assert_int(exact).is_equal(37)
	assert_int(substituted).is_equal(219)


func test_the_edge_class_of_every_generated_water_cell_agrees_with_the_kit() -> void:
	var kit: TerrainKitDef = load(KIT)
	var terrain: TerrainSetDef = load("res://data/terrain/standard.tres")
	var rules: RulesDef = load("res://data/rules.tres")
	var maps: int = 0
	var cells: int = 0
	for n: int in 20:
		var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % TYPES[n % 3])
		var size: int = 48
		var map_seed: int = 400 + n * 17
		var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
		var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
		var result: MapGen.Result = MapGen.generate(spec, preset, rng, terrain, rules)
		if result.fallback:
			continue
		maps += 1
		for cell: int in size * size:
			if result.water[cell] == 0 or _beside_a_frame(result, cell):
				continue
			var bits: int = MapOutline.around(result.water, size, cell % size, cell / size)
			var name: StringName = MapOutline.edge_class(
				result.water, size, cell % size, cell / size
			)
			var key: StringName = _key(kit, bits)
			if name == &"":
				# Only a counted miss may leave a cell outside the 37 (a look defect).
				assert_int(result.outline_misses).is_greater(0)
				assert_str(key).is_not_empty()
			elif name == &"base":
				assert_that(key).is_equal(&"")
			else:
				assert_that(key).is_equal(StringName("water/shore/" + name))
			cells += 1
	assert_int(maps).is_greater_equal(15)
	assert_int(cells).is_greater(200)
