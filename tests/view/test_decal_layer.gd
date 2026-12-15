extends GdUnitTestSuite
## The decal layer (plan P115, ADR 0023 section 2): z 1, under the unit shadows, the rings and the
## fog, holding the building shadows (children of `Shadows`) and the craters (of `Craters`, after
## them, so a later shadow never splits the craters' batch), doing nothing in a frame. A crater is
## a variant of the baked crater sheet (P766), picked by its id, its ground circle scaled to the
## radius it is given and its pit on its point, and none is made without a texture. Some cases use
## a stand-in texture; the layer's own is the sheet.

var _layer: DecalLayer


func before_test() -> void:
	_layer = auto_free(DecalLayer.new())
	add_child(_layer)


func test_the_layer_is_at_z_1_absolute_with_the_shadows_before_the_craters() -> void:
	assert_int(_layer.z_index).is_equal(DecalLayer.Z_DECALS)
	assert_int(DecalLayer.Z_DECALS).is_equal(1)
	assert_bool(_layer.z_as_relative).is_false()
	(
		assert_array(_layer.get_children().map(func(n: Node) -> StringName: return n.name))
		. is_equal([&"Shadows", &"Craters", &"Scorches", &"BombCraters"])
	)  # P753's two rings after.
	assert_bool(_layer.is_processing()).is_false()  # No work in a frame.
	assert_int(WorldSort.Z_SHADOW).is_greater(DecalLayer.Z_DECALS)  # Under the unit shadows.
	assert_int(WorldSort.Z_RING).is_greater(DecalLayer.Z_DECALS)


func test_shadows_come_and_go_by_the_calls_and_stay_before_the_craters() -> void:
	_layer.crater_texture = _stand_in()
	var first: Sprite2D = Sprite2D.new()
	_layer.add_shadow(first)
	assert_bool(_layer.add_crater(Vector2(10, 20), 1500)).is_true()
	var second: Sprite2D = Sprite2D.new()
	_layer.add_shadow(second)  # Added after the crater, drawn before it.
	assert_int(_layer.shadow_count()).is_equal(2)
	assert_int(_layer.crater_count()).is_equal(1)
	var order: Array[Node] = _layer.find_children("*", "Sprite2D", true, false)
	assert_array(order).is_equal([first, second, order[2]])
	assert_str(order[2].name).is_equal("Crater")
	_layer.remove_shadow(first)
	assert_int(_layer.shadow_count()).is_equal(1)
	assert_bool(first.is_queued_for_deletion()).is_true()
	_layer.clear()
	assert_int(_layer.shadow_count()).is_equal(0)
	assert_int(_layer.crater_count()).is_equal(0)


func test_a_crater_is_its_variant_scaled_to_its_radius_with_its_pit_on_its_place() -> void:
	assert_object(_layer.crater_texture).is_same(CraterRegions.texture())  # The baked sheet.
	var radii: Array[int] = [1500, 3000, 500]  # The art's own, a rupture's, a 1x1 building's.
	var at: Array[Vector2] = [Vector2(64, 32), Vector2(-64, 96), Vector2.ZERO]
	var ids: Array[int] = [7, 8, 9]
	for index: int in 3:
		assert_bool(_layer.add_crater(at[index], radii[index], 0, null, ids[index])).is_true()
	var craters: Array[Node] = _layer.find_children("*", "Sprite2D", true, false)
	assert_int(craters.size()).is_equal(3)
	for index: int in 3:
		var crater: Sprite2D = craters[index]
		var variant: StringName = DecalLayer.crater_variant(ids[index])
		assert_object(crater.texture).is_same(_layer.crater_texture)
		assert_bool(crater.region_enabled).is_true()
		assert_that(crater.region_rect).is_equal(Rect2(CraterRegions.region(variant)))
		assert_that(crater.position).is_equal(at[index])
		assert_vector(crater.scale).is_equal_approx(
			Vector2.ONE * CraterRegions.draw_scale(variant, radii[index]), Vector2(0.001, 0.001)
		)
		# The pit's ground point (the variant's anchor) on the crater's point.
		assert_bool(crater.centered).is_false()
		assert_that(crater.offset).is_equal(-CraterRegions.anchor(variant))
		assert_that(crater.modulate).is_equal(Color.WHITE)


func test_a_craters_variant_is_its_ids_and_every_variant_is_used() -> void:
	var seen: Dictionary[StringName, int] = {}
	for id: int in 60:
		var variant: StringName = DecalLayer.crater_variant(id)
		assert_bool(CraterRegions.CRATERS.has(variant)).is_true()
		assert_str(String(DecalLayer.crater_variant(id))).is_equal(String(variant))  # The same.
		seen[variant] = seen.get(variant, 0) + 1
	assert_int(seen.size()).is_equal(CraterRegions.CRATERS.size())
	for variant: StringName in seen:
		assert_int(seen[variant]).is_greater(5)  # No variant is rare.


func test_without_a_crater_texture_a_crater_is_not_drawn() -> void:
	_layer.crater_texture = null
	assert_bool(_layer.add_crater(Vector2.ZERO, 1500)).is_false()
	assert_int(_layer.crater_count()).is_equal(0)


func _stand_in() -> Texture2D:
	return ImageTexture.create_from_image(Image.create(144, 72, false, Image.FORMAT_RGBA8))
