extends GdUnitTestSuite
## The selection ring on the sorted page (ADR 0055 section 9, plan P687c): on a relief map the
## bake packs the ring's image into the band of `PAGE_SORTED`, and a lifted rig's ring draws from
## that region, so its ring and body share the sorted page's texture. A low ring, and every ring on
## a map without relief, keeps its own texture, and a flat map's atlas gets no ring at all. The
## lifted shadow stays on `PAGE_UNSORTED` until P687d.

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const COLS: int = 32
const ROWS: int = 32
const TANK_HIGH: Vector2i = Vector2i(10, 4)  ## A tile on the plateau.
const TANK_LOW: Vector2i = Vector2i(20, 20)
const CROSS_FRAMES: int = 2756  ## `test_iso_atlas_budget.gd`'s TODAY_CROSS (sheets' frames only).
const STANDARD_BAND: int = 468  ## The standard kit's band (ADR 0055's P686 notes).
const BAND_768: int = 768  ## The relief band's cap after P689b (`WALL_BAND_ROWS_MAX`).
const BUDGET_PX: int = 3584

var _runner: MatchRunner
var _camera: RtsCamera
var _sort: WorldSort
var _units: UnitLayer


func after_test() -> void:
	CommandQueue.clear()


## A runner, sorted world and unit layer like `test_lifted_objects.gd`'s, on a map whose `relief`
## is `relief`, with a wall loader of one piece (so the bake has a band) when `walls` is set.
func _setup(relief: bool, walls: bool = true) -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "light_tank", TANK_HIGH.x, TANK_HIGH.y),
		Rig.spawn(1, "light_tank", TANK_LOW.x, TANK_LOW.y),
	]
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	# The view reads only `relief` and `ground_look` of the map; the sim ran on the plain scenario.
	_runner.scenario.map = MapDef.new()
	_runner.scenario.map.relief = relief
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_sort = auto_free(WorldSort.new())
	_sort.runner = _runner
	if walls:
		_sort.wall_loader = _one_piece
	add_child(_sort)
	_units = auto_free(UnitLayer.new())
	_units.runner = _runner
	_units.camera = _camera
	_units.world_sort = _sort
	add_child(_units)
	_units.set_process(false)
	_units._process(0.0)


func _one_piece(_look: StringName) -> Dictionary[StringName, Image]:
	var piece: Image = Image.create(64, 32, false, Image.FORMAT_RGBA8)
	piece.fill(Color.DIM_GRAY)
	return {&"piece": piece}


func _lift_on() -> void:
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(COLS * ROWS)
	for row: int in ROWS:
		for col: int in COLS:
			var high: bool = col >= 8 and col <= 14 and row >= 2 and row <= 6
			levels[row * COLS + col] = MapRelief.HIGH if high else MapRelief.LOW
	_sort.set_relief(ReliefField.make(levels, COLS, ROWS))
	_units._process(0.0)


func _row(tile: Vector2i) -> int:
	var snap: MatchSnapshot = _runner.snapshot
	for row: int in snap.unit_count():
		if snap.pos_x[row] / 1000 == tile.x and snap.pos_y[row] / 1000 == tile.y:
			return row
	return -1


func _select_both() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	_units.set_selected(
		PackedInt32Array([snap.unit_id[_row(TANK_HIGH)], snap.unit_id[_row(TANK_LOW)]])
	)


func _ring_image() -> Image:
	return (load(UnitLayer.RING_ART) as Texture2D).get_image()


## The batch of a lifted rig: its Ring and its Hull draw from the one sorted page (no batch break
## between them); the low rig's ring keeps its own texture at the same scale, for the region is
## the texture's own image. The Shadow is still the unsorted page's (P687d).
func test_a_lifted_rig_draws_its_ring_and_body_from_the_sorted_page() -> void:
	_setup(true)
	_lift_on()
	_select_both()
	var sorted: Texture2D = _sort.atlas.texture(IsoAtlas.PAGE_SORTED)
	assert_object(sorted).is_not_null()
	var high: UnitLayer.Rig = _units.rig(_row(TANK_HIGH)) as UnitLayer.Rig
	assert_int(high.lift).is_equal(Relief.LIFT_PX)
	assert_object(high.ring.texture).is_same(sorted)
	assert_object(high.sprites[UnitLayer.HULL].texture).is_same(sorted)
	assert_bool(high.ring.region_enabled).is_true()
	assert_that(Rect2i(high.ring.region_rect)).is_equal(_sort.atlas.ring_region())
	assert_vector(Vector2(_sort.atlas.ring_region().size)).is_equal(Vector2(168, 96))
	assert_object(high.sprites[UnitLayer.SHADOW].texture).is_same(
		_sort.atlas.texture(IsoAtlas.PAGE_UNSORTED)
	)
	var low: UnitLayer.Rig = _units.rig(_row(TANK_LOW)) as UnitLayer.Rig
	assert_bool(low.ring.region_enabled).is_false()
	assert_object(low.ring.texture).is_same(load(UnitLayer.RING_ART))
	assert_vector(high.ring.scale).is_equal(low.ring.scale)


