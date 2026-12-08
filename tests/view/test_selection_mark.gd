extends GdUnitTestSuite
## The selection mark (UF2; Michael picked option C, 2026-11-29): an L-tick at each corner of a 2:1
## ground diamond round each selected unit, four regions of the neutral select sheet on the sorted
## page. Per unit class at zoom 1.0 and at the farthest zoom 0.75 the diamond follows the class's
## drawn footprint and each tick shows the frame whose arm is nearest to `RingSize.TICK_SHARE` of
## the diamond's edge on the screen; a group spaced as in Michael's sheets keeps one mark per unit;
## selection toggles make no object; and the page with the select sheet and the largest relief
## band (its 640-row cap since P742) stays within the 3584-row budget on the cross-faction page.
## P744: the band shares the page, so the guard plans the frames and the cap band in one layout
## (`IsoAtlas.planned_page`'s `band`), not a shelf sum plus a constant.

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const ZOOMS: Array[float] = [1.0, 0.75]
## Both factions: squads (foot), light and heavy vehicles and the tankers.
const OWN: Array[String] = ["rifle_squad", "light_tank", "heavy_tank", "harvester"]
const OTHER: Array[String] = ["renew_rifle", "renew_scout", "renew_tank", "renew_tanker"]
## The page budget and the cross-faction page with the select sheet (`test_iso_atlas_budget.gd`'s
## TODAY_CROSS), and the largest relief band the lead plans for (ADR 0055 section 9).
const BUDGET_PX: int = PageBudget.ROWS
const BAND_ROWS: int = IsoAtlas.WALL_BAND_ROWS_MAX  ## The relief band's cap (640 since P742).
## The group of Michael's sheets (docs/proof/unit-marker on the shots branch), two tiles apart.
const SHEET_GROUP: Array[String] = [
	"rifle_squad", "rocket_squad", "light_tank", "heavy_tank", "artillery", "harvester"
]

var _runner: MatchRunner
var _camera: RtsCamera
var _layer: UnitLayer


func before_test() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))


func after_test() -> void:
	UiScale.clear_override()
	CommandQueue.clear()


func test_every_unit_class_of_both_factions_shows_its_mark_at_zoom_1_and_the_farthest() -> void:
	var spawns: Array[SpawnDef] = []
	for at: int in OWN.size():
		spawns.append(Rig.spawn(1, OWN[at], 4 + 4 * at, 4))
		spawns.append(Rig.spawn(2, OTHER[at], 4 + 4 * at, 12))
	_open(spawns)
	var snap: MatchSnapshot = _runner.snapshot
	_layer.set_selected(snap.unit_id)  # The layer marks any id it is given, the enemy's too.
	var sort: WorldSort = _layer.world_sort
	var page: Texture2D = sort.atlas.texture(IsoAtlas.PAGE_SORTED)
	for zoom: float in ZOOMS:
		_camera.zoom = Vector2(zoom, zoom)
		_layer._process(0.0)
		var unit: float = UiScale.base_px_per_dp() / zoom
		for row: int in snap.unit_count():
			var type_id: StringName = snap.type_ids[snap.type_index[row]]
			var why: String = "%s at zoom %s" % [type_id, zoom]
			var ring: UnitLayer.Ring = _layer.rig(row).get_node("Ring")
			assert_bool(ring.visible).override_failure_message(why).is_true()
			assert_float(ring.radius).override_failure_message(why).is_equal_approx(
				RingSize.semi_px(sort.sheet(type_id), unit), 0.001
			)
			var frame: int = RingSize.arm_frame(ring.radius, unit)
			assert_int(ring.frame).override_failure_message(why).is_equal(frame)
			# The arm on the screen is near the share of the edge it stands for (a frame per class).
			var want_dp: float = RingSize.TICK_SHARE * RingSize.EDGE_PER_SEMI * ring.radius / unit
			assert_float(RingSize.ARM_DP[frame]).override_failure_message(why).is_between(
				want_dp * 0.8, want_dp * 1.25
			)
			for corner: int in UnitLayer.Ring.CORNERS:
				var tick: Sprite2D = ring.ticks[corner]
				var part: StringName = RingSize.CORNER_PART[corner]
				var base: int = sort.neutral_base(part, snap.owner[row])
				assert_bool(tick.visible).override_failure_message(why).is_true()
				assert_object(tick.texture).override_failure_message(why).is_same(page)
				assert_that(tick.region_rect).override_failure_message(why).is_equal(
					Rect2(sort.atlas.frame_region(base, frame))
				)
	# A squad's mark is the smallest and a tanker's the largest, in each faction.
	for names: Array[String] in [OWN, OTHER]:
		var squad: float = _radius_of(StringName(names[0]))
		var heavy: float = _radius_of(StringName(names[2]))
		assert_float(heavy).is_greater(squad * 1.3)
		assert_float(_radius_of(StringName(names[3]))).is_greater_equal(heavy)


