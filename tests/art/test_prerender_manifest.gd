extends GdUnitTestSuite
## The pre-render manifest (plan row P656b, ADR 0053 sections 5 and 7), headless. The real
## manifest is empty until the first art row and must pass. The failure cases use a manifest built
## in code over a tiny fixture frame (a shaded box, made by tools/prerender/post.py from a
## code-built shape, not art) and copies of it under user://.

const RunDir: GDScript = preload("res://tests/support/run_dir.gd")
const FIXTURE: String = "res://tests/art/fixtures/prerender/fixture_box_hull.png"
const MODEL: String = "res://tests/tools/fixtures/prerender/fixture_box_detail.tres"

var _dir: String
var _sheet_path: String


func before_test() -> void:
	_dir = RunDir.make("prerender_manifest")
	_sheet_path = _dir + "/fixture_box_sheet.tres"
	var sheet: IsoSheetDef = _sheet(Vector2i(24, 16), 1)
	ResourceSaver.save(sheet, _sheet_path)


func after_test() -> void:
	RunDir.remove(_dir)


func _sheet(canvas: Vector2i, footprint: int) -> IsoSheetDef:
	var sheet: IsoSheetDef = IsoSheetDef.new()
	sheet.art_id = &"fixture_box"
	sheet.footprint = footprint
	sheet.parts = PackedStringArray(["hull"])
	sheet.sizes = PackedInt32Array([canvas.x, canvas.y])
	sheet.anchors = PackedInt32Array([0, 0])
	return sheet


func _load_sheet(path: String) -> IsoSheetDef:
	return load(path) as IsoSheetDef


func _copy(name: String, bytes: PackedByteArray = PackedByteArray()) -> String:
	var path: String = _dir.path_join(name)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes if not bytes.is_empty() else FileAccess.get_file_as_bytes(FIXTURE))
	return path


func _manifest(png: String, sources: PackedStringArray = PackedStringArray()) -> ArtManifest:
	var m: ArtManifest = ArtManifest.new()
	m.add(png, sources if not sources.is_empty() else PackedStringArray([_sheet_path, MODEL]), 1.0)
	return m


func _noise_png(w: int, h: int) -> PackedByteArray:
	var raw: PackedByteArray = Crypto.new().generate_random_bytes(w * h * 4)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, raw).save_png_to_buffer()


func test_the_committed_manifest_passes_and_is_empty_until_the_first_art_row() -> void:
	var m: ArtManifest = ArtManifest.read()
	assert_str(m.stamp).contains("Forward+").contains("Mesa 25.2.8-0ubuntu0.24.04.5")
	assert_array(m.problems(ArtManifest.OWNED, _load_sheet)).is_empty()


func test_a_listed_fixture_matches_its_line() -> void:
	var png: String = _copy("fixture_box_hull.png")
	var m: ArtManifest = _manifest(png)
	assert_array(m.problems([], _load_sheet)).is_empty()
	var f: PackedStringArray = m.entries[0].split("|")
	assert_str(f[3]).is_equal("24x16")
	assert_int(int(f[2])).is_equal(FileAccess.get_file_as_bytes(FIXTURE).size())


func test_a_changed_png_fails_on_hash_and_bytes() -> void:
	var png: String = _copy("fixture_box_hull.png")
	var m: ArtManifest = _manifest(png)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(png)
	bytes.append(0)
	_copy("fixture_box_hull.png", bytes)
	assert_array(m.problems([], _load_sheet)).contains(
		["%s: hash or bytes differ from the manifest" % png]
	)


func test_a_png_under_an_owned_folder_that_is_not_listed_fails() -> void:
	var m: ArtManifest = _manifest(_copy("fixture_box_hull.png"))
	var extra: String = _copy("extra.png")
	assert_array(m.problems([_dir], _load_sheet)).contains(["%s: not in the manifest" % extra])


func test_a_model_whose_hash_moved_fails_and_names_the_id() -> void:
	var source: String = _dir + "/fixture_box_detail.tres"
	_copy("fixture_box_detail.tres", FileAccess.get_file_as_bytes(MODEL))
	var m: ArtManifest = _manifest(_copy("fixture_box_hull.png"), [_sheet_path, source])
	assert_array(m.problems([], _load_sheet)).is_empty()
	var file: FileAccess = FileAccess.open(source, FileAccess.READ_WRITE)
	file.seek_end()
	file.store_string("\n# edited without a re-bake\n")
	file = null
	var found: PackedStringArray = m.problems([], _load_sheet)
	assert_int(found.size()).is_equal(1)
	assert_str(found[0]).starts_with("fixture_box: source %s moved" % source)


