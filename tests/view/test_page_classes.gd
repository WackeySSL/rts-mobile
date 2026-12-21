extends GdUnitTestSuite
## The sorted page per match class (plan 2026-11-29-atlas-budget, P743), headless: frames by
## `IsoAtlas.planned_page`, the relief band by `IsoAtlas.band_rows`; nothing is rasterised but the
## sorted shadows' boxes and, on relief pages, the blobs' building shadows (P687e). A class's
## frames are what `WorldSort.bake` bakes for it: the sheets of `WorldSort.art_ids` (the spawns, the
## roster and the factions' rosters), the neutral damage sheet and the select sheet, for
## `WorldSort.player_arts`. Each class is pinned for the cross pair and both mirrors (Kestrel
## Flats' three skirmishes) and kept inside `PageBudget.ROWS` with `OTHER_TRIADS_ROWS` to spare:
##  - flat skirmish: the frames, no band;
##  - relief skirmish: the frames and the band `WallLayer.load_pieces` builds, for the standard kit
##    and every look that ships a kit of its own (none yet);
##  - mission: until the first mission scenario exists, every sheet (`mission_only` too, P728's
##    captives) and the band, for the cross pair.
## A row that adds to the sorted page moves a pin here, and the margin it leaves is in the failure.
## The guard is the real band of each kit, not a cap constant (the plan's (b) and (c)): each relief
## class also pins its **kit growth room**, `PageBudget.ROWS - OTHER_TRIADS_ROWS - page + band`, how
## far a kit's lit band may grow before that class needs the reserve. Frames and band share one
## layout (P744: `RuntimeAtlas.joint_layout`), so a page is less than its frames plus its band.
## Each room is held at least 64 rows over today's real band, so the day a class comes within 64
## rows of the budget the test says so.
## A relief class also bakes the ground rigs' sorted shadows (P687d, ADR 0055: part factor 0.375,
## 8 directions, trimmed), so its page is pinned with them and fails with its row count when a
## later row eats the margin. Only the hypothetical every-sheet mission class takes a lower kit-room
## floor (`ROOM_MISSION_CROSS`, see there); every shipped mission still clears the P744 floor.