## A rig that walks off the plateau takes its ring back to its own texture, and a pooled rig with
## a lifted ring gives the sorted page back (`WorldSort.release`).
func test_a_ring_that_comes_down_takes_its_own_texture_again() -> void:
	_setup(true)
	_lift_on()
	_select_both()
	var row: int = _row(TANK_HIGH)
	var high: UnitLayer.Rig = _units.rig(row) as UnitLayer.Rig
	var snap: MatchSnapshot = _runner.snapshot
	for x: int in [8300, 7900, 7500]:  # Past the plateau's west edge at col 8.
		snap.pos_x[row] = x
		snap.prev_pos_x[row] = x
		_units._process(0.0)
	assert_int(high.lift).is_equal(0)
	assert_bool(high.ring.region_enabled).is_false()
	assert_object(high.ring.texture).is_same(load(UnitLayer.RING_ART))
	assert_int(high.ring.z_index).is_equal(WorldSort.Z_RING)


## On a map without relief the bake has no ring, and a ring is what it always was.
func test_a_flat_map_bakes_no_ring_and_keeps_the_ring_texture() -> void:
	_setup(false)
	_lift_on()  # Even a relief field handed over by hand finds no ring region to draw from.
	_select_both()
	assert_bool(_sort.atlas.ring_region().has_area()).is_false()
	var high: UnitLayer.Rig = _units.rig(_row(TANK_HIGH)) as UnitLayer.Rig
	assert_bool(high.ring.region_enabled).is_false()
	assert_object(high.ring.texture).is_same(load(UnitLayer.RING_ART))


func test_the_ring_is_baked_only_on_a_relief_map_with_walls() -> void:
	var made: ScenarioDef = ScenarioDef.new()
	var walls: Dictionary[StringName, Image] = _one_piece(&"")
	var none: Dictionary[StringName, Image] = {}
	assert_object(WorldSort._ring_image(made, walls)).is_null()  # No map.
	made.map = MapDef.new()
	assert_object(WorldSort._ring_image(made, walls)).is_null()  # A flat map.
	made.map.relief = true
	assert_object(WorldSort._ring_image(made, none)).is_null()  # Walls off.
	assert_vector(Vector2(WorldSort._ring_image(made, walls).get_size())).is_equal(Vector2(168, 96))


## No ring leaves a band as it is (the same dictionary), so a flat map's page is unchanged.
func test_a_band_without_a_ring_is_the_band_itself() -> void:
	var band: Dictionary[StringName, Image] = IsoAtlas.wall_band(_one_piece(&""), 140)
	assert_bool(is_same(IsoAtlas.with_ring(band, null), band)).is_true()
	assert_bool(is_same(IsoAtlas.with_ring(band, Image.new()), band)).is_true()
	assert_bool(IsoAtlas.with_ring(band, _ring_image()).has(IsoAtlas.RING_KEY)).is_true()
	assert_int(band.size()).is_equal(2)  # Lit and dim, not changed by `with_ring`.


## The ring's region on a baked page holds the ring's image texel for texel.
func test_the_baked_ring_region_is_the_ring_image() -> void:
	var ring: Image = _ring_image()
	var sheets: Array[IsoSheetDef] = []
	var players: Array[IsoPlayerArt] = []
	var atlas: IsoAtlas = IsoAtlas.build(
		sheets, players, 1.0, true, Callable(), _one_piece(&""), 140, ring
	)
	var region: Rect2i = atlas.ring_region()
	assert_vector(Vector2(region.size)).is_equal(Vector2(ring.get_size()))
	var page: Image = atlas.image(IsoAtlas.PAGE_SORTED)
	ring.convert(Image.FORMAT_RGBA8)
	assert_bool(page.get_region(region).get_data() == ring.get_data()).is_true()


## The page fit at bake scale 1.0 (P687c): the ring takes no row of the standard kit's band (it
## fills a shelf the pieces leave), so the cross-faction page stays at its frames plus the band:
## 2756 + 768 = 3524 with P689b's 768-row band, inside the 3584 budget. If a band ever leaves the
## ring no room it takes a shelf of its own, 100 rows: 3624, over the budget but inside the 4096
## page, so the bake scale stays 1.0.
func test_the_sorted_page_fits_with_the_ring_and_a_768_row_band() -> void:
	var walls: WallLayer = auto_free(WallLayer.new())
	var band: Dictionary[StringName, Image] = IsoAtlas.wall_band(walls.load_pieces(&""), 140)
	var ring: Image = _ring_image()
	assert_int(IsoAtlas.band_rows(band)).is_equal(STANDARD_BAND)
	var ringed: int = IsoAtlas.band_rows(IsoAtlas.with_ring(band, ring))
	assert_int(ringed - STANDARD_BAND).is_equal(0)
	var cross: Vector2i = IsoAtlas.planned_page(IsoAtlas.load_sheets(), _cross_players(), 1.0)
	print("P687c page fit: frames %d + band %d + ring %d" % [cross.y, BAND_768, 0])
	assert_int(cross.y + BAND_768).is_less_equal(BUDGET_PX)
	var alone: int = RuntimeAtlas.cell_size(ring.get_size()).y
	assert_int(alone).is_equal(100)
	assert_int(CROSS_FRAMES + BAND_768 + alone).is_less_equal(IsoAtlas.PAGE_MAX_PX)
	assert_int(CROSS_FRAMES + BAND_768).is_equal(3524)


func _cross_players() -> Array[IsoPlayerArt]:
	var players: Array[IsoPlayerArt] = []
	for faction: StringName in [&"fossil", &"renew"]:
		var key: PackedStringArray = (
			(load(WorldSort.FACTION_FILE % faction) as FactionDef).key_triad
		)
		players.append(IsoPlayerArt.make(faction, key, key))
	return players
