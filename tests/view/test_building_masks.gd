extends GdUnitTestSuite
## Where a building's picture really is (row 269, `BuildingMasks`): the opaque texels of the body
## frame in world px from the footprint's centre, read once per art id; and `BuildingLayer` answers
## `PickSnapshot.is_picture` with them on the screen, at every zoom. The vehicle factory (3x3) has
## open air beside its chimney, inside its silhouette.

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")

var _layer: BuildingLayer
var _camera: RtsCamera


func before_test() -> void:
	var spawns: Array[SpawnDef] = [Rig.spawn(1, "vehicle_factory", 8, 8)]
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_layer = auto_free(BuildingLayer.new())
	_layer.runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	add_child(_layer)
	_layer.set_process(false)
	_layer._process(0.0)


func after_test() -> void:
	CommandQueue.clear()


func test_the_mask_is_the_alpha_of_the_drawn_body() -> void:
	var sheet: IsoSheetDef = _layer.world_sort.sheet(&"vehicle_factory")
	var body: Sprite2D = _layer.building(1).get_node("Body")
	var page: Image = body.texture.get_image()
	var masks: BuildingMasks = BuildingMasks.new()
	var picture: int = 0
	var air: int = 0
	for y: int in range(-150, 60, 7):
		for x: int in range(-100, 101, 7):
			var at: Vector2 = Vector2(x, y) + Vector2(0.25, 0.25)  # Inside a texel.
			var texel: Vector2 = at / body.scale - body.offset
			var drawn: bool = Rect2(Vector2.ZERO, body.region_rect.size).has_point(texel)
			if drawn:
				var alpha: float = page.get_pixelv(Vector2i(body.region_rect.position + texel)).a
				if absf(alpha - BuildingMasks.OPAQUE) < 0.02:
					continue  # On the threshold: either answer is right.
				drawn = alpha > BuildingMasks.OPAQUE
			picture += int(drawn)
			air += int(not drawn)
			assert_bool(masks.covers(sheet, at)).override_failure_message(str(at)).is_equal(drawn)
	assert_int(picture).is_greater(200)
	assert_int(air).is_greater(200)


func test_no_sheet_counts_as_picture_everywhere() -> void:
	assert_bool(BuildingMasks.new().covers(null, Vector2(5000, 0))).is_true()


func test_the_pick_snapshot_asks_the_picture_on_the_screen_at_every_zoom() -> void:
	var snap: PickSnapshot = PickSnapshot.new()
	for zoom: float in [0.75, 1.0, 2.0]:
		_camera.zoom = Vector2(zoom, zoom)
		_layer.fill_pick_snapshot(snap, _camera)
		var note: String = "zoom %s" % zoom
		var centre: Vector2 = snap.building_centres[0]
		assert_bool(snap.is_picture(0, centre)).override_failure_message(note).is_true()
		var air: Vector2 = centre + Vector2(80, -100) * zoom  # In the silhouette, beside the roof.
		assert_int(Picker.pick_building(snap, air, 1, false, 0.0)).is_equal(0)
		assert_bool(snap.is_picture(0, air)).override_failure_message(note).is_false()
