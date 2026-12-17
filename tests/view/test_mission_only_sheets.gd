extends GdUnitTestSuite
## Mission-only sheets (P728's captives, ADR 0056 section 18): `IsoAtlas` leaves them off every
## page unless the build's `include` names them, so a skirmish's sorted page is main's; an included
## captive packs like any squad (every direction, its walk and idle frames, one slot for every
## player because it carries no team colour); a mission page with the captives and main's relief
## band (402 rows lit only, P742 and P688c) fits the budget; and a band at the cap (640, P742) is
## over it when stacked (P744 needs less) and reports it, keeping its scale and every frame. Since
## P857's Spudder joined P858's Hubcar the cap case is 2967 + 640 = 3607 > 3584; P743's guard
## (`test_page_classes.gd`) decides, not the cap (lead 2026-11-30).

const AtlasCache: GDScript = preload("res://tests/ui/support/atlas_cache.gd")
const CAPTIVES: Array[StringName] = [&"ironward_crew", &"facet_engineers"]
const NIGHT_CREW: String = "res://data/scenarios/mission_c1m2.tres"
const SKIRMISH: String = "res://data/scenarios/skirmish_heron_fords.tres"
const TUTORIAL: String = "res://data/scenarios/tutorial_basics.tres"
## The cross page of the index and the neutral sheet, no captive and no select sheet (the whole
## match class, select sheet included, is `test_page_classes.gd`'s FLAT_CROSS): main's 2756 and
## P858's Hubcar (+35) and P857's Spudder (+94), P798's Motor Hall door (+5), P818's Salt Hall (+6),
## P799b's Heavy Yard door (+4), P864's brace frames (+17), P809a's Heavy Yard east door (+1),
## P809b's Motor Hall east door (+43: a shelf falls a row).
## 2965 before row 98; 2967 before P646b; 2976 before P645b; 2961 before P805.
## 2700 before P647a's Facet 2x2 buildings.
## 2623 before P647b's Facet 1x1 head buildings (`head_dmg2` frames).
## Row 114c: 2724 + 24 (the Ironward heads' `head_dmg2` frames).
## P803: 2748 + 2 (the Salt Hall's dock arm). P807: + 3 (both refineries' east arms).
const CROSS_FRAMES: int = 2753
const FLARE_GREEN: String = "#39BF5D"
const BAND_ROWS: int = 640  ## `IsoAtlas.WALL_BAND_ROWS_MAX` (lit only, P742).
## The lit-only band with the four corners n, e, w, s (404) and P656h's blend variants.
## Row 254: the crests' taller head and shadow pieces (468 before).
const MAIN_BAND_ROWS: int = 486  # B21 (the ramps' back wall pieces). Before: 440.
## The cross-faction sorted page with the captives and main's band: 2974 frames + 440, measured
## (2968 + 440 = 3408 before P818's Salt Hall; 2967 + 440 = 3407 before P798's Motor Hall door;
## 2910 + 440 = 3350 before P857's Spudder; 2847 + 402 = 3249 before P858's Hubcar).
## Re-pinned for B21 (the ramps' back wall pieces, one layout since P744). Before: 3359.
## 3384 before P809b's east door, 3375 before P809a's; 3351 before P864; 3419 before P744's joint
## layout.
## With P687d's sorted shadows (a band bakes them); 3395 before P687d, 3404 before P645b.
## 3196 before P647b's Facet 1x1 head buildings; 3287 before P687e's blobs; 3274 before P647a; 3503
## before row 98; 3504 before P646b. Row 114c (the Ironward heads' `head_dmg2` frames): 3293
## before it.
## P803 (the Salt Hall's dock arm): 3328 before it. P807 (both east arms): 3329 before it.
const MISSION_PAGE_ROWS: int = 3387


