extends GdUnitTestSuite
## The ids the pre-render owns (ADR 0053 section 5, plan P644a2): for such an id `ArtGen.build`
## writes only the sheet, with `png` set and `.png` frame and card paths, and no SVG frame or card;
## every other id is written as before. The pre-render owns the six Ironward 3x3 buildings (P644d).

const MODEL: String = "res://assets/art/models/fossil/headquarters.tres"
const NOT_OWNED: String = "res://assets/art/models/fossil/barracks.tres"  ## A 2x2, still SVG.


func test_the_pre_render_owns_the_six_ironward_3x3_buildings() -> void:
	assert_bool(ResourceLoader.exists(OwnedIds.PATH)).is_true()
	assert_array(Array(OwnedIds.read())).contains_exactly(
		[
			"headquarters",
			"refinery",
			"vehicle_factory",
			"fossil_airfield",
			"fossil_space",
			"fossil_strike"
		]
	)
	assert_bool(ArtGen.owned(&"headquarters")).is_true()
	assert_bool(ArtGen.owned(&"barracks")).is_false()


func test_an_owned_id_gets_only_its_sheet_with_png_paths() -> void:
	var model: ArtModel = load(MODEL) as ArtModel
	var files: Dictionary[String, String] = ArtGen.build(model, PackedStringArray([model.art_id]))
	assert_array(files.keys()).is_equal([ArtGen.sheet_path(model)])
	var text: String = files[ArtGen.sheet_path(model)]
	assert_str(text).contains("png = true")
	assert_str(text).contains('icon = "res://assets/art/iso/icons/item_headquarters.png"')
	var sheet: IsoSheetDef = IsoSheetDef.new()
	sheet.art_id = model.art_id
	sheet.faction = model.faction
	sheet.category = model.category
	sheet.parts = PackedStringArray(["hull"])
	sheet.png = true
	assert_str(sheet.path(&"hull", -1)).ends_with("/fossil/bld/headquarters_hull.png")


func test_an_id_that_is_not_owned_is_written_as_before() -> void:
	var model: ArtModel = load(NOT_OWNED) as ArtModel
	var files: Dictionary[String, String] = ArtGen.build(model, PackedStringArray())
	assert_bool(files.has(ArtGen.frame_path(model, &"hull", -1))).is_true()
	assert_bool(files.has(ArtGen.icon_path(model))).is_true()
	assert_str(files[ArtGen.sheet_path(model)]).not_contains("png = ")
	assert_str(ArtGen.icon_path(model)).ends_with(".svg")
	assert_array(ArtGen.stale(files)).is_empty()
