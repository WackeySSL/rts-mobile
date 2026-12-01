extends GdUnitTestSuite
## Edge pieces by neighbour (plan row P656g, ADR 0053 section 7; Michael, 2026-11-29): a shore
## takes the look of the land it meets and rock gets its own ragged edge with rounded outer corners,
## both keyed `<own>/<kind>/<neighbour>_<mask>` with the plain mask as the fallback. A rock edge
## leaves most of its cell rock, so blocked ground still reads as blocked. The standard ground page
## stays within 512 rows.

const KIT: String = "res://assets/art/terrain/kit.tres"
const TERRAIN: String = "res://data/terrain/standard.tres"
const NEIGHBOURS: Array[String] = ["grass", "sand", "scrub"]
const MASKS: Array[String] = [
	"side_ne",
	"side_se",
	"side_sw",
	"side_nw",
	"outer_n",
	"outer_e",
	"outer_s",
	"outer_w",
	"inner_n",
	"inner_e",
	"inner_s",
	"inner_w",
]
const PAGE_ROWS_MAX: int = 512
## Measured: 408 with P656g's 72 pieces, 476 with P656h's 36 side variants.
const PAGE_ROWS: int = 476
## A rock edge piece covers at most this share of its diamond (blocked must read blocked).
const ROCK_EDGE_COVER_MAX: float = 0.35  ## So at least 65 % stays rock; the worst is 29 %.

var _kit: TerrainKitDef


func before_test() -> void:
	_kit = load(KIT) as TerrainKitDef


func test_the_kit_has_a_shore_and_a_rock_edge_per_neighbour_and_mask() -> void:
	for neighbour: String in NEIGHBOURS:
		for mask: String in MASKS:
			var name: StringName = StringName("%s_%s" % [neighbour, mask])
			(
				assert_bool(_kit.has_piece(&"water", &"shore", name))
				. override_failure_message(name)
				. is_true()
			)
			(
				assert_bool(_kit.has_piece(&"rock", &"edge", name))
				. override_failure_message(name)
				. is_true()
			)
	assert_bool(_kit.kinds[&"rock"].has("edge")).is_true()


func test_the_edge_key_names_the_neighbour_it_meets_and_falls_back_to_the_plain_mask() -> void:
	var grass: StringName = &"grass"
	var sand: StringName = &"sand"
	var none: Array[StringName] = [&"water", &"water", &"water", &"water"]
	# Water with sand on its ne edge: the sand shore of side_ne.
	var edges: Array[StringName] = [sand, &"water", &"water", &"water"]
	assert_that(TerrainKit.edge_key(_kit, &"water", edges, none)).is_equal(
		&"water/shore/sand_side_ne"
	)
	# Rock with grass on ne and nw: the rounded outer corner n toward grass.
	var rock_edges: Array[StringName] = [grass, &"rock", &"rock", grass]
	var rock_diagonals: Array[StringName] = [grass, &"rock", &"rock", &"rock"]
	assert_that(TerrainKit.edge_key(_kit, &"rock", rock_edges, rock_diagonals)).is_equal(
		&"rock/edge/grass_outer_n"
	)
	# Rock with only the diagonal e being sand: the inner corner e.
	var flat: Array[StringName] = [&"rock", &"rock", &"rock", &"rock"]
	var one: Array[StringName] = [&"rock", sand, &"rock", &"rock"]
	assert_that(TerrainKit.edge_key(_kit, &"rock", flat, one)).is_equal(&"rock/edge/sand_inner_e")
	# A neighbour with no piece of its own (ore): water takes its plain shore, rock no edge.
	var ore: Array[StringName] = [&"ore", &"water", &"water", &"water"]
	assert_that(TerrainKit.edge_key(_kit, &"water", ore, none)).is_equal(&"water/shore/side_ne")
	var rock_ore: Array[StringName] = [&"ore", &"rock", &"rock", &"rock"]
	assert_that(TerrainKit.edge_key(_kit, &"rock", rock_ore, flat)).is_equal(&"")
	# Rock surrounded by rock: no edge.
	assert_that(TerrainKit.edge_key(_kit, &"rock", flat, flat)).is_equal(&"")


func test_a_rock_edge_leaves_most_of_its_cell_rock() -> void:
	for neighbour: String in NEIGHBOURS:
		for mask: String in MASKS:
			var key: StringName = StringName("rock/edge/%s_%s" % [neighbour, mask])
			var cover: float = _cover(_image(key))
			assert_float(cover).override_failure_message("%s %f" % [key, cover]).is_between(
				0.005, ROCK_EDGE_COVER_MAX
			)


func test_a_shore_takes_the_tone_of_the_land_it_meets() -> void:
	# The bank band of a sand shore is lighter than that of a grass shore, both side_ne.
	var sand: float = _bank_value(_image(&"water/shore/sand_side_ne"))
	var grass: float = _bank_value(_image(&"water/shore/grass_side_ne"))
	assert_float(sand).is_greater(grass + 0.08)


func test_the_standard_ground_page_stays_within_512_rows() -> void:
	var ids: Array[StringName] = []
	for def: TerrainDef in (load(TERRAIN) as TerrainSetDef).terrains:
		ids.append(def.id)
	var art: GroundAtlas = GroundAtlas.build(ids, &"", GroundAtlas.LOOK_ROOT, _kit)
	assert_int(art.kit_image().get_height()).is_equal(PAGE_ROWS)
	assert_int(PAGE_ROWS).is_less_equal(PAGE_ROWS_MAX)
	for neighbour: String in NEIGHBOURS:
		for mask: String in MASKS:
			for key: String in ["rock/edge/", "water/shore/"]:
				var full: StringName = StringName("%s%s_%s" % [key, neighbour, mask])
				assert_that(art.kit_coords(full)).override_failure_message(full).is_not_equal(
					Vector2i(-1, -1)
				)


func _image(key: StringName) -> Image:
	return (load(_kit.dir.path_join(_kit.pieces[key])) as Texture2D).get_image()


## The share of the diamond's texels the piece covers (alpha over half).
func _cover(image: Image) -> float:
	var inside: int = 0
	var covered: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var dx: float = absf(x + 0.5 - 64.0) / 64.0
			var dy: float = absf(y + 0.5 - 32.0) / 32.0
			if dx + dy <= 1.0:
				inside += 1
				covered += int(image.get_pixel(x, y).a > 0.5)
	return float(covered) / float(inside)


## The mean value (HSV) of the opaque texels that are not water blue: the bank band.
func _bank_value(image: Image) -> float:
	var total: float = 0.0
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.9 and c.b <= c.r:
				total += c.v
				count += 1
	return total / maxf(1.0, float(count))