func test_only_the_captive_sheets_are_mission_only() -> void:
	for sheet: IsoSheetDef in IsoAtlas.load_sheets():
		assert_bool(sheet.mission_only).is_equal(sheet.art_id in CAPTIVES)


func test_a_default_build_carries_no_captive_frame() -> void:
	var crew: IsoSheetDef = _sheet(&"ironward_crew")
	var other: IsoSheetDef = _first_other(&"fossil")
	var atlas: IsoAtlas = IsoAtlas.build([crew, other], [_player(&"fossil", 0)], 1.0)
	assert_int(atlas.base(other.art_id, &"hull", 0)).is_not_equal(-1)
	for dir: int in crew.directions(&"hull"):
		assert_int(atlas.base(&"ironward_crew", &"hull", dir)).is_equal(-1)
	assert_bool(atlas.over_budget()).is_false()


func test_the_default_cross_page_is_mains() -> void:
	var sheets: Array[IsoSheetDef] = _cross_sheets()
	assert_int(IsoAtlas.planned_page(sheets, _cross_players(), 1.0).y).is_equal(CROSS_FRAMES)


func test_an_included_captive_packs_every_direction_and_frame_in_one_slot_for_all() -> void:
	for id: StringName in CAPTIVES:
		var sheet: IsoSheetDef = _sheet(id)
		var players: Array[IsoPlayerArt] = [_player(sheet.faction, 0), _player(sheet.faction, 5)]
		var atlas: IsoAtlas = IsoAtlas.build(
			[sheet], players, 1.0, false, Callable(), {}, 0, Callable(), [id] as Array[StringName]
		)
		assert_bool(atlas.is_empty()).is_false()
		for part_name: String in sheet.parts:
			var part: StringName = StringName(part_name)
			var dirs: PackedInt32Array = sheet.directions(part)
			assert_int(dirs.size()).is_equal(8)
			for dir: int in dirs:
				var base: int = atlas.base(id, part, dir)
				assert_int(atlas.frame_count_at(base)).is_equal(maxi(sheet.frame_count(part), 1))
				for frame: int in atlas.frame_count_at(base):
					var region: Rect2i = atlas.frame_region(base, frame)
					assert_bool(region.has_area()).is_true()
					# No key colour: both players share the slot.
					assert_object(atlas.frame_region(atlas.base(id, part, dir, 1), frame)).is_equal(
						region
					)
		assert_int(sheet.frame_count(&"walk")).is_equal(4)
		assert_int(sheet.frame_count(&"idle")).is_equal(2)


func test_every_captive_frame_is_flare_green_and_no_triad_recolours_it() -> void:
	for id: StringName in CAPTIVES:
		var sheet: IsoSheetDef = _sheet(id)
		for part_name: String in sheet.parts:
			var part: StringName = StringName(part_name)
			if part == &"shadow":
				continue
			for dir: int in sheet.directions(part):
				for frame: int in maxi(sheet.frame_count(part), 1):
					var text: String = IsoAtlas.read_text(sheet.path(part, dir, frame))
					assert_str(text).contains(FLARE_GREEN)
					for triad: int in WorldSort.TRIADS.size():
						assert_str(_player(sheet.faction, triad).recolour(text)).is_equal(text)


