extends GdUnitTestSuite
## The HQ vehicles' art (ADR 0063 section 9, plan 2026-11-30-hq-vehicle, STYLE.md "The HQ
## vehicles"): Facet's **Hubcar** (`renew_hq_vehicle`, P858) and Ironward's **Spudder**
## (`fossil_hq_vehicle`, P857). Each is a detail-2 vehicle model with a hull in 16 directions, a
## cast shadow, a `brace` part (3 frames in the one deploy heading, P864) and an item card, no
## turret, no damage picture (a unit shows none) and no lift. It pins the sheet's parts, the
## running gear and the emitters, the team share at zoom 1 (30 to 65 %
## in the default view and 25 to 75 % in every direction, the key band, ADR 0050 A3), a shadow that
## is one connected mark, and the silhouette at 32 px in greyscale against its own side's ground
## vehicles and carrier (the ADR names the risk of mixing the Hubcar up with the Linecar at a
## glance). That the bytes equal a fresh run is test_artgen.gd. The display name and the roster are
## P859's. The Spudder also pins its size class (the longest ground vehicle, within a tile and a
## tenth wide) and the words that keep its silhouette line off C&C's MCV look (P857).

const MODEL: String = "res://assets/art/models/%s/%s.tres"
const Support: GDScript = preload("res://tests/art/building_picture_support.gd")
const IDS: Array[StringName] = [&"renew_hq_vehicle", &"fossil_hq_vehicle"]
const NAMES: Dictionary[StringName, String] = {
	&"renew_hq_vehicle": "Hubcar", &"fossil_hq_vehicle": "Spudder"
}
const MARKS: Dictionary[StringName, StringName] = {
	&"renew_hq_vehicle": &"wheels", &"fossil_hq_vehicle": &"tracks"
}
## The vehicles each HQ vehicle must read apart from: its side's ground vehicles and carrier.
const OTHERS: Dictionary[StringName, Array] = {
	&"renew_hq_vehicle":
	[&"renew_scout", &"renew_tank", &"renew_artillery", &"renew_tanker", &"renew_linecar"],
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
const SHARE: Vector2 = Vector2(0.30, 0.65)  ## The default view, detail 2 (A3).
const SHARE_WIDE: Vector2 = Vector2(0.25, 0.75)  ## Every direction.
## The Spudder's size in tiles: the whole picture's length (longer than the Tanker's 1.5 to 1.9
## class reaches into, a crawler rig), its width (no wider than a vehicle's class) and its height.
const SPUDDER_LENGTH: Vector2 = Vector2(1.6, 2.0)
const SPUDDER_WIDTH: Vector2 = Vector2(0.5, 1.1)
const SPUDDER_HEIGHT: Vector2 = Vector2(0.4, 0.95)
## Words of the MCV look the Spudder's silhouette line never uses as a part of the vehicle (ADR 0063
## section 9): a truck cab, a crane, a jib, a hook, a boom, a lid and the yellow livery.
const NOT_MCV: Array[String] = ["truck", "crane", "jib", "hook", "boom", "lid", "yellow"]
const MAX_OVERLAP: float = 0.85

var _index: IsoIndex = null


func before() -> void:
	_index = load(IsoIndex.PATH) as IsoIndex


func test_a_sheet_is_a_hull_in_16_directions_and_a_shadow_with_a_card() -> void:
	for id: StringName in IDS:
		var model: ArtModel = _model(id)
		assert_array(Array(model.problems())).override_failure_message(String(id)).is_empty()
		assert_str(String(model.category)).is_equal("veh")
		assert_int(model.detail).is_equal(2)
		assert_int(model.footprint).is_equal(0)
		assert_bool(model.flies()).is_false()
		assert_bool(model.silhouette.contains("\n")).is_false()
		assert_str(model.silhouette).starts_with(NAMES[id] + ":")
		var sheet: IsoSheetDef = _index.sheet(id)
		assert_array(Array(sheet.parts)).override_failure_message(String(id)).is_equal(
			["hull", "brace", "shadow"]
		)
		assert_array(sheet.directions(&"hull")).is_equal(range(16))
		assert_array(sheet.directions(&"shadow")).is_equal(range(16))
		for part: StringName in [&"turret", &"head", &"anim", &"dmg1", &"dmg2", &"walk", &"idle"]:
			assert_bool(sheet.has_part(part)).override_failure_message(String(part)).is_false()
		assert_bool(sheet.icon.ends_with("item_%s.svg" % id)).is_true()
		assert_bool(FileAccess.file_exists(sheet.icon)).is_true()
		for dir: int in 16:
			assert_bool(FileAccess.file_exists(sheet.path(&"hull", dir))).is_true()
			assert_bool(FileAccess.file_exists(sheet.path(&"shadow", dir))).is_true()


func test_the_running_gear_and_the_emitters_agree() -> void:
	for id: StringName in IDS:
		assert_str(String(_model(id).marks)).is_equal(String(MARKS[id]))
		var kinds: Array[StringName] = []
		for emitter: Array in _model(id).emitter_list():
			kinds.append(emitter[0])
		assert_array(kinds).override_failure_message(String(id)).is_equal(
			[&"exhaust", &"damage", &"hang", &"burn2"]
		)


func test_the_team_share_of_the_default_view_is_in_its_band_at_zoom_1() -> void:
	for id: StringName in IDS:
		var share: float = _share(id, _model(id).default_dir())
		assert_float(share).override_failure_message("%s team share %.3f" % [id, share]).is_between(
			SHARE.x, SHARE.y
		)


func test_the_team_share_holds_in_every_direction_at_zoom_1() -> void:
	for id: StringName in IDS:
		for dir: int in 16:
			var share: float = _share(id, dir)
			(
				assert_float(share)
				. override_failure_message("%s d%02d: %.3f" % [id, dir, share])
				. is_between(SHARE_WIDE.x, SHARE_WIDE.y)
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


func test_each_reads_apart_from_its_sides_vehicles_at_32_px_in_greyscale() -> void:
	for id: StringName in IDS:
		for dir: int in [_model(id).default_dir(), 6]:
			var mask: Image = Support.mask_32(_picture(id, dir))
			for other: StringName in OTHERS[id]:
				var rival: Image = Support.mask_32(_picture(other, dir))
				var overlap: float = Support.overlap(mask, rival)
				(
					assert_float(overlap)
					. override_failure_message(
						"%s d%02d against %s: %.2f" % [id, dir, other, overlap]
					)
					. is_less(MAX_OVERLAP)
				)


func test_the_spudder_stands_in_its_size_class() -> void:
	var box: AABB = _extent(_model(&"fossil_hq_vehicle").shadow_prims())
	assert_float(box.size.x).override_failure_message("long").is_between(
		SPUDDER_LENGTH.x, SPUDDER_LENGTH.y
	)
	assert_float(box.size.y).override_failure_message("wide").is_between(
		SPUDDER_WIDTH.x, SPUDDER_WIDTH.y
	)
	assert_float(box.size.z).override_failure_message("tall").is_between(
		SPUDDER_HEIGHT.x, SPUDDER_HEIGHT.y
	)
	var tanker: AABB = _extent(_model(&"harvester").shadow_prims())
	assert_float(box.size.x).is_greater(tanker.size.x)


func test_the_spudders_silhouette_line_keeps_off_the_mcv_look() -> void:
	var line: String = _model(&"fossil_hq_vehicle").silhouette.to_lower()
	for word: String in NOT_MCV:
		assert_bool(line.contains(word)).override_failure_message(word).is_false()
	assert_bool(line.contains("no cab")).is_true()


func _extent(prims: Array[ArtPrim]) -> AABB:
	var box: AABB = prims[0].aabb()
	for prim: ArtPrim in prims:
		box = box.merge(prim.aabb())
	return box


func _model(id: StringName) -> ArtModel:
	var faction: String = "renew" if String(id).begins_with("renew") else "fossil"
	return load(MODEL % [faction, id]) as ArtModel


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