const CROSS: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const MIRROR_DERRICK: String = "res://data/scenarios/skirmish_kestrel_flats_fossil_mirror.tres"
const MIRROR_LUMEN: String = "res://data/scenarios/skirmish_kestrel_flats_renew_mirror.tres"
const LOOKS_ROOT: String = "res://assets/art/terrain/looks"
## The frames of each class at bake scale 1.0, measured on this tree. P859 rosters both HQ vehicles:
## cross 2768 + 124, Derrick mirror 2722 + 190 (two keyed players), Lumen mirror 2621 + 95. P798's
## Motor Hall door: cross + 3, Lumen mirror + 2; P818's Salt Hall: cross + 6, Lumen mirror + 7;
## P799b's Heavy Yard door: cross + 3, Derrick mirror + 7; P864's brace frames (on P744's joint
## layout): cross + 57, Derrick mirror + 20, Lumen mirror + 11; P809a's Heavy Yard east door:
## cross + 2, Derrick mirror + 14; P809b's Motor Hall east door: cross + 6, Lumen mirror + 4;
## P645a's Assembly Hall (the PNG renew_factory, its six door frames): Lumen mirror + 44.
## Row 98: the pre-rendered loops and doors trimmed frame by frame; 2974 before it.
## P647a: the Facet 2x2 buildings as PNG frames, 2710 before it.
## P647b: the Facet 1x1 head buildings as PNG frames with `head_dmg2`, 2632 before it.
## Row 114c: +52 (the Ironward heads' `head_dmg2` frames, keyed per player), 2732 before it.
## P803: +7 (the Salt Hall's dock arm), 2784 before it.
## 2791 before P807's east arms; 2978 before P646b; 2981 before P645b's grounded buildings.
const FLAT_CROSS: int = 2796
## P644d's PNG 3x3s and P859's Spudder (test_iso_atlas_budget's TODAY_MIRROR_DERRICK).
## Row 114c: +86 (the Ironward heads' `head_dmg2` frames), 2671 before it.
## 2757 before P807; 3015 before row 98; 3016 before P646b; 3007 before P646a.
const FLAT_MIRROR_DERRICK: int = 2762
## 2855 before row 98; 2784 before P645b (+71); 2740 before P645a's renew_factory.
## 2705 before P647a's Facet 2x2 buildings.
## 2514 before P647b's Facet 1x1 head buildings.
## 2710 before P803's Salt Hall dock arm.
const FLAT_MIRROR_LUMEN: int = 2722  ## 2712 before P807's east arm.
## The standard kit's lit-only band: P742's 368, 402 with P688c's 34 ramp pieces, 404 with P688d's
## four back-corner pieces, 440 with P656h's blend variants (measured; the cap is 640).
## Row 254: the crests' 28 rows of head and their 12 shadow pieces grow the band by 22 rows and
## every relief and mission page with it (pages 3280 / 3214 / 3209 and rooms 732 / 798 / 803 / 628
## before); every page still leaves `PageBudget.OTHER_TRIADS_ROWS` and every room the P744 floor.
const BAND_STANDARD: int = 490  # Re-pinned for B21 (the ramps' back wall pieces). Before: 440.
## Curlew Crags' ridge look: its own raised rock and props, no relief piece (ADR 0053 §7, P656c2b).
const BAND_CRAGS: int = 464
## The relief pages of the cross pair and both mirrors on the standard kit, the sorted shadows
## (P687d) with them: 3314, 3385 and 3323 before P687d; at factor 0.5 they were 3499, 3476 and 3421,
## and the crags look's cross 3534, too near the budget (the class table in P687d's PR).
## With P687e's blobs (three, one per footprint) on the sorted page. Cross: 3226 before P687e,
## 3084 before P647b, 3199 before P647a, 3425 before row 98, 3422 before P646b. Derrick mirror:
## 3117 before P687e, 3437 before row 98, 3448 before P646b. Lumen mirror: 3189 before P687e,
## 2994 before P647b, 3191 before P647a, 3367 before row 98.
## Row 114c (the Ironward heads' `head_dmg2` frames): cross 3239 and Derrick mirror 3126 before it.
## P803 (the Salt Hall's dock arm): cross 3271 and Lumen mirror 3194 before it.
## P807 (both refineries' east arms): cross 3274, Derrick mirror 3210, Lumen mirror 3201 before it.
const RELIEF_CROSS: int = 3337
const RELIEF_MIRROR_DERRICK: int = 3277
const RELIEF_MIRROR_LUMEN: int = 3266
## What the sorted shadows (P687d) add over a relief page's bound of frames + band: their cells
## fill the shelves the band leaves, so the most measured is 44 (Lumen mirror, crags look); with
## P687e's blobs 39 (cross, standard look).
## 54 since row 254 (48 before): the crests' 76-row pieces fill the Lumen mirror's last shelf 6
## rows less tightly; the page still leaves 318 rows under the budget.
const SORTED_SHADOWS_OVER_BOUND: int = 54
## Every sheet, the captives with them, and the select sheet: 2887 + 31 for P858's
## Hubcar, + 93 for P857's Spudder, + 2 for P798's Motor Hall door, + 6 for P818's Salt Hall, + 7
## for P799b's door.
const MISSION_CROSS: int = 3026
## The kit growth room of each relief class (`_room`), measured on this tree with the frames and the
## band in one layout (P744); before it 643, 632, 819 and 525 (776, 822 and 923 before P859 rostered
## the HQ vehicles; 652 and 828 before P798's Motor Hall door; 649 and 826 before P818's Salt Hall).
## 702 before P809b's east door, 709 before P809a's; 705 before P864's brace frames; 695 before
## B21's band.
## 687 before P645a's renew_factory; 695 before P805.
## 587 before row 98; 590 before P646b; 698 before P687d's sorted shadows.
## 813 before P647a's Facet 2x2 buildings.
## 928 before P647b's Facet 1x1 head buildings; 786 before P687e's blobs.
## Row 114c: the Ironward heads' `head_dmg2` frames, 773 before it.
## P803: the Salt Hall's dock arm, 741 before it. P807's east arms: 738 before them.
const ROOM_RELIEF_CROSS: int = 697
## 658 before P805; 671 before P809a; 701 before P864; 692 before B21.
## 575 before row 98; 564 before P646b; 627 before P687d.
## 895 before P687e; row 114c (the Ironward heads' `head_dmg2` frames): 886 before it.
## P807's east arm: 802 before it.
const ROOM_RELIEF_MIRROR_DERRICK: int = 757
## 863 before P645a's renew_factory; 857 before P645a's renew_hq; 872 before P809b; 910 before
## P864; 860 before B21.
## 821 before P647a; 645 before row 98; 689 before P687d; 845 before P645b.
## 1018 before P647b's Facet 1x1 head buildings; 823 before P687e's blobs.
## 818 before P803's Salt Hall dock arm; 811 before P807's east arm.
const ROOM_RELIEF_MIRROR_LUMEN: int = 768
## 591 before P809b, 626 before P809a, 618 before B21, 625 before P864, 636 before #952.
## 577 before P645a's renew_factory; 579 before P805.
## P687d to P646b held this class to its measured room, under P744's floor (sorted shadows, then the
## Ironward heads' keyed PNG frames: 475); row 98's trim brings it back over the floor, so P744's
## floor holds for it again like every other class (lead, 2026-12-08).
## 733 before P647a; 475 before row 98; 505 before P646b; 587 before P687d.
## 828 before P647b's Facet 1x1 head buildings; 704 before P687e's blobs.
## Row 114c: the Ironward heads' `head_dmg2` frames, 698 before it; the floor is 532.
## P803: the Salt Hall's dock arm, 637 before it. P807's east arms: 633 before them.
const ROOM_MISSION_CROSS: int = 618
## Art drawn ahead of its data row: the sheet exists, the type joins a roster later. Empty again
## when that row lands.
const AWAITING_ROSTER: Dictionary[StringName, String] = {}  ## Empty since P859.
const P744_TRIGGER_ROWS: int = 64  ## Plan row P744: a class within 64 rows of the budget.