func test_a_mission_page_with_the_captives_and_a_band_at_the_cap_reports_its_budget_and_keeps_all(
) -> void:
	var sheets: Array[IsoSheetDef] = _cross_sheets()
	var players: Array[IsoPlayerArt] = _cross_players()
	var frames: int = IsoAtlas.planned_page(sheets, players, 1.0, Callable(), 0, CAPTIVES).y
	assert_int(frames).is_greater(CROSS_FRAMES)
	# A build with a band also bakes the sorted shadows (P687d): the frames it bounds the page by are
	# planned with a one-texel band, which brings them in and adds at most a shelf of 3 rows.
	var tiny: Dictionary[StringName, Image] = {&"t": Image.create(1, 1, false, Image.FORMAT_RGBA8)}
	var with_shadows: int = (
		IsoAtlas
		. planned_page(sheets, players, 1.0, Callable(), 0, CAPTIVES, IsoAtlas.wall_band(tiny))
		. y
	)
	# Stacked under the shelves the cap was over the budget (3607 > 3584 with both HQ vehicles) until
	# row 98's trim (3424); in one layout (P744) the page is what the skyline makes of it and
	# `over_budget` says which side.
	assert_int(frames + BAND_ROWS).is_less_equal(IsoAtlas.PAGE_BUDGET_PX)
	var walls: Dictionary[StringName, Image] = {
		&"band":
		Image.create(
			IsoAtlas.PAGE_MAX_PX - 2 * RuntimeAtlas.GUTTER_PX,
			BAND_ROWS - 2 * RuntimeAtlas.GUTTER_PX,
			false,
			Image.FORMAT_RGBA8
		)
	}
	assert_int(IsoAtlas.band_rows(IsoAtlas.wall_band(walls))).is_equal(BAND_ROWS)
	var atlas: IsoAtlas = IsoAtlas.build(
		sheets, players, 1.0, false, Callable(), walls, 0, Callable(), CAPTIVES
	)
	assert_bool(atlas.over_budget()).is_equal(atlas.page_px().y > IsoAtlas.PAGE_BUDGET_PX)
	assert_int(atlas.page_px().y).is_less_equal(with_shadows + BAND_ROWS)
	# Reported, not clipped: the bake keeps its scale and the band, and every captive frame is on
	# the page.
	assert_float(atlas.bake_scale()).is_equal(1.0)
	assert_int(atlas.wall_band_rows()).is_equal(BAND_ROWS)
	var page: Rect2i = Rect2i(Vector2i.ZERO, atlas.page_px())
	for id: StringName in CAPTIVES:
		var player: int = 0 if _sheet(id).faction == &"fossil" else 1
		for dir: int in _sheet(id).directions(&"walk"):
			var base: int = atlas.base(id, &"walk", dir, player)
			for frame: int in atlas.frame_count_at(base):
				assert_bool(page.encloses(atlas.frame_region(base, frame))).is_true()


## The battle's own bake (B34): `WorldSort.bake` includes the captive sheets the scenario's types
## wear, so Night Crew's Pump Crew are on its page and drawn; no other captive is.
func test_the_world_sort_bakes_a_missions_own_captives() -> void:
	var atlas: IsoAtlas = _baked(NIGHT_CREW)
	for dir: int in _sheet(&"ironward_crew").directions(&"hull"):
		assert_int(atlas.base(&"ironward_crew", &"hull", dir)).is_not_equal(-1)
		assert_int(atlas.base(&"facet_engineers", &"hull", dir)).is_equal(-1)
	assert_array(WorldSort.mission_only_ids(IsoAtlas.load_sheets())).is_equal(
		[&"facet_engineers", &"ironward_crew"]
	)


## Open the Yard's Line Crew (P730) bake the same way, and Night Crew's do not.
func test_open_the_yard_bakes_its_line_crew() -> void:
	var atlas: IsoAtlas = _baked("res://data/scenarios/mission_c2m2.tres")
	for dir: int in _sheet(&"facet_engineers").directions(&"hull"):
		assert_int(atlas.base(&"facet_engineers", &"hull", dir)).is_not_equal(-1)
		assert_int(atlas.base(&"ironward_crew", &"hull", dir)).is_equal(-1)


## A skirmish and the tutorial register no captive type, so their pages carry none.
func test_a_skirmish_and_the_tutorial_bake_no_captive() -> void:
	for path: String in [SKIRMISH, TUTORIAL]:
		var atlas: IsoAtlas = _baked(path)
		for id: StringName in CAPTIVES:
			assert_int(atlas.base(id, &"hull", 0)).override_failure_message(path).is_equal(-1)