@warning_ignore("integer_division")
func test_a_group_spaced_as_in_the_sheets_keeps_one_mark_per_unit() -> void:
	# The group of Michael's sheets: two squads, a light and a heavy tank, an artillery piece and a
	# tanker, two rows of three, two tiles apart. No white tick of one unit touches a white tick of
	# another, so the group reads as six marks and not one shape.
	var group: Array[SpawnDef] = []
	for at: int in SHEET_GROUP.size():
		group.append(Rig.spawn(1, SHEET_GROUP[at], 6 + 2 * (at % 3), 6 + 2 * (at / 3)))
	_open(group)
	var snap: MatchSnapshot = _runner.snapshot
	_layer.set_selected(snap.unit_id)
	for zoom: float in ZOOMS:
		_camera.zoom = Vector2(zoom, zoom)
		_layer._process(0.0)
		var unit: float = UiScale.base_px_per_dp() / zoom
		var strokes: Array[Array] = []  # Per unit: its ticks' arms as world px segments.
		for row: int in snap.unit_count():
			strokes.append(_arms(_layer.rig(row), unit))
		# Two whites (2 dp each) with at least 1 dp of dark edge between them: centre lines over 3 dp
		# apart. At zoom 0.75 a heavy tank's and an artillery piece's parallel arms are 3.9 dp apart.
		var reach: float = 3.0 * unit
		for first: int in strokes.size():
			for second: int in range(first + 1, strokes.size()):
				for a: Array in strokes[first]:
					for b: Array in strokes[second]:
						var gap: float = _segment_gap(a[0], a[1], b[0], b[1])
						(
							assert_float(gap)
							. override_failure_message(
								"units %d and %d at zoom %s" % [first, second, zoom]
							)
							. is_greater(reach)
						)


func test_toggling_the_selection_makes_no_object_after_the_first() -> void:
	var spawns: Array[SpawnDef] = []
	for at: int in OWN.size():
		spawns.append(Rig.spawn(1, OWN[at], 4 + 4 * at, 4))
	_open(spawns)
	var snap: MatchSnapshot = _runner.snapshot
	_layer.set_selected(snap.unit_id)  # The first selection makes each rig's Ring and ticks.
	_layer.set_selected(PackedInt32Array())
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for step: int in 50:
		_layer.set_selected(snap.unit_id if step % 2 == 0 else PackedInt32Array([snap.unit_id[0]]))
		_camera.zoom = Vector2.ONE * (1.0 if step % 3 == 0 else 0.75)
		_layer._process(0.0)
	_layer.set_selected(PackedInt32Array())
	assert_int(int(Performance.get_monitor(Performance.OBJECT_COUNT))).is_equal(objects)