func test_a_frame_off_its_sheets_canvas_at_its_factor_fails() -> void:
	var m: ArtManifest = _manifest(_copy("fixture_box_hull.png"))
	ResourceSaver.save(_sheet(Vector2i(25, 16), 1), _sheet_path)
	var found: PackedStringArray = m.problems([], func(p: String) -> IsoSheetDef: return load(p))
	assert_str("".join(found)).contains("the sheet's hull canvas at its factor is (25, 16)")


func test_a_frame_over_its_footprints_byte_budget_fails() -> void:
	for pair: Array in [[3, 128 * 1024], [2, 80 * 1024], [1, 48 * 1024]]:
		var png: String = _copy("fixture_box_hull.png", _noise_png(200, 200))
		ResourceSaver.save(_sheet(Vector2i(200, 200), pair[0]), _sheet_path)
		var m: ArtManifest = _manifest(png)
		var over: bool = FileAccess.get_file_as_bytes(png).size() > pair[1]
		var found: PackedStringArray = m.problems(
			[], func(p: String) -> IsoSheetDef: return load(p)
		)
		assert_bool("".join(found).contains("over the budget of %d" % pair[1])).is_equal(over)
		assert_bool(over).is_true()


func test_a_kit_over_five_megabytes_fails_and_a_smaller_one_passes() -> void:
	var png: String = _copy("kit_a.png", _noise_png(1500, 1000))
	var m: ArtManifest = ArtManifest.new()
	m.kit_dir = _dir
	m.add(png, [], 1.0)
	assert_int(FileAccess.get_file_as_bytes(png).size()).is_greater(5 * 1024 * 1024)
	assert_str("".join(m.problems([], _load_sheet))).contains("the kit is")
	m.kit_bytes_max = 8 * 1024 * 1024
	assert_array(m.problems([], _load_sheet)).is_empty()


func test_rewriting_the_same_inputs_gives_the_same_bytes() -> void:
	var png: String = _copy("fixture_box_hull.png")
	var m: ArtManifest = _manifest(png)
	m.stamp = "stamp"
	m.save(_dir + "/one.tres")
	m.add(png, [_sheet_path, MODEL], 1.0)
	m.save(_dir + "/two.tres")
	assert_str(FileAccess.get_sha256(_dir + "/one.tres")).is_equal(
		FileAccess.get_sha256(_dir + "/two.tres")
	)


## A flipbook strip of `cells` cells of `cell` texels under `dir`, a disc in each (P760).
func _strip_png(dir: String, cells: int, cell: int, inked: bool = false) -> String:
	var image: Image = Image.create(cells * cell, cell, false, Image.FORMAT_RGBA8)
	for k: int in cells:
		for y: int in range(cell / 4, cell * 3 / 4):
			for x: int in range(cell / 4, cell * 3 / 4):
				image.set_pixel(k * cell + x, y, Color(0.5, 0.5, 0.5, 0.7))
	if inked:
		image.set_pixel(cell + cell / 2, 0, Color(0.5, 0.5, 0.5, 0.2))  # Cell 1's top edge.
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = dir.path_join("puff.png")
	image.save_png(path)
	return path


func test_a_flipbook_strip_inside_its_budget_passes() -> void:
	var m: ArtManifest = ArtManifest.new()
	m.fx_dir = _dir.path_join("fx")
	m.add(_strip_png(m.fx_dir, 16, 96), PackedStringArray([MODEL]), 1.0)
	assert_array(m.problems([], _load_sheet)).is_empty()


func test_ink_on_a_flipbook_cell_edge_is_named() -> void:
	var m: ArtManifest = ArtManifest.new()
	m.fx_dir = _dir.path_join("fx")
	var png: String = _strip_png(m.fx_dir, 4, 32, true)
	m.add(png, PackedStringArray([MODEL]), 1.0)
	assert_array(m.problems([], _load_sheet)).contains(
		["%s: cell 1 has ink on its edge (1 texels)" % png]
	)


