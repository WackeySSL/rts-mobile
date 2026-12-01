extends GdUnitTestSuite
## The `brace` pose part (plan P864, ADR 0063 section 9): the fold-out frames of an HQ vehicle,
## drawn in ONE hull direction, the deploy heading. The generator writes 3 frames of that
## direction only (not 48), the sheet records the direction (`brace_dir`) and boxes for them, a
## model whose brace heading is not a hull direction is refused, and the art's heading is the
## view's: the d-index of
## `deploy_heading_degrees` (45, grid angle, east 0) among the hull's 16 directions is 8.
## The `stretch` move (a jack that reaches the ground) is pinned here too.

const IDS: Array[StringName] = [&"fossil_hq_vehicle", &"renew_hq_vehicle"]
const HEADING_D: int = 8
const FRAMES: int = 3

var _index: IsoIndex = null


func before() -> void:
	_index = load(IsoIndex.PATH) as IsoIndex


func test_the_art_heading_is_the_views_deploy_heading() -> void:
	var life: LifeSettings = load("res://data/life_settings.tres") as LifeSettings
	assert_int(life.deploy_heading_degrees).is_equal(45)
	assert_int(life.deploy_brace_frames).is_equal(FRAMES)
	assert_int(UnitLayer.frame_of(DeployView.heading_rad(life), 16)).is_equal(HEADING_D)
	assert_float(ArtGen.yaw(HEADING_D)).is_equal(float(life.deploy_heading_degrees))
	for id: StringName in IDS:
		(
			assert_int(ArtMove.brace_heading(_model(id).poses))
			. override_failure_message(String(id))
			. is_equal(HEADING_D)
		)
		assert_int(_index.sheet(id).brace_dir).is_equal(HEADING_D)


func test_a_brace_part_has_three_frames_in_one_direction_and_a_box_each() -> void:
	for id: StringName in IDS:
		var model: ArtModel = _model(id)
		assert_array(Array(model.problems())).override_failure_message(String(id)).is_empty()
		assert_array(model.frame_parts()).is_equal([&"hull", &"brace", &"shadow"])
		assert_array(model.directions(&"brace")).is_equal([HEADING_D])
		var sheet: IsoSheetDef = _index.sheet(id)
		assert_array(Array(sheet.parts)).is_equal(["hull", "brace", "shadow"])
		assert_array(Array(sheet.counts)).is_equal([16, 1, 16])
		assert_array(Array(sheet.frames)).is_equal([1, FRAMES, 1])
		assert_array(Array(sheet.directions(&"brace"))).is_equal([HEADING_D])
		assert_bool(sheet.has_boxes(&"brace")).is_true()
		for frame: int in FRAMES:
			assert_bool(sheet.has_frame(&"brace", HEADING_D, frame)).is_true()
			assert_bool(sheet.has_frame(&"brace", HEADING_D + 1, frame)).is_false()
			assert_bool(FileAccess.file_exists(sheet.path(&"brace", HEADING_D, frame))).is_true()
			var box: Rect2i = sheet.frame_box(&"brace", HEADING_D, frame)
			assert_bool(Rect2i(Vector2i.ZERO, sheet.frame_size(&"brace")).encloses(box)).is_true()
			assert_bool(box.has_area()).is_true()
		assert_bool(sheet.has_frame(&"brace", HEADING_D, FRAMES)).is_false()
		var folder: String = sheet.path(&"brace", HEADING_D, 0).get_base_dir()
		var files: int = 0
		for file: String in DirAccess.get_files_at(folder):
			files += 1 if file.begins_with("%s_brace_" % id) and file.ends_with(".svg") else 0
		assert_int(files).override_failure_message("brace files of %s" % id).is_equal(FRAMES)


func test_every_frame_of_the_fold_out_is_a_picture_of_its_own() -> void:
	for id: StringName in IDS:
		var sheet: IsoSheetDef = _index.sheet(id)
		var seen: Dictionary[String, int] = {
			FileAccess.get_file_as_string(sheet.path(&"hull", HEADING_D)): -1
		}
		for frame: int in FRAMES:
			var text: String = FileAccess.get_file_as_string(sheet.path(&"brace", HEADING_D, frame))
			assert_bool(seen.has(text)).override_failure_message("%s f%d" % [id, frame]).is_false()
			seen[text] = frame


func test_a_brace_heading_that_is_no_hull_direction_is_refused() -> void:
	var model: ArtModel = _model(&"fossil_hq_vehicle").duplicate() as ArtModel
	var bad: PackedStringArray = PackedStringArray()
	for line: String in model.poses:
		bad.append("brace heading 16" if line.begins_with("brace heading") else line)
	model.poses = bad
	assert_bool(_has(model, "brace heading")).is_true()
	bad = PackedStringArray()
	for line: String in _model(&"fossil_hq_vehicle").poses:
		if not line.begins_with("brace heading"):
			bad.append(line)
	model.poses = bad
	assert_bool(_has(model, "brace heading")).is_true()
	model.poses = PackedStringArray(["brace heading 8"])
	assert_bool(_has(model, "needs a brace pose")).is_true()


func test_a_stretch_scales_a_group_about_a_pivot_along_one_axis() -> void:
	var move: ArtMove = ArtMove.parse("brace 0 g stretch z 3 0 0 0.44")
	assert_object(move).is_not_null()
	var at: Vector3 = move.place(Vector3(0.1, 0.2, 0.30))
	assert_vector(at).is_equal_approx(Vector3(0.1, 0.2, 0.44 - 0.14 * 3.0), Vector3.ONE * 1e-6)
	assert_object(ArtMove.parse("brace 0 g stretch z 0 0 0 0")).is_null()
	assert_object(ArtMove.parse("brace 0 g stretch w 2 0 0 0")).is_null()


func _has(model: ArtModel, word: String) -> bool:
	for text: String in model.problems():
		if text.contains(word):
			return true
	return false


func _model(id: StringName) -> ArtModel:
	var faction: String = "renew" if String(id).begins_with("renew") else "fossil"
	return load("res://assets/art/models/%s/%s.tres" % [faction, id]) as ArtModel
