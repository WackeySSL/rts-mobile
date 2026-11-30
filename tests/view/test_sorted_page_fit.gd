extends GdUnitTestSuite
## The sorted page's fit at bake scale 1.0 with P689b's relief band (ADR 0055 section 9, P687c):
## the cross-faction page's frames (`IsoAtlas.planned_page`, the committed sheets and the neutral
## one, as `test_iso_atlas_budget.gd` counts them) plus a band of 640 rows (P742; 768 before
## the lit-only band) stay inside the 3584 budget. A row that adds to the sorted page (the unit
## marker, P687d's lifted shadows) starts from these numbers; ADR 0055's P687c notes hold their
## measurements.

const BAND_640: int = 640  ## The relief band's cap after P742 (`IsoAtlas.WALL_BAND_ROWS_MAX`).
const BUDGET_PX: int = 3584  ## 7/8 of the 4096 px page (ADR 0027 section 4).
const CROSS_FRAMES: int = 2857  ## `test_iso_atlas_budget.gd`'s TODAY_CROSS.


func test_the_cross_faction_page_fits_with_a_640_row_band() -> void:
	var sheets: Array[IsoSheetDef] = IsoAtlas.load_sheets()
	var neutral: IsoSheetDef = IsoAtlas.load_neutral_sheet(IsoAtlas.NEUTRAL_SHEET)
	assert_object(neutral).is_not_null()
	sheets.append(neutral)
	var frames: int = IsoAtlas.planned_page(sheets, _cross_players(), 1.0).y
	print("P687c page fit: frames %d + band %d = %d" % [frames, BAND_640, frames + BAND_640])
	assert_int(frames).is_equal(CROSS_FRAMES)
	assert_int(frames + BAND_640).is_equal(3497)
	assert_int(frames + BAND_640).is_less_equal(BUDGET_PX)


func _cross_players() -> Array[IsoPlayerArt]:
	var players: Array[IsoPlayerArt] = []
	for faction: StringName in [&"fossil", &"renew"]:
		var key: PackedStringArray = (
			(load(WorldSort.FACTION_FILE % faction) as FactionDef).key_triad
		)
		players.append(IsoPlayerArt.make(faction, key, key))
	return players
