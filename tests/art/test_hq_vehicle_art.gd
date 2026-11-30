extends GdUnitTestSuite
## The HQ vehicles' art (plan rows P857 and P858, ADR 0063 section 9, STYLE.md "The HQ vehicles"):
## Ironward's Spudder (`fossil_hq_vehicle`; Facet's Hubcar joins in P858). Each is a vehicle model
## at detail 2 with a hull in 16 directions, a cast shadow and an item card, no turret and no
## lift. It pins the sheet's parts, the size class (the longest ground vehicle, within a tile and
## a tenth wide), the team share at zoom 1 in the key band (30 to 65 % of the default view, 25 to
## 75 % in every direction, ADR 0050 amendment A3), a shadow that is one connected mark, the
## silhouette at 32 px in greyscale against its own faction's ground vehicles, the Bunk Wagon and
## the Shot Truck (whose drill mast also lies on its bed), and the words that keep it off C&C's MCV
## look. That the bytes equal a fresh run is test_artgen.gd. The display name is P859's (data).

const MODEL: String = "res://assets/art/models/%s/%s.tres"
const Support: GDScript = preload("res://tests/art/building_picture_support.gd")
const IDS: Array[StringName] = [&"fossil_hq_vehicle"]
const NAMES: Dictionary[StringName, String] = {&"fossil_hq_vehicle": "Spudder"}
## The ground vehicles each HQ vehicle must read apart from.
const OTHERS: Dictionary[StringName, Array] = {
	&"fossil_hq_vehicle":
	[
		&"light_tank",
		&"heavy_tank",
		&"artillery",
		&"harvester",
		&"fossil_bunk_wagon",
		&"fossil_shot_truck",
	],
}
const MAX_OVERLAP: float = 0.85
## Tiles: the whole picture's length (longer than the Tanker's 1.5 to 1.9 class reaches into, a
## crawler rig), its width (no wider than a vehicle's class) and its height over the ground.
const LENGTH: Vector2 = Vector2(1.6, 2.0)
const WIDTH: Vector2 = Vector2(0.5, 1.1)
const HEIGHT: Vector2 = Vector2(0.4, 0.95)
## Words of the MCV look the silhouette line never uses as a part of the vehicle (ADR 0063 section
## 9): a truck cab, a crane, a jib, a hook, a boom and a lid.
const NOT_MCV: Array[String] = ["truck", "crane", "jib", "hook", "boom", "lid", "yellow"]

var _index: IsoIndex = null


func before() -> void:
	_index = load(IsoIndex.PATH) as IsoIndex


func test_a_sheet_is_a_hull_in_16_directions_and_a_shadow_with_a_card() -> void:
	for id: StringName in IDS:
		var model: ArtModel = _model(id)
		assert_array(Array(model.problems())).override_failure_message(String(id)).is_empty()
		assert_str(String(model.category)).is_equal("veh")
		assert_int(model.footprint).is_equal(0)
		assert_int(model.detail).is_equal(2)
		assert_bool(model.flies()).is_false()
		assert_bool(model.mission_only).is_false()
		assert_str(model.silhouette).starts_with(NAMES[id] + ":")
		assert_array(Array(model.parts())).is_equal([&"hull"])
		var sheet: IsoSheetDef = _index.sheet(id)
		assert_object(sheet).override_failure_message(String(id)).is_not_null()
		assert_array(Array(sheet.parts)).is_equal(["hull", "shadow"])
		assert_array(Array(sheet.counts)).is_equal([16, 16])
		(
			assert_bool(FileAccess.file_exists(sheet.icon))
			. override_failure_message(sheet.icon)
			. is_true()
		)


func test_the_running_gear_and_the_emitters_agree() -> void:
	assert_str(String(_model(&"fossil_hq_vehicle").marks)).is_equal("tracks")
	for id: StringName in IDS:
		var kinds: Array[StringName] = []
		for emitter: Array in _model(id).emitter_list():
			kinds.append(emitter[0])
		assert_array(kinds).override_failure_message(String(id)).is_equal(
			[&"exhaust", &"damage", &"hang", &"burn2"]
		)