func test_the_cross_faction_page_with_the_select_sheet_and_the_band_fits_the_budget() -> void:
	var players: Array[IsoPlayerArt] = [_key_art(&"fossil"), _key_art(&"renew")]
	var sheets: Array[IsoSheetDef] = IsoAtlas.load_sheets()
	sheets.append(IsoAtlas.load_neutral_sheet(IsoAtlas.NEUTRAL_SHEET))
	var without: int = IsoAtlas.planned_page(sheets, players, 1.0).y
	var mark: IsoSheetDef = IsoAtlas.load_neutral_sheet(IsoAtlas.MARK_SHEET)
	assert_object(mark).is_not_null()
	sheets.append(mark)
	var page: int = IsoAtlas.planned_page(sheets, players, 1.0).y
	var one: int = IsoAtlas.planned_page([mark], [players[0]], 1.0).y
	print("select sheet: cross-faction page %d -> %d rows, + band %d" % [without, page, BAND_ROWS])
	# The ticks fill gaps of the last shelves when there are any, or open at most one shelf of
	# their own (the tick sheet's own page).
	assert_int(page - without).is_between(0, one)
	# With the standard kit's band, planned as the runtime plans it. A band at the cap (640 rows,
	# one page-wide piece) fitted here until P687d: with the sorted shadows this every-sheet page and the
	# cap take 3635 rows. How far a kit may grow is now `test_page_classes`' kit room per class.
	var joint: int = (
		IsoAtlas
		. planned_page(
			sheets,
			players,
			1.0,
			Callable(),
			IsoAtlas.PAGE_SORTED,
			[] as Array[StringName],
			_standard_band()
		)
		. y
	)
	print("select sheet: page + the standard band in one layout %d of %d" % [joint, BUDGET_PX])
	assert_int(joint).is_less_equal(BUDGET_PX)
	# The ticks are on the sorted page, and none of them waits for a page of its own.
	for part: String in mark.parts:
		assert_int(IsoAtlas.page_of(StringName(part))).is_equal(IsoAtlas.PAGE_SORTED)
	# Shared by every player: one slot a frame, as the damage sheet's (no key colour in a tick).
	assert_int(IsoAtlas.planned_page([mark], players, 1.0).y).is_equal(one)


## The standard kit's lit band (`WallLayer.load_pieces`), what a relief skirmish bakes.
func _standard_band() -> Dictionary[StringName, Image]:
	var layer: WallLayer = auto_free(WallLayer.new())
	return IsoAtlas.wall_band(layer.load_pieces(&""))


func _open(spawns: Array[SpawnDef]) -> void:
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_layer = auto_free(UnitLayer.new())
	_layer.runner = _runner
	_layer.camera = _camera
	_layer.reveal_enemies = true
	add_child(_layer)
	_layer.set_process(false)
	_layer._process(0.0)


func _radius_of(type_id: StringName) -> float:
	var snap: MatchSnapshot = _runner.snapshot
	for row: int in snap.unit_count():
		if snap.type_ids[snap.type_index[row]] == type_id:
			return (_layer.rig(row).get_node("Ring") as UnitLayer.Ring).radius
	return -1.0


## The two arms of every tick of `rig`'s mark, world px: from the corner along the diamond's edges.
func _arms(rig: Node2D, unit: float) -> Array[Array]:
	var ring: UnitLayer.Ring = rig.get_node("Ring")
	var centre: Vector2 = ring.global_position
	var length: float = RingSize.ARM_DP[ring.frame] * unit
	var found: Array[Array] = []
	for corner: int in UnitLayer.Ring.CORNERS:
		var at: Vector2 = centre + RingSize.CORNER_AT[corner] * ring.radius
		for neighbour: int in [corner + 1, corner + 3]:
			var to: Vector2 = centre + RingSize.CORNER_AT[neighbour % 4] * ring.radius
			found.append([at, at + (to - at).normalized() * length])
	return found


## The smallest distance between segments a0-a1 and b0-b1 (0 when they cross).
func _segment_gap(a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a0, a1, b0, b1) != null:
		return 0.0
	return minf(
		minf(_point_gap(a0, b0, b1), _point_gap(a1, b0, b1)),
		minf(_point_gap(b0, a0, a1), _point_gap(b1, a0, a1))
	)


func _point_gap(p: Vector2, s0: Vector2, s1: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, s0, s1))


func _key_art(faction: StringName) -> IsoPlayerArt:
	var key: PackedStringArray = (load(WorldSort.FACTION_FILE % faction) as FactionDef).key_triad
	return IsoPlayerArt.make(faction, key, key)