## Through the shared cache (`WorldSort.bake_through`, B17): a skirmish baked first is not handed
## back for the mission; the mission is a new bake that holds its captives, and its key names them.
func test_a_mission_after_a_skirmish_is_a_new_bake_through_the_cache() -> void:
	var cache: RefCounted = AtlasCache.new()
	WorldSort.bake_through = cache.through
	var skirmish: WorldSort = _sort()
	var first: IsoAtlas = skirmish.bake(load(SKIRMISH) as ScenarioDef)
	var mission: WorldSort = _sort()
	var second: IsoAtlas = mission.bake(load(NIGHT_CREW) as ScenarioDef)
	WorldSort.bake_through = Callable()
	assert_object(second).is_not_same(first)
	assert_int(cache.bakes).is_equal(2)
	assert_int(second.base(&"ironward_crew", &"hull", 0)).is_not_equal(-1)
	assert_str(mission._cache_key()).contains('include [&"ironward_crew"]')
	assert_str(skirmish._cache_key()).contains("include []")


func after_test() -> void:
	WorldSort.bake_through = Callable()


func _sort() -> WorldSort:
	var sort: WorldSort = auto_free(WorldSort.new())
	add_child(sort)
	return sort


func _baked(path: String) -> IsoAtlas:
	return _sort().bake(load(path) as ScenarioDef)


func _sheet(id: StringName) -> IsoSheetDef:
	for sheet: IsoSheetDef in IsoAtlas.load_sheets():
		if sheet.art_id == id:
			return sheet
	return null


func _first_other(faction: StringName) -> IsoSheetDef:
	for sheet: IsoSheetDef in IsoAtlas.load_sheets():
		if (
			sheet.faction == faction
			and sheet.category == &"inf"
			and not sheet.mission_only
			and not sheet.flies()
		):  # A drone squad (P266) is on page 2, not the sorted page.
			return sheet
	return null


func _cross_sheets() -> Array[IsoSheetDef]:
	var sheets: Array[IsoSheetDef] = IsoAtlas.load_sheets()
	sheets.append(IsoAtlas.load_neutral_sheet(IsoAtlas.NEUTRAL_SHEET))
	return sheets


func _player(faction: StringName, triad: int) -> IsoPlayerArt:
	return IsoPlayerArt.make(faction, _key(faction), PackedStringArray(WorldSort.TRIADS[triad]))


func _key(faction: StringName) -> PackedStringArray:
	return (load(WorldSort.FACTION_FILE % faction) as FactionDef).key_triad


func _cross_players() -> Array[IsoPlayerArt]:
	var players: Array[IsoPlayerArt] = []
	for faction: StringName in [&"fossil", &"renew"]:
		players.append(IsoPlayerArt.make(faction, _key(faction), _key(faction)))
	return players


func test_a_mission_page_with_the_captives_and_mains_band_fits_the_budget() -> void:
	var sheets: Array[IsoSheetDef] = _cross_sheets()
	var players: Array[IsoPlayerArt] = _cross_players()
	var layer: WallLayer = auto_free(WallLayer.new())
	var walls: Dictionary[StringName, Image] = layer.load_pieces(&"")
	var rows: int = IsoAtlas.band_rows(IsoAtlas.wall_band(walls))
	var atlas: IsoAtlas = IsoAtlas.build(
		sheets, players, 1.0, false, Callable(), walls, 0, Callable(), CAPTIVES
	)
	print("P728 mission page: band %d, page %d" % [rows, atlas.page_px().y])
	assert_int(rows).is_equal(MAIN_BAND_ROWS)
	assert_int(atlas.page_px().y).is_equal(MISSION_PAGE_ROWS)
	assert_int(atlas.page_px().y).is_less_equal(IsoAtlas.PAGE_BUDGET_PX)
	assert_bool(atlas.over_budget()).is_false()
	assert_float(atlas.bake_scale()).is_equal(1.0)