func test_the_flat_skirmish_pages_are_pinned_and_inside_the_budget() -> void:
	for case: Array in _skirmishes():
		var frames: int = _frames(load(case[0]) as ScenarioDef, false)
		_assert_class("flat %s" % case[2], frames, case[1])


func test_the_relief_skirmish_pages_hold_the_band_of_every_kit_inside_the_budget() -> void:
	var looks: Array[StringName] = [&""]
	looks.append_array(_looks_with_a_kit())
	for look: StringName in looks:
		var band: int = _band_rows(look)
		if look == &"":
			assert_int(band).is_equal(BAND_STANDARD)
		if look == &"crags":
			assert_int(band).is_equal(BAND_CRAGS)
		assert_int(band).is_between(1, IsoAtlas.WALL_BAND_ROWS_MAX)
		for case: Array in _skirmishes():
			var page: int = _frames(load(case[0]) as ScenarioDef, false, _band(look))
			# One layout (P744): the band fills the last shelf, so the page is at most frames + band.
			assert_int(page).is_less_equal(case[1] + band + SORTED_SHADOWS_OVER_BOUND)
			var pinned: int = case[3] if look == &"" else -1
			_assert_class("relief %s, look '%s'" % [case[2], look], page, pinned)


func test_the_mission_page_holds_every_sheet_and_the_band_inside_the_budget() -> void:
	var page: int = _frames(load(CROSS) as ScenarioDef, true, _band(&""))
	assert_int(page).is_less_equal(MISSION_CROSS + BAND_STANDARD + SORTED_SHADOWS_OVER_BOUND)
	_assert_class("mission cross", page, -1)


