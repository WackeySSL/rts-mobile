extends GdUnitTestSuite
## The selection marks (UF2, option C; plan P114b's sizes) in both scenes at the six sizes (the
## three landscape sizes and their portrait twins): a selected unit's Ring holds four tick sprites
## at the corners of a 2:1 ground diamond, east, south, west and north, at the absolute z 3, under
## the sorted sprites and over the shadows. The ticks are regions of the select sheet on the sorted
## page (so they batch with the world), the diamond's horizontal semi-axis is `RingSize.semi_px` and
## its vertical one half of it, and a tick is scaled by the world px of a dp, so its 2 dp stroke is
## the same on the screen at every zoom. Sizes and dp are those of the window (`UiScale`).

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const MAIN_SCENE: String = "res://scenes/main.tscn"
const ZOOMS: Array[float] = [0.75, 1.0, 1.5]

var _window_size_before: Vector2i
var _calls: Array[String] = []


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func after_test() -> void:
	MenuRig.end()
	CommandQueue.clear()
	_calls.clear()


## The menu's slide is off for the test (tests/support/menu_rig.gd).
func before_test() -> void:
	MenuRig.begin()


func test_a_mark_is_four_ground_ticks_at_z_3_in_the_main_scene_at_every_size() -> void:
	var main: Node2D = auto_free((load(MAIN_SCENE) as PackedScene).instantiate())
	add_child(main)
	await await_idle_frame()
	(main.get_node("MatchRunner") as MatchRunner).paused = true
	await _check_sizes(main.get_node("UnitLayer"), main.get_node("Camera"))


func test_a_mark_is_four_ground_ticks_at_z_3_in_the_perf_arena_at_every_size() -> void:
	var arena: Node2D = ArenaRig.open(self, _calls)
	await await_idle_frame()
	await _check_sizes(arena.unit_layer, arena.camera)
	ArenaRig.close(self, arena)


func test_the_ellipse_texture_is_gone() -> void:
	assert_bool(ResourceLoader.exists("res://assets/art/svg/ui/selection_ellipse.svg")).is_false()
	for name: String in ["RING_ART", "RING_TEX_RX_PX", "RING_PAD_MILLI"]:
		assert_bool(name in UnitLayer).override_failure_message(name).is_false()
	var source: String = FileAccess.get_file_as_string("res://game/view/UnitLayer.gd")
	assert_bool(source.contains("selection_ellipse")).is_false()
	assert_bool(source.contains("selection_ring")).is_false()


## At each size the layer's first unit is selected and its mark is read back.
func _check_sizes(layer: UnitLayer, camera: RtsCamera) -> void:
	for size: Vector2i in ScreenSizes.ALL:
		get_window().size = size
		await await_idle_frame()
		camera.zoom = Vector2.ONE
		layer.sync_rows()
		var snap: MatchSnapshot = layer.runner.snapshot
		var row: int = 0
		while layer.rig(row) == null:
			row += 1
		layer.set_selected(PackedInt32Array([snap.unit_id[row]]))
		for zoom: float in ZOOMS:
			camera.zoom = Vector2(zoom, zoom)
			layer._process(0.0)
			_assert_mark(layer, row, zoom, "%s at zoom %s" % [size, zoom])
		layer.set_selected(PackedInt32Array())


func _assert_mark(layer: UnitLayer, row: int, zoom: float, note: String) -> void:
	var snap: MatchSnapshot = layer.runner.snapshot
	var rig: Node2D = layer.rig(row)
	var ring: UnitLayer.Ring = rig.get_node("Ring")
	assert_int(ring.z_index).override_failure_message(note).is_equal(WorldSort.Z_RING)
	assert_int(ring.z_index).is_equal(3)
	assert_bool(ring.z_as_relative).override_failure_message(note).is_false()
	assert_bool(layer.is_ringed(row)).override_failure_message(note).is_true()
	assert_that(ring.position).is_equal(Vector2.ZERO)  # On the unit's ground point.
	var unit: float = UiScale.base_px_per_dp() / zoom
	var sheet: IsoSheetDef = layer.world_sort.sheet(snap.type_ids[snap.type_index[row]])
	assert_float(ring.radius).override_failure_message(note).is_equal_approx(
		RingSize.semi_px(sheet, unit), 0.001
	)
	assert_float(ring.radius * zoom).override_failure_message(note).is_greater_equal(
		UiScale.dp(UnitLayer.RING_MIN_DP) - 0.001
	)
	assert_float(ring.unit).is_equal_approx(unit, 0.0001)
	var page: Texture2D = layer.world_sort.atlas.texture(IsoAtlas.PAGE_SORTED)
	var mark: IsoSheetDef = layer.world_sort.mark_sheet()
	assert_object(mark).is_not_null()
	for corner: int in UnitLayer.Ring.CORNERS:
		var tick: Sprite2D = ring.ticks[corner]
		var why: String = "%s corner %d" % [note, corner]
		assert_bool(tick.visible).override_failure_message(why).is_true()
		assert_object(tick.texture).override_failure_message(why).is_same(page)
		assert_vector(tick.position).override_failure_message(why).is_equal_approx(
			RingSize.CORNER_AT[corner] * ring.radius, Vector2.ONE * 0.001
		)
		# A dp of the art is a dp on the screen: the dressed scale times the world px of a dp.
		var dressed: Vector2 = layer.world_sort.texels(mark, RingSize.CORNER_PART[corner])
		var want: Vector2 = (
			Vector2(WorldSort.ART_SCALE / dressed.x, WorldSort.ART_SCALE / dressed.y)
			* RingSize.CORNER_FLIP[corner]
			* unit
		)
		assert_vector(tick.scale).override_failure_message(why).is_equal_approx(
			want, Vector2.ONE * 0.0001
		)
	# Over the shadow and under the sprites in the rig, and under the sorted world in z.
	assert_int(ring.get_index()).is_equal(1 if rig.has_node("Shadow") else 0)
	assert_int(ring.z_index).is_less(WorldSort.Z_SORT)
	assert_int(ring.z_index).is_greater(WorldSort.Z_SHADOW)
