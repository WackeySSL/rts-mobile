extends GdUnitTestSuite
## Where a building's picture really is (row 269): `BuildingLayer` answers
## `PickSnapshot.is_picture` from the `BuildingMasks` of its atlas, and the answer is the alpha of
## the sprites it draws, at the points of a grid over the building and round it that are not within
## 2 px of an edge of the picture (a mask's cell): an intact vehicle factory (3x3), a radar with
## its moving dish at two frames of its loop (2x2), and a space centre at critical health, whose
## body is cut and patched (3x3). The same on the screen at every zoom.

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const FACTORY: int = 1
const RADAR: int = 2
const SPACE: int = 3

var _runner: MatchRunner
var _layer: BuildingLayer
var _camera: RtsCamera
var _snap: PickSnapshot = PickSnapshot.new()


func before_test() -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "vehicle_factory", 4, 4),
		Rig.spawn(1, "fossil_radar", 12, 4),
		Rig.spawn(1, "fossil_space", 20, 4),
	]
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_layer = auto_free(BuildingLayer.new())
	_layer.runner = _runner
	add_child(_layer)
	_layer.set_process(false)
	_layer._process(0.0)


func after_test() -> void:
	CommandQueue.clear()


func test_the_picture_is_the_alpha_of_the_sprites_that_are_drawn() -> void:
	_assert_as_drawn(FACTORY, "factory")
	var radar: BuildingLayer.Entry = _layer._entries[RADAR]
	_assert_as_drawn(RADAR, "radar")
	radar.anim_shown = 5  # What a frame of the loop writes.
	_layer.world_sort.show_base(radar.anim, radar.anim_base, 5)
	_assert_as_drawn(RADAR, "radar, frame 5")


func test_at_critical_health_the_cut_body_and_its_patch_are_the_picture() -> void:
	_runner.world.hp[SPACE - 1] = 1
	_runner.run_ticks(1)
	_layer._process(0.0)
	var space: BuildingLayer.Entry = _layer._entries[SPACE]
	assert_int(space.stage_shown).is_equal(BuildingDamage.KRITISK)
	assert_bool(space.patch.visible).is_true()
	_assert_as_drawn(SPACE, "critical space centre")


func test_the_pick_snapshot_asks_the_picture_on_the_screen_at_every_zoom() -> void:
	for zoom: float in [0.75, 1.0, 2.0]:
		_camera.zoom = Vector2(zoom, zoom)
		_layer.fill_pick_snapshot(_snap, _camera)
		var note: String = "zoom %s" % zoom
		var centre: Vector2 = _snap.building_centres[FACTORY - 1]
		assert_bool(_snap.is_picture(0, centre)).override_failure_message(note).is_true()
		var air: Vector2 = centre + Vector2(80, -100) * zoom  # In the silhouette, beside the roof.
		assert_int(Picker.pick_building(_snap, air, 1, false, 0.0)).is_equal(0)
		assert_bool(_snap.is_picture(0, air)).override_failure_message(note).is_false()


func test_the_masks_are_small_shared_by_the_players_and_a_frame_without_one_is_its_box() -> void:
	var masks: BuildingMasks = _layer.world_sort.atlas.masks
	# Three buildings with their loops and patches; a match of all 26 is measured in the PR.
	assert_int(masks.bytes()).is_between(1, 32 * 1024)
	var none: BuildingMasks = BuildingMasks.new()
	assert_bool(none.covers(7, Vector2(3, 3), Vector2(10, 10))).is_true()
	assert_bool(none.covers(7, Vector2(11, 3), Vector2(10, 10))).is_false()
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(4, 0, 4, 8), Color.WHITE)
	none.read(&"a", image)
	none.read(&"b", null)  # A frame that did not rasterise.
	none.put(7, &"a")
	none.put(9, &"a")
	none.put(8, &"b")
	assert_int(none.bytes()).is_equal(1)
	for index: int in [7, 9]:
		assert_bool(none.covers(index, Vector2(1, 1), Vector2(8, 8))).is_false()
		assert_bool(none.covers(index, Vector2(7, 7), Vector2(8, 8))).is_true()
	assert_bool(none.covers(8, Vector2(1, 1), Vector2(8, 8))).is_true()


## `is_picture` of building `id` at zoom 1 against the alpha of its visible sprites, on a grid.
func _assert_as_drawn(id: int, note: String) -> void:
	_layer.fill_pick_snapshot(_snap, _camera)
	var page: Image = (_layer.building(id).get_node("Body") as Sprite2D).texture.get_image()
	var wrong: Array[Vector2] = []
	var picture: int = 0
	var air: int = 0
	for y: int in range(-190, 60, 5):
		for x: int in range(-110, 111, 5):
			var at: Vector2 = Vector2(x, y) + Vector2(0.2, 0.2)  # Off the texel borders.
			var drawn: bool = _is_drawn(id, page, at)
			var edge: bool = false
			for dy: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
				for dx: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
					edge = edge or _is_drawn(id, page, at + Vector2(dx, dy)) != drawn
			if edge:
				continue
			picture += int(drawn)
			air += int(not drawn)
			if _snap.is_picture(id - 1, _snap.building_centres[id - 1] + at) != drawn:
				wrong.append(at)
	assert_array(wrong).override_failure_message("%s: %s" % [note, wrong]).is_empty()
	assert_int(picture).override_failure_message(note).is_greater(80)
	assert_int(air).override_failure_message(note).is_greater(80)


## Whether a visible sprite of building `id` is opaque at `at`, world px from its centre.
func _is_drawn(id: int, page: Image, at: Vector2) -> bool:
	for child: Node in _layer.building(id).get_children():
		var sprite: Sprite2D = child as Sprite2D
		if sprite == null or not sprite.visible:
			continue
		var texel: Vector2 = at / sprite.scale - sprite.offset
		if Rect2(Vector2.ZERO, sprite.region_rect.size).has_point(texel):
			var pixel: Vector2i = Vector2i(sprite.region_rect.position + texel)
			if page.get_pixelv(pixel).a >= BuildingMasks.OPAQUE:
				return true
	return false