## B35: every shipped mission bakes its own page the way `WorldSort.bake` does, its captives
## (`include`) and the sheets of its neutral vehicles (`cross_players`, B36's grey arts) with them,
## and that page with today's band stays inside the budget.
func test_every_mission_page_with_its_neutral_vehicles_fits_the_budget() -> void:
	for file: String in DirAccess.get_files_at("res://data/scenarios"):
		if not file.begins_with("mission_") or not file.ends_with(".tres"):
			continue
		var scenario: ScenarioDef = load("res://data/scenarios/" + file) as ScenarioDef
		var ids: Dictionary[StringName, bool] = WorldSort.art_ids(scenario)
		var sheets: Array[IsoSheetDef] = []
		for sheet: IsoSheetDef in IsoAtlas.load_sheets():
			if ids.has(sheet.art_id):
				sheets.append(sheet)
		var players: Array[IsoPlayerArt] = WorldSort.player_arts(scenario, sheets)
		var include: Array[StringName] = WorldSort.mission_only_ids(sheets)
		var cross: Dictionary[StringName, PackedInt32Array] = WorldSort.cross_players(
			scenario, players.size(), sheets
		)
		# The grey arts of its neutrals (B36), after the owners', as `WorldSort.bake` lays them.
		players.append_array(WorldSort.neutral_arts(WorldSort.neutral_factions(scenario, sheets)))
		for path: String in [IsoAtlas.NEUTRAL_SHEET, IsoAtlas.MARK_SHEET]:
			sheets.append(IsoAtlas.load_neutral_sheet(path))
		var page: Vector2i = IsoAtlas.planned_page(
			sheets, players, 1.0, Callable(), IsoAtlas.PAGE_SORTED, include, _band(&""), cross
		)
		_assert_class("mission %s %s" % [file.get_basename(), cross.keys()], page.y, -1)
		var room: int = _room(page.y)  # P744's floor holds for every shipped mission (P687d).
		(
			assert_int(room)
			. override_failure_message(
				"%s: a kit may grow to %d rows, under %d" % [file, room, _p744_floor()]
			)
			. is_greater_equal(_p744_floor())
		)


func test_every_relief_class_leaves_a_kit_room_of_todays_band_plus_the_p744_trigger() -> void:
	var rooms: Array[Array] = [
		["relief cross", _joint(CROSS, false), ROOM_RELIEF_CROSS],
		["relief Derrick mirror", _joint(MIRROR_DERRICK, false), ROOM_RELIEF_MIRROR_DERRICK],
		["relief Lumen mirror", _joint(MIRROR_LUMEN, false), ROOM_RELIEF_MIRROR_LUMEN],
		["mission cross", _joint(CROSS, true), ROOM_MISSION_CROSS],
	]
	for case: Array in rooms:
		var floor_rows: int = _p744_floor()  # Every class again since row 98 (P687d had an exception).
		var room: int = _room(case[1])
		print("P743 kit room %s: %d rows (today's band %d)" % [case[0], room, BAND_STANDARD])
		assert_int(room).override_failure_message("%s: room %d" % [case[0], room]).is_equal(case[2])
		(
			assert_int(room)
			. override_failure_message(
				(
					"%s: a kit may grow to %d rows, under %d (P744's trigger)"
					% [case[0], room, floor_rows]
				)
			)
			. is_greater_equal(floor_rows)
		)


func test_only_a_mission_only_sheet_stands_outside_every_faction_roster() -> void:
	var rostered: Dictionary[StringName, bool] = {}
	for faction: StringName in [&"fossil", &"renew"]:
		for unit: UnitDef in (load(WorldSort.FACTION_FILE % faction) as FactionDef).roster:
			rostered[unit.type_id] = true
	for sheet: IsoSheetDef in IsoAtlas.load_sheets():
		if AWAITING_ROSTER.has(sheet.art_id):
			(
				assert_bool(rostered.has(sheet.art_id))
				. override_failure_message(
					"%s is rostered now: drop it from AWAITING_ROSTER" % sheet.art_id
				)
				. is_false()
			)
			continue
		(
			assert_bool(rostered.has(sheet.art_id))
			. override_failure_message("%s: mission_only %s" % [sheet.art_id, sheet.mission_only])
			. is_equal(not sheet.mission_only)
		)


