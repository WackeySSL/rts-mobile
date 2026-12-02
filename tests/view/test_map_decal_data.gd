extends GdUnitTestSuite
## The map decals of every shipped map (plan row P716w): the two lists have one entry per decal,
## every cell lies on the map and every look is one MissionObjects draws (`ITEM_LOOKS`), so a typo
## or a stray cell fails here instead of drawing the wrong thing. The view reads the lists only;
## no sim check does.

const MAP_DIR: String = "res://data/maps/"


func test_every_maps_decals_are_whole_on_the_map_and_drawable() -> void:
	var checked: int = 0
	for file: String in ResourceLoader.list_directory(MAP_DIR):
		if not file.ends_with(".tres"):
			continue
		var map: MapDef = load(MAP_DIR + file) as MapDef
		if map == null:
			continue
		checked += 1
		assert_int(map.decal_cells.size()).override_failure_message(file).is_equal(
			map.decal_looks.size()
		)
		var size: Vector2i = map.size_tiles()
		for cell: Vector2i in map.decal_cells:
			var inside: bool = cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y
			assert_bool(inside).override_failure_message("%s %s" % [file, cell]).is_true()
		for look: StringName in map.decal_looks:
			(
				assert_bool(MissionObjects.ITEM_LOOKS.has(look))
				. override_failure_message("%s %s" % [file, look])
				. is_true()
			)
	assert_int(checked).is_greater(5)


func test_every_item_look_has_its_art() -> void:
	for look: StringName in MissionObjects.ITEM_LOOKS:
		var path: String = MissionObjects.ART + MissionObjects.ITEM_LOOKS[look]
		assert_bool(ResourceLoader.exists(path)).override_failure_message(path).is_true()