func test_flipbooks_over_their_budget_are_named() -> void:
	var m: ArtManifest = ArtManifest.new()
	m.fx_dir = _dir.path_join("fx")
	var path: String = m.fx_dir.path_join("noise.png")
	DirAccess.make_dir_recursive_absolute(m.fx_dir)
	FileAccess.open(path, FileAccess.WRITE).store_buffer(_noise_png(1000, 1000))
	m.add(path, PackedStringArray([MODEL]), 1.0)
	var found: String = "\n".join(m.problems([], _load_sheet))
	assert_str(found).contains("the flipbooks are 4000000 bytes raw").contains(
		"over 3565158 and 1500000"
	)


## Plan rows P644d and P645a: the six Ironward 3x3 and the Facet headquarters, refinery and factory
## are owned, each frame of their sheets and their card is a listed PNG, and none keeps an SVG frame
## or card (ADR 0053 section 5).
func test_the_owned_buildings_ship_only_listed_pngs() -> void:
	var owned: PackedStringArray = OwnedIds.read()
	assert_array(Array(owned)).contains_exactly(
		[
			"headquarters",
			"refinery",
			"vehicle_factory",
			"fossil_airfield",
			"fossil_space",
			"fossil_strike",
			"renew_hq",
			"renew_refinery",
			"renew_factory",
			"renew_airfield",
			"renew_space",
			"renew_strike",
			"barracks",
			"power_plant",
			"fossil_engineering",
			"fossil_radar",
			"fossil_weld_shed",
			"defence_turret",
			"fossil_aa",
			"renew_barracks",
			"renew_power",
			"renew_engineering",
			"renew_radar",
			"renew_drone_dock",
			"renew_defence",
			"renew_aa"
		]
	)
	assert_array(ArtManifest.svg_leftovers(owned)).is_empty()
	var listed: PackedStringArray = PackedStringArray()
	for line: String in ArtManifest.read().entries:
		listed.append(line.get_slice("|", 0))
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	for id: String in owned:
		var sheet: IsoSheetDef = index.sheet(StringName(id))
		assert_bool(sheet.png).override_failure_message(id).is_true()
		var want: PackedStringArray = PackedStringArray([sheet.icon])
		for part: String in sheet.parts:
			# A head has a frame per direction (P646b); a body part one, at -1.
			for dir: int in sheet.directions(StringName(part)):
				for f: int in sheet.frame_count(StringName(part)):
					want.append(sheet.path(StringName(part), dir, f))
		for path: String in want:
			(
				assert_bool(path.ends_with(".png") and path in listed)
				. override_failure_message("%s: %s is not a listed PNG" % [id, path])
				. is_true()
			)


func test_a_leftover_svg_of_an_owned_id_is_named() -> void:
	var leftovers: Array[String] = [
		_dir.path_join("fossil/bld/headquarters_hull.svg"),
		_dir.path_join("icons/item_refinery.svg")
	]
	for path: String in leftovers + [_dir.path_join("fossil/bld/renew_refinery_hull.svg")]:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		FileAccess.open(path, FileAccess.WRITE).store_string("<svg/>")
	var found: PackedStringArray = ArtManifest.svg_leftovers(
		PackedStringArray(["headquarters", "refinery"]), _dir
	)
	assert_array(Array(found)).contains_exactly_in_any_order(leftovers)


## P645a: an owned id is not a prefix match. `renew_hq` owns its own frames and card, never the
## frames of `renew_hq_vehicle`, a unit whose id starts with it.
func test_an_owned_id_does_not_claim_the_frames_of_an_id_that_starts_with_it() -> void:
	var leftovers: Array[String] = [
		_dir.path_join("renew/bld/renew_hq_hull.svg"),
		_dir.path_join("renew/bld/renew_hq_anim_f0.svg"),
		_dir.path_join("icons/item_renew_hq.svg")
	]
	var others: Array[String] = [
		_dir.path_join("renew/veh/renew_hq_vehicle_hull_d06.svg"),
		_dir.path_join("renew/veh/renew_hq_vehicle_brace_d08_f0.svg"),
		_dir.path_join("icons/item_renew_hq_vehicle.svg")
	]
	for path: String in leftovers + others:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		FileAccess.open(path, FileAccess.WRITE).store_string("<svg/>")
	var found: PackedStringArray = ArtManifest.svg_leftovers(PackedStringArray(["renew_hq"]), _dir)
	assert_array(Array(found)).contains_exactly_in_any_order(leftovers)