## [scenario path, pinned frames, name, pinned relief page] of the cross pair and both mirrors.
func _skirmishes() -> Array[Array]:
	return [
		[CROSS, FLAT_CROSS, "cross", RELIEF_CROSS],
		[MIRROR_DERRICK, FLAT_MIRROR_DERRICK, "Derrick mirror", RELIEF_MIRROR_DERRICK],
		[MIRROR_LUMEN, FLAT_MIRROR_LUMEN, "Lumen mirror", RELIEF_MIRROR_LUMEN],
	]


## The sorted page's frames of what `WorldSort.bake` bakes for `scenario`; with `mission`, every
## sheet of the index instead of the scenario's, the mission-only ones included.
func _frames(scenario: ScenarioDef, mission: bool, band: Dictionary[StringName, Image] = {}) -> int:
	var ids: Dictionary[StringName, bool] = WorldSort.art_ids(scenario)
	var sheets: Array[IsoSheetDef] = []
	var include: Array[StringName] = []
	for sheet: IsoSheetDef in IsoAtlas.load_sheets():
		if mission or ids.has(sheet.art_id):
			sheets.append(sheet)
		if mission and sheet.mission_only:
			include.append(sheet.art_id)
	var players: Array[IsoPlayerArt] = WorldSort.player_arts(scenario, sheets)
	for path: String in [IsoAtlas.NEUTRAL_SHEET, IsoAtlas.MARK_SHEET]:
		var neutral: IsoSheetDef = IsoAtlas.load_neutral_sheet(path)
		assert_object(neutral).is_not_null()
		sheets.append(neutral)
	var page: Vector2i = IsoAtlas.planned_page(
		sheets, players, 1.0, Callable(), IsoAtlas.PAGE_SORTED, include, band
	)
	return page.y


## The lit-only band of `look`'s pieces (`WallLayer.load_pieces`).
func _band(look: StringName) -> Dictionary[StringName, Image]:
	var layer: WallLayer = auto_free(WallLayer.new())
	return IsoAtlas.wall_band(layer.load_pieces(look))


## The rows of that band alone.
func _band_rows(look: StringName) -> int:
	return IsoAtlas.band_rows(_band(look))


## The looks with a `kit.tres` of their own (`WallLayer.LOOK_KIT_PATH`): heron and crags.
func _looks_with_a_kit() -> Array[StringName]:
	var looks: Array[StringName] = []
	for look: String in DirAccess.get_directories_at(LOOKS_ROOT):
		if ResourceLoader.exists(WallLayer.LOOK_KIT_PATH % look):
			looks.append(StringName(look))
	return looks


## `rows` equals `pinned` (unless -1) and stays `PageBudget.OTHER_TRIADS_ROWS` under the budget.
func _assert_class(name: String, rows: int, pinned: int) -> void:
	print("P743 page %s: %d rows, %d to spare" % [name, rows, PageBudget.ROWS - rows])
	if pinned >= 0:
		(
			assert_int(rows)
			. override_failure_message("%s: %d rows, pinned %d" % [name, rows, pinned])
			. is_equal(pinned)
		)
	(
		assert_int(rows + PageBudget.OTHER_TRIADS_ROWS)
		. override_failure_message(
			"%s: %d rows leave %d of %d" % [name, rows, PageBudget.ROWS - rows, PageBudget.ROWS]
		)
		. is_less_equal(PageBudget.ROWS)
	)


## The page rows of the frames and today's standard band in one layout (P744).
func _joint(path: String, mission: bool) -> int:
	return _frames(load(path) as ScenarioDef, mission, _band(&""))


## How far a kit's lit band may grow on a page of `joint` rows (frames and today's band in one
## layout) before the class needs the reserve: the rows left over, plus today's band.
func _room(joint: int) -> int:
	return PageBudget.ROWS - PageBudget.OTHER_TRIADS_ROWS - joint + BAND_STANDARD


## P744's kit-room floor: today's standard band plus its trigger.
func _p744_floor() -> int:
	return BAND_STANDARD + P744_TRIGGER_ROWS
