extends GdUnitTestSuite
## The ids the pre-render owns (ADR 0053 section 5, plan P644a2): for such an id `ArtGen.build`
## writes only the sheet, with `png` set and `.png` frame and card paths, and no SVG frame or card;
## every other id is written as before. The pre-render owns the six Ironward 3x3 buildings (P644d)
## and the Facet 3x3 buildings (P645a, P645b), the five Ironward 2x2 buildings (P646a) and the five
## Facet 2x2 buildings (P647a), and the four 1x1 head buildings (P646b, P647b): every building.

const MODEL: String = "res://assets/art/models/fossil/headquarters.tres"
const NOT_OWNED: String = "res://assets/art/models/fossil/light_tank.tres"  ## A unit, still SVG.


func test_the_pre_render_owns_the_ironward_3x3_buildings_and_the_facet_headquarters() -> void:
	assert_bool(ResourceLoader.exists(OwnedIds.PATH)).is_true()
	assert_array(Array(OwnedIds.read())).contains_exactly(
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
	assert_bool(ArtGen.owned(&"headquarters")).is_true()
	assert_bool(ArtGen.owned(&"renew_hq")).is_true()
	assert_bool(ArtGen.owned(&"renew_refinery")).is_true()
	assert_bool(ArtGen.owned(&"renew_factory")).is_true()
	for id: StringName in [&"renew_airfield", &"renew_space", &"renew_strike"]:
		assert_bool(ArtGen.owned(id)).is_true()
	for id: StringName in [&"barracks", &"power_plant", &"fossil_engineering", &"fossil_radar"]:
		assert_bool(ArtGen.owned(id)).is_true()
	assert_bool(ArtGen.owned(&"fossil_weld_shed")).is_true()
	for id: StringName in [
		&"renew_barracks", &"renew_power", &"renew_engineering", &"renew_radar", &"renew_drone_dock"
	]:
		assert_bool(ArtGen.owned(id)).is_true()
	for id: StringName in [&"renew_defence", &"renew_aa"]:
		assert_bool(ArtGen.owned(id)).is_true()
	assert_bool(ArtGen.owned(&"light_tank")).is_false()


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
	assert_bool(files.has(ArtGen.frame_path(model, &"hull", 0))).is_true()
	assert_bool(files.has(ArtGen.icon_path(model))).is_true()
	assert_str(files[ArtGen.sheet_path(model)]).not_contains("png = ")
	assert_str(ArtGen.icon_path(model)).ends_with(".svg")
	assert_array(ArtGen.stale(files)).is_empty()


## The caller's list names every path, not the global `owned.tres` (s4's finding): `build` with an
## empty list writes SVG under `.svg` keys for every id the pre-render owns, too, and an explicit
## `png` wins over `owned` in `frame_path`, `icon_path` and `ArtSheet.of`.
func test_the_callers_list_names_the_paths_not_the_global_one() -> void:
	var models: Array[ArtModel] = [load(MODEL) as ArtModel]
	for path: String in ArtGen.model_paths():
		var model: ArtModel = load(path) as ArtModel
		if ArtGen.owned(model.art_id):
			models.append(model)
	for model: ArtModel in models:
		var files: Dictionary[String, String] = ArtGen.build(model, PackedStringArray())
		for path: String in files:
			assert_bool(path.ends_with(".png")).override_failure_message(path).is_false()
		assert_str(files[ArtGen.sheet_path(model)]).not_contains("png = ")
	var hq: ArtModel = models[0]
	assert_str(ArtGen.frame_path(hq, &"hull", -1, -1, true)).ends_with("_hull.png")
	assert_str(ArtGen.icon_path(hq, true)).ends_with(".png")
	var sheet: IsoSheetDef = ArtSheet.of(hq, ArtGen.all_shots(hq), true)
	assert_bool(sheet.png).is_true()
	assert_str(sheet.icon).ends_with("item_headquarters.png")
