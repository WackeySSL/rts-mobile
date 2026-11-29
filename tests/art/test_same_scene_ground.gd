extends GdUnitTestSuite
## The same-scene sheet on the kit ground (ADR 0053 section 8, plan row P656e): the composer lays
## the kit's base pieces where the SVG diamonds were, the ground bands of `same_scene_ground.tres`
## hold over every shipped map and the kit, and a crafted over-saturated or keyed tile fails them.

var _bands: SameSceneBands = SameScene.load_bands()
var _ground: SameSceneGroundBands = SameSceneGround.load_bands()


func test_the_ground_bands_hold() -> void:
	assert_array(SameSceneGround.audit(_bands, _ground)).is_empty()
	assert_int(_ground.maps.size()).is_greater_equal(5)
	for terrain: String in _bands.terrains:
		assert_bool(_ground.terrains.has(terrain)).override_failure_message(terrain).is_true()


## The patch under a sprite is the kit's pieces as the ground layer chooses them, at scale 0.5 of
## the 128 x 64 texels times the zoom, not the SVG diamond.
func test_the_patch_is_drawn_from_the_kit() -> void:
	var kit: TerrainKitDef = SameSceneGround.kit()
	for terrain: String in _bands.terrains:
		var patch: Image = SameScene._patch(terrain, 1.0)
		var tile: Image = SameSceneGround.tile(StringName(terrain), 0, 0, 1.0)
		assert_vector(Vector2(tile.get_size())).is_equal(Vector2(64, 32))
		assert_vector(Vector2(patch.get_size())).is_equal(Vector2(192, 96))
		# Cell (0, 0) sits at the top of the patch: its diamond's centre is the tile's centre.
		var at: Vector2i = Vector2i(64, 0) + tile.get_size() / 2
		var want: Color = tile.get_pixelv(tile.get_size() / 2)
		(
			assert_bool(patch.get_pixelv(at).is_equal_approx(want))
			. override_failure_message(terrain)
			. is_true()
		)
		assert_str(String(TerrainKit.base_key(kit, StringName(terrain), 0, 0))).starts_with(
			terrain + "/base/"
		)
	assert_object(SameSceneGround.tile(&"lava", 0, 0, 1.0)).is_null()
	assert_vector(Vector2(SameScene._patch("grass", 2.0).get_size())).is_equal(Vector2(384, 192))


func test_an_over_saturated_ground_tile_fails_the_scene_bands() -> void:
	var tile: Image = Image.create_empty(64, 32, false, Image.FORMAT_RGBA8)
	tile.fill(Color("#2EC24A"))  # A garish green: saturated, outside both route hues.
	var text: String = "\n".join(SameSceneGround.scene_problems("crafted", _land(tile), _ground))
	assert_str(text).contains("crafted sat")
	assert_str(text).not_contains("triad")
	tile.fill(Color("#E8681F"))  # Ironward's orange: eats an orange panel.
	assert_str("\n".join(SameSceneGround.scene_problems("crafted", _land(tile), _ground))).contains(
		"crafted triad"
	)


func test_a_busy_ground_tile_fails_the_density_ceiling() -> void:
	var tile: Image = Image.create_empty(64, 32, false, Image.FORMAT_RGBA8)
	for y: int in 32:
		for x: int in 64:
			tile.set_pixel(x, y, Color(0.3, 0.3, 0.3) if (x + y) % 2 == 0 else Color(0.5, 0.5, 0.5))
	assert_str("\n".join(SameSceneGround.scene_problems("crafted", _land(tile), _ground))).contains(
		"crafted density"
	)


func test_a_keyed_ground_pixel_is_counted() -> void:
	var tile: Image = Image.create_empty(64, 32, false, Image.FORMAT_RGBA8)
	tile.fill(Color(0.4, 0.38, 0.3))
	assert_int(SameSceneGround.stats(tile, _bands)[&"key"]).is_equal(0)
	tile.set_pixel(10, 10, Color(ArtPalette.SENTINEL[1]))
	assert_int(SameSceneGround.stats(tile, _bands)[&"key"]).is_equal(1)


## Why water is left out of the triad share: the kit's water lies wholly in the blue route band, so
## Heron Fords' scene misses 5 % with it counted. Its units are judged by readability on water.
func test_water_is_outside_the_triad_share_and_inside_the_readability_band() -> void:
	assert_array(Array(_ground.triad_skip)).is_equal(["water"])
	assert_bool(_ground.terrains.has("water")).is_true()
	var counted: SameSceneGroundBands = _ground.duplicate() as SameSceneGroundBands
	counted.triad_skip = PackedStringArray()
	var heron: MapDef = load("res://data/maps/heron_fords.tres") as MapDef
	var text: String = "\n".join(
		SameSceneGround.scene_problems(
			"heron", SameSceneGround.scene_stats(heron, _bands, counted), counted
		)
	)
	assert_str(text).contains("heron triad")


## A sprite on a ground of its own tone reads worse than on today's kit.
func test_a_sprite_on_its_own_tone_loses_spread() -> void:
	var sprite: SameScene.Sprite = SameScene.sprite(&"heavy_tank", _bands, 1.0)
	var on_kit: float = SameSceneGround.spread_on(sprite, "grass")
	assert_float(on_kit).is_greater_equal(_bands.spread_min)
	var flat: SameScene.Sprite = SameScene.sprite(&"heavy_tank", _bands, 1.0)
	var box: Rect2i = flat.body.get_used_rect()
	for y: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			if flat.body.get_pixel(x, y).a > 0.5:
				flat.body.set_pixel(x, y, Color(0.35, 0.35, 0.3))
	assert_float(SameSceneGround.spread_on(flat, "grass")).is_less(_bands.spread_min)


func _land(tile: Image) -> Dictionary:
	var m: Dictionary = SameSceneGround.stats(tile, _bands)
	m[&"land"] = m[&"area"]
	return m