func test_it_stands_in_its_size_class() -> void:
	for id: StringName in IDS:
		var box: AABB = _extent(_model(id).shadow_prims())
		assert_float(box.size.x).override_failure_message("%s long" % id).is_between(
			LENGTH.x, LENGTH.y
		)
		assert_float(box.size.y).override_failure_message("%s wide" % id).is_between(
			WIDTH.x, WIDTH.y
		)
		assert_float(box.size.z).override_failure_message("%s tall" % id).is_between(
			HEIGHT.x, HEIGHT.y
		)
		var tanker: AABB = _extent(_model(&"harvester").shadow_prims())
		assert_float(box.size.x).is_greater(tanker.size.x)


func test_the_silhouette_line_keeps_off_the_mcv_look() -> void:
	for id: StringName in IDS:
		var line: String = _model(id).silhouette.to_lower()
		for word: String in NOT_MCV:
			(
				assert_bool(line.contains(word))
				. override_failure_message("%s names %s" % [id, word])
				. is_false()
			)
		assert_bool(line.contains("no cab")).override_failure_message(String(id)).is_true()


func test_the_team_share_of_the_default_view_is_in_its_band_at_zoom_1() -> void:
	for id: StringName in IDS:
		var share: float = _share(id, _model(id).default_dir())
		print("P857 %s team share, default view: %.3f" % [id, share])
		assert_float(share).override_failure_message("%s team share %.3f" % [id, share]).is_between(
			Support.TEAM_BAND.x, Support.TEAM_BAND.y
		)


func test_the_team_share_holds_in_every_direction_at_zoom_1() -> void:
	var wide: Vector2 = Support.model_band(_model(IDS[0]), true, Vector2.ZERO)
	for id: StringName in IDS:
		for dir: int in 16:
			var share: float = _share(id, dir)
			print("P857 %s team share d%02d: %.3f" % [id, dir, share])
			(
				assert_float(share)
				. override_failure_message("%s d%02d: %.3f" % [id, dir, share])
				. is_between(wide.x, wide.y)
			)


func test_the_cast_shadow_is_one_connected_mark_in_every_direction() -> void:
	for id: StringName in IDS:
		var sheet: IsoSheetDef = _index.sheet(id)
		for dir: int in 16:
			var shadow: Image = Support.raster(
				FileAccess.get_file_as_string(sheet.path(&"shadow", dir)), 1.0
			)
			shadow.convert(Image.FORMAT_RGBA8)
			for y: int in shadow.get_height():
				for x: int in shadow.get_width():
					if shadow.get_pixel(x, y).a > 0.0:
						shadow.set_pixel(x, y, Color.BLACK)
			(
				assert_int(Support.pieces(shadow))
				. override_failure_message("%s d%02d" % [id, dir])
				. is_equal(1)
			)


func test_each_hq_vehicle_reads_apart_from_the_ground_vehicles_at_32_px_in_greyscale() -> void:
	for id: StringName in IDS:
		var mask: Image = Support.mask_32(_picture(id, _model(id).default_dir()))
		for other: StringName in OTHERS[id]:
			var rival: Image = Support.mask_32(_picture(other, _model(other).default_dir()))
			var overlap: float = Support.overlap(mask, rival)
			print("P857 %s against %s: %.2f" % [id, other, overlap])
			(
				assert_float(overlap)
				. override_failure_message("%s against %s: %.2f" % [id, other, overlap])
				. is_less(MAX_OVERLAP)
			)


func _model(id: StringName) -> ArtModel:
	var faction: String = "renew" if String(id).begins_with("renew") else "fossil"
	return load(MODEL % [faction, id]) as ArtModel


func _extent(prims: Array[ArtPrim]) -> AABB:
	var box: AABB = prims[0].aabb()
	for prim: ArtPrim in prims:
		box = box.merge(prim.aabb())
	return box


func _picture(id: StringName, dir: int) -> Image:
	var sheet: IsoSheetDef = _index.sheet(id)
	var picture: Image = Image.create_empty(
		Support.PAGE.x, Support.PAGE.y, false, Image.FORMAT_RGBA8
	)
	var hull: Image = Support.raster(
		FileAccess.get_file_as_string(sheet.path(&"hull", dir)), Support.SCALE
	)
	picture.blend_rect(
		hull,
		Rect2i(Vector2i.ZERO, hull.get_size()),
		Support.GROUND_POINT - Vector2i(Vector2(sheet.origin(&"hull")) * Support.SCALE)
	)
	return picture


func _share(id: StringName, dir: int) -> float:
	return Support.model_share(_model(id), _picture(id, dir))
