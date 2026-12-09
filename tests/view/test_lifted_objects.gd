extends GdUnitTestSuite
## Objects on relief (ADR 0055 section 9, plan P687): the rigs, buildings, bars and remembered
## buildings are lifted by `Relief.lift_px` and sort with the pad, and a map without relief stays
## as it was. On a 32 x 32 map with a plateau of HIGH cells (cols 3-18, rows 10-16, so the enemy
## buildings of the ghost cases stand on it) and a plateau for the tanks (cols 8-14, rows 2-6).

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const Ghosts: GDScript = preload("res://tests/view/support/ghost_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const COLS: int = 32
const ROWS: int = 32
const LIFT: int = Relief.LIFT_PX
const PAD: int = Relief.SORT_PAD_PX
const SHIFT: float = -float(LIFT + PAD)  ## What a plateau rig's sprites stand off its node by.
const TANK_HIGH: Vector2i = Vector2i(10, 4)  ## A tile on the tanks' plateau.
const TANK_LOW: Vector2i = Vector2i(20, 20)

var _runner: MatchRunner
var _camera: RtsCamera
var _sort: WorldSort
var _units: UnitLayer
var _buildings: BuildingLayer
var _bars: HealthBarLayer
var _ghosts: GhostMemoryLayer


func before_test() -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "light_tank", TANK_HIGH.x, TANK_HIGH.y),
		Rig.spawn(1, "light_tank", TANK_LOW.x, TANK_LOW.y),
		Rig.spawn(1, "headquarters", 12, 12),
		Rig.spawn(1, "defence_turret", 25, 25),
		Rig.spawn(2, "renew_hq", 4, 12),
	]
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_sort = auto_free(WorldSort.new())
	_sort.runner = _runner
	add_child(_sort)
	_units = auto_free(UnitLayer.new())
	_units.runner = _runner
	_units.camera = _camera
	_units.world_sort = _sort
	add_child(_units)
	_buildings = auto_free(BuildingLayer.new())
	_buildings.runner = _runner
	_buildings.world_sort = _sort
	_buildings.reveal_enemies = true
	add_child(_buildings)
	_bars = auto_free(HealthBarLayer.new())
	_bars.runner = _runner
	_bars.unit_layer = _units
	_bars.building_layer = _buildings
	add_child(_bars)
	_ghosts = auto_free(GhostMemoryLayer.new())
	_ghosts.runner = _runner
	_ghosts.world_sort = _sort
	_ghosts.building_layer = _buildings
	add_child(_ghosts)
	for layer: Node in [_units, _buildings, _bars, _ghosts]:
		layer.set_process(false)
	_frame()


func after_test() -> void:
	CommandQueue.clear()
	UiScale.clear_override()


## The plateau layer: the tanks' plateau and the one under the enemy buildings and the Headquarters.
func _field() -> ReliefField:
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(COLS * ROWS)
	for row: int in ROWS:
		for col: int in COLS:
			var tanks: bool = col >= 8 and col <= 14 and row >= 2 and row <= 6
			var base: bool = col >= 3 and col <= 18 and row >= 10 and row <= 16
			levels[row * COLS + col] = MapRelief.HIGH if tanks or base else MapRelief.LOW
	return ReliefField.make(levels, COLS, ROWS)


func _lift_on() -> void:
	_sort.set_relief(_field())
	_frame()


func _frame() -> void:
	_units._process(0.0)
	_buildings._process(0.0)


func _tank(tile: Vector2i) -> int:
	var snap: MatchSnapshot = _runner.snapshot
	for row: int in snap.unit_count():
		if snap.pos_x[row] / 1000 == tile.x and snap.pos_y[row] / 1000 == tile.y:
			return row
	return -1


func _ground(row: int) -> Vector2:
	var snap: MatchSnapshot = _runner.snapshot
	return IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])


func test_a_map_without_relief_places_everything_where_it_was() -> void:
	var row: int = _tank(TANK_HIGH)
	var rig: UnitLayer.Rig = _units.rig(row) as UnitLayer.Rig
	assert_vector(rig.position).is_equal(_ground(row))
	assert_vector(rig.shift).is_equal(Vector2.ZERO)
	assert_int(rig.lift).is_equal(0)
	assert_int(rig.sprites[UnitLayer.SHADOW].z_index).is_equal(
		WorldSort.Z_SHADOW - WorldSort.Z_SORT
	)
	assert_vector(rig.sprites[UnitLayer.HULL].position).is_equal(Vector2.ZERO)
	var hq: int = _runner.snapshot.index_of(3)
	assert_vector(_buildings.building(3).position).is_equal(_ground(hq))
	(
		assert_array(_units.get_children().filter(func(n: Node) -> bool: return n is Node2D))
		. is_not_empty()
	)


func test_a_rig_on_a_plateau_stands_at_the_sort_point_with_its_sprites_lifted() -> void:
	_lift_on()
	var row: int = _tank(TANK_HIGH)
	var rig: UnitLayer.Rig = _units.rig(row) as UnitLayer.Rig
	assert_int(rig.lift).is_equal(LIFT)
	assert_vector(rig.position).is_equal(_ground(row) + Vector2(0.0, PAD))
	assert_vector(rig.shift).is_equal(Vector2(0.0, SHIFT))
	for part: int in [UnitLayer.HULL, UnitLayer.SHADOW]:
		assert_vector(rig.sprites[part].position).is_equal(Vector2(0.0, SHIFT))
	if rig.sprites[UnitLayer.TURRET] != null:
		var mount: Vector2 = rig.sprites[UnitLayer.TURRET].position - rig.shift
		assert_float(mount.y).is_less(0.0)  # On the hull's mount, not at the ground point.
	# The rig on low ground is untouched.
	var low: UnitLayer.Rig = _units.rig(_tank(TANK_LOW)) as UnitLayer.Rig
	assert_int(low.lift).is_equal(0)
	assert_vector(low.sprites[UnitLayer.HULL].position).is_equal(Vector2.ZERO)


func test_the_shadow_and_mark_of_a_lifted_rig_are_drawn_in_the_sorted_world() -> void:
	_lift_on()
	var row: int = _tank(TANK_HIGH)
	var rig: UnitLayer.Rig = _units.rig(row) as UnitLayer.Rig
	assert_int(rig.sprites[UnitLayer.SHADOW].z_index).is_equal(0)
	_units.set_selected(PackedInt32Array([_runner.snapshot.unit_id[row]]))
	assert_bool(rig.ring.z_as_relative).is_true()
	assert_int(rig.ring.z_index).is_equal(0)
	assert_vector(rig.ring.position).is_equal(rig.shift)
	assert_int(rig.get_children().find(rig.ring)).is_less(
		rig.get_children().find(rig.sprites[UnitLayer.HULL])
	)
	# The mark's ticks (UF2) are regions of the sorted page: in the sort they batch with the hulls.
	var page: Texture2D = _units.world_sort.atlas.texture(IsoAtlas.PAGE_SORTED)
	for tick: Sprite2D in rig.ring.ticks:
		assert_bool(tick.visible).is_true()
		assert_object(tick.texture).is_same(page)
		assert_object(tick.texture).is_same(rig.sprites[UnitLayer.HULL].texture)
		assert_bool(tick.z_as_relative).is_true()
		assert_int(tick.z_index).is_equal(0)
	var low: UnitLayer.Rig = _units.rig(_tank(TANK_LOW)) as UnitLayer.Rig
	_units.set_selected(PackedInt32Array([_runner.snapshot.unit_id[_tank(TANK_LOW)]]))
	assert_bool(low.ring.z_as_relative).is_false()
	assert_int(low.ring.z_index).is_equal(WorldSort.Z_RING)


func test_a_rig_that_walks_off_the_plateau_comes_back_to_the_ground() -> void:
	_lift_on()
	var row: int = _tank(TANK_HIGH)
	var rig: UnitLayer.Rig = _units.rig(row) as UnitLayer.Rig
	var snap: MatchSnapshot = _runner.snapshot
	for x: int in [8300, 7900, 7500]:  # Past the plateau's west edge at col 8.
		snap.pos_x[row] = x
		snap.prev_pos_x[row] = x
		_frame()
	assert_int(rig.lift).is_equal(0)
	assert_vector(rig.position).is_equal(_ground(row))
	assert_vector(rig.sprites[UnitLayer.HULL].position).is_equal(Vector2.ZERO)
	assert_int(rig.sprites[UnitLayer.SHADOW].z_index).is_equal(
		WorldSort.Z_SHADOW - WorldSort.Z_SORT
	)


## P687d: on a map with a band, a lifted rig's shadow is the sorted copy, so it batches with the
## hulls; it turns in 8 directions, and back on low ground it is the unsorted 16-direction shadow.
func test_a_lifted_rig_on_a_band_map_draws_its_sorted_shadow_and_lands_on_the_unsorted() -> void:
	_rebake_with_a_band()
	_lift_on()
	var row: int = _tank(TANK_HIGH)
	var rig: UnitLayer.Rig = _units.rig(row) as UnitLayer.Rig
	var atlas: IsoAtlas = _sort.atlas
	var sorted: Texture2D = atlas.texture(IsoAtlas.PAGE_SORTED)
	var shadow: Sprite2D = rig.sprites[UnitLayer.SHADOW]
	assert_object(shadow.texture).is_same(sorted)
	assert_object(shadow.texture).is_same(rig.sprites[UnitLayer.HULL].texture)
	var sheet: IsoSheetDef = _sort.sheet(&"light_tank")
	var owner: int = _runner.snapshot.owner[row]
	var texels: Vector2 = _sort.texels(sheet, IsoAtlas.SORTED_SHADOW)
	assert_vector(shadow.scale).is_equal(
		Vector2(WorldSort.ART_SCALE / texels.x, WorldSort.ART_SCALE / texels.y)
	)
	for step: int in 16:  # Every heading shows the nearest of the 8 sorted directions.
		_units._heading[row] = step * TAU / 16.0 + 0.01
		_units._frames[row * 2] = UnitLayer.NO_FRAME
		_units._show_hull(row, owner)
		var near: int = UnitLayer.frame_of(_units._heading[row], 8)
		assert_int(near % 2).is_equal(0)
		var base: int = _sort.base_of(sheet, IsoAtlas.SORTED_SHADOW, near, owner)
		assert_that(shadow.region_rect).is_equal(Rect2(atlas.frame_region(base, 0)))
		assert_object(shadow.texture).is_same(sorted)
	var snap: MatchSnapshot = _runner.snapshot
	for x: int in [8300, 7900, 7500]:  # Off the plateau's west edge.
		snap.pos_x[row] = x
		snap.prev_pos_x[row] = x
		_frame()
	assert_int(rig.lift).is_equal(0)
	assert_object(shadow.texture).is_same(atlas.texture(IsoAtlas.PAGE_UNSORTED))
	var dir: int = UnitLayer.frame_of(_units._heading[row], 16)
	var low: Rect2i = atlas.region(&"light_tank", IsoAtlas.SHADOW, dir, _sort.slot_of(owner))
	assert_that(shadow.region_rect).is_equal(Rect2(low))
	texels = _sort.texels(sheet, IsoAtlas.SHADOW)
	assert_vector(shadow.scale).is_equal(
		Vector2(WorldSort.ART_SCALE / texels.x, WorldSort.ART_SCALE / texels.y)
	)


## A band (one wall piece) makes the bake a relief map's, with the sorted shadows (P687d); the rigs
## are made again on that atlas.
func _rebake_with_a_band() -> void:
	_sort.wall_loader = func(_look: StringName) -> Dictionary[StringName, Image]:
		var piece: Image = Image.create_empty(64, 48, false, Image.FORMAT_RGBA8)
		piece.fill(Color.GRAY)
		var walls: Dictionary[StringName, Image] = {&"piece": piece}
		return walls
	_sort.bake(_runner.scenario)
	assert_int(_sort.atlas.wall_band_rows()).is_greater(0)
	_units.free()  # Its rigs hold the old atlas.
	_units = auto_free(UnitLayer.new())
	_units.runner = _runner
	_units.camera = _camera
	_units.world_sort = _sort
	add_child(_units)
	_units.set_process(false)
	_bars.unit_layer = _units
	_frame()


func test_a_tap_and_a_pick_read_the_lifted_picture_of_the_rig() -> void:
	var row: int = _tank(TANK_HIGH)
	var id: int = _runner.snapshot.unit_id[row]
	var flat: Vector2 = _units.tap_point(id)
	var screen: Vector2 = _units.unit_screen_position(row)
	_lift_on()
	assert_vector(_units.tap_point(id)).is_equal(flat - Vector2(0.0, LIFT))
	assert_vector(UnitPick.row_position(_units, _runner, _units._rigs, row)).is_equal(
		_ground(row) - Vector2(0.0, LIFT)
	)
	assert_vector(_units.unit_screen_position(row)).is_not_equal(screen)


func test_a_bar_stands_over_the_lifted_unit_and_building() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	var snap: MatchSnapshot = _runner.snapshot
	var rows: Array[int] = [_tank(TANK_HIGH), snap.index_of(3)]
	_units.sync_rows()
	for row: int in rows:
		snap.hp[row] -= 1
	_units._note_hits(snap)
	var tops: Array[float] = []
	for lifted: bool in [false, true]:
		if lifted:
			_lift_on()
		_bars._process(0.0)
		for row: int in rows:
			tops.append(_bar_top(row))
	assert_float(tops[0]).is_not_equal(INF)
	assert_float(tops[2]).is_equal_approx(tops[0] - LIFT, 0.01)
	assert_float(tops[3]).is_equal_approx(tops[1] - LIFT, 0.01)


## The y of the top of the bar of `row`, world px; INF for none.
func _bar_top(row: int) -> float:
	for index: int in _bars.bar_count():
		if _bars.bar_row(index) == row:
			return _bars.rect_at(_bars.bar_first_rect(index)).position.y
	return INF


func test_a_building_on_a_plateau_sorts_at_its_pad_and_draws_lifted_with_its_shadow() -> void:
	var hq: int = _runner.snapshot.index_of(3)
	var node: Node2D = _buildings.building(3)
	var flat_y: float = node.position.y
	var box: Rect2 = _buildings.frame_box(hq)
	_lift_on()
	assert_float(node.position.y).is_equal(flat_y + PAD)
	assert_vector(node.get_node("Body").position).is_equal(Vector2(0.0, SHIFT))
	assert_float(_buildings.frame_box(hq).position.y).is_equal_approx(box.position.y - LIFT, 0.001)
	var shadow: Sprite2D = node.get_node_or_null("Shadow3") as Sprite2D
	assert_object(shadow).is_not_null()
	assert_int(node.get_children().find(shadow)).is_equal(0)
	assert_vector(shadow.position).is_equal(Vector2(0.0, SHIFT))
	assert_object(Rig.shadow(_buildings, 3)).is_null()  # No longer in the decal layer.
	# A building on low ground is as it was.
	var low: Node2D = _buildings.building(4)
	assert_vector(low.get_node("Body").position).is_equal(Vector2.ZERO)
	assert_object(Rig.shadow(_buildings, 4)).is_not_null()


## P687e: on a map with a band, a lifted building's shadow is its footprint's blob on the sorted
## page, so it batches with the bodies; a building on low ground keeps its own unsorted shadow.
func test_a_lifted_building_on_a_band_map_shows_its_footprints_blob_and_a_low_one_its_own() -> void:
	_rebake_with_a_band()
	_rebuild_buildings()
	var atlas: IsoAtlas = _sort.atlas
	assert_bool(atlas.blob_canvases.is_empty()).is_false()
	_lift_on()
	var entry: BuildingLayer.Entry = _buildings._entries[3]
	var shadow: Sprite2D = entry.node.get_node_or_null("Shadow3") as Sprite2D
	assert_object(shadow).is_not_null()
	var sorted: Texture2D = atlas.texture(IsoAtlas.PAGE_SORTED)
	assert_object(shadow.texture).is_same(sorted)
	var slot: int = _sort.slot_of(entry.owner_id)
	var base: int = atlas.base(IsoAtlas.BLOB_ART, IsoAtlas.SORTED_SHADOW, entry.foot, slot)
	assert_int(base).is_greater_equal(0)
	assert_bool(atlas.frame_region(base, 0).has_area()).is_true()
	assert_bool(shadow.visible).is_true()
	assert_that(shadow.region_rect).is_equal(Rect2(atlas.frame_region(base, 0)))
	var texels: Vector2 = IsoAtlas.texels_per_px(
		atlas.blob_canvases[entry.foot], atlas.part_scale(IsoAtlas.SORTED_SHADOW)
	)
	assert_vector(shadow.scale).is_equal(
		Vector2(WorldSort.ART_SCALE / texels.x, WorldSort.ART_SCALE / texels.y)
	)
	assert_vector(shadow.position).is_equal(Vector2(0.0, SHIFT))
	# The turret on low ground keeps its own shadow, from the unsorted page, in the decal layer.
	var low: Sprite2D = Rig.shadow(_buildings, 4)
	assert_object(low).is_not_null()
	assert_object(low.texture).is_same(atlas.texture(IsoAtlas.PAGE_UNSORTED))
	var turret: BuildingLayer.Entry = _buildings._entries[4]
	var own: Rect2i = atlas.region(
		turret.sheet.art_id, IsoAtlas.SHADOW, -1, _sort.slot_of(turret.owner_id)
	)
	assert_that(low.region_rect).is_equal(Rect2(own))


## P687e NIT1: a lifted building that comes back down to lift 0 (the relief gone flat under it)
## shows its own shadow again: back in the decal layer at the node's ground point, dressed from its
## sheet on the unsorted page, not its footprint's blob on the sorted page.
func test_a_lifted_building_that_comes_down_shows_its_own_shadow_again() -> void:
	_rebake_with_a_band()
	_rebuild_buildings()
	var atlas: IsoAtlas = _sort.atlas
	_lift_on()
	var entry: BuildingLayer.Entry = _buildings._entries[3]
	assert_object(entry.shadow.texture).is_same(atlas.texture(IsoAtlas.PAGE_SORTED))  # The blob.
	_flatten()
	assert_int(entry.lift).is_equal(0)
	assert_object(Rig.shadow(_buildings, 3)).is_same(entry.shadow)  # In the decal layer again.
	assert_vector(entry.shadow.position).is_equal(entry.node.position)
	assert_object(entry.shadow.texture).is_same(atlas.texture(IsoAtlas.PAGE_UNSORTED))
	var own: Rect2i = atlas.region(
		entry.sheet.art_id, IsoAtlas.SHADOW, -1, _sort.slot_of(entry.owner_id)
	)
	assert_that(entry.shadow.region_rect).is_equal(Rect2(own))
	var texels: Vector2 = _sort.texels(entry.sheet, IsoAtlas.SHADOW)
	assert_vector(entry.shadow.scale).is_equal(
		Vector2(WorldSort.ART_SCALE / texels.x, WorldSort.ART_SCALE / texels.y)
	)
	assert_bool(entry.shadow.visible).is_true()


## NIT1's fog rule: a lifted building the player does not see (its node hidden, as the fog leaves
## it) whose relief goes flat keeps its shadow hidden in the decal layer, so it gives no place away.
func test_an_unseen_building_that_comes_down_keeps_its_shadow_hidden() -> void:
	_rebake_with_a_band()
	_rebuild_buildings()
	_lift_on()
	var entry: BuildingLayer.Entry = _buildings._entries[3]
	entry.shown = false  # As `_refresh_shown` leaves a building in the fog.
	entry.node.visible = false
	entry.shadow.visible = false
	_flatten()
	assert_int(entry.lift).is_equal(0)
	assert_object(Rig.shadow(_buildings, 3)).is_same(entry.shadow)
	assert_bool(entry.shadow.visible).is_false()


## The relief gone flat under every cell, so a lifted object comes back down.
func _flatten() -> void:
	var flat: PackedByteArray = PackedByteArray()
	flat.resize(COLS * ROWS)
	flat.fill(MapRelief.LOW)
	_sort.set_relief(ReliefField.make(flat, COLS, ROWS))
	_frame()


## P687e: a building drawn as a Marker (its owner's art lacks the sheet: no body, no shadow) gets
## no blob when it is lifted.
func test_a_lifted_marker_building_gets_no_blob() -> void:
	_rebake_with_a_band()
	_rebuild_buildings()
	var entry: BuildingLayer.Entry = _buildings._entries[3]
	entry.body.visible = false  # As `_make` leaves a building with no body frame.
	entry.shadow.visible = false
	var own: Texture2D = entry.shadow.texture
	var region: Rect2 = entry.shadow.region_rect
	_lift_on()
	assert_bool(entry.shadow.visible).is_false()
	assert_object(entry.shadow.texture).is_same(own)
	assert_that(entry.shadow.region_rect).is_equal(region)


## The building layer made again on the atlas of a new bake (its entries hold the old one).
func _rebuild_buildings() -> void:
	_buildings.free()
	_buildings = auto_free(BuildingLayer.new())
	_buildings.runner = _runner
	_buildings.world_sort = _sort
	_buildings.reveal_enemies = true
	add_child(_buildings)
	_buildings.set_process(false)
	_bars.building_layer = _buildings
	_ghosts.building_layer = _buildings
	_frame()


## Without a band (a flat map's bake) there is no blob: a lifted building keeps its own shadow.
func test_without_a_band_a_lifted_building_keeps_its_own_shadow() -> void:
	var atlas: IsoAtlas = _sort.atlas
	assert_int(atlas.wall_band_rows()).is_equal(0)
	assert_bool(atlas.blob_canvases.is_empty()).is_true()
	assert_int(atlas.base(IsoAtlas.BLOB_ART, IsoAtlas.SORTED_SHADOW, 3, 0)).is_less(0)
	_lift_on()
	var entry: BuildingLayer.Entry = _buildings._entries[3]
	var shadow: Sprite2D = entry.node.get_node_or_null("Shadow3") as Sprite2D
	assert_object(shadow).is_not_null()
	assert_object(shadow.texture).is_same(atlas.texture(IsoAtlas.PAGE_UNSORTED))
	var own: Rect2i = atlas.region(
		entry.sheet.art_id, IsoAtlas.SHADOW, -1, _sort.slot_of(entry.owner_id)
	)
	assert_that(shadow.region_rect).is_equal(Rect2(own))


func test_a_building_is_lifted_once_the_relief_arrives_and_a_lifted_one_can_go() -> void:
	_lift_on()
	var node: Node2D = _buildings.building(3)
	var y: float = node.position.y
	_lift_on()  # The same relief again: nothing moves a second time.
	assert_float(node.position.y).is_equal(y)
	var snap: MatchSnapshot = _runner.snapshot
	_buildings._drop(_buildings._entries[3], snap)  # The decal layer's guard: a child shadow frees.
	assert_object(_buildings.building(3)).is_null()


func test_a_remembered_building_is_lifted_with_its_picture_and_children() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var cell: int = Ghosts.centre_cell(snap, Vector2i(4, 12), 3, 3)
	Ghosts.remember(snap, 1, [Ghosts.record(5, &"renew_hq", 2, cell)])
	Rig.see(snap, 1, [])
	_buildings._process(0.0)
	_ghosts._process(0.0)
	var ghost: Sprite2D = _ghosts.ghost(5)
	assert_object(ghost).is_not_null()
	var flat_position: Vector2 = ghost.position
	var flat_offset: Vector2 = ghost.offset
	var anim: Sprite2D = ghost.get_node("Anim") as Sprite2D
	var redraws: int = _ghosts.redraw_count()
	_sort.set_relief(_field())
	_ghosts._process(0.0)
	assert_int(_ghosts.redraw_count()).is_equal(redraws + 1)
	ghost = _ghosts.ghost(5)
	assert_vector(ghost.position).is_equal(flat_position + Vector2(0.0, PAD))
	assert_vector(ghost.offset).is_equal_approx(
		flat_offset + Vector2(0.0, SHIFT) / ghost.scale, Vector2.ONE * 0.001
	)
	anim = ghost.get_node("Anim") as Sprite2D
	assert_vector(anim.position).is_equal_approx(
		Vector2(0.0, SHIFT) / ghost.scale, Vector2.ONE * 0.001
	)
	_ghosts._process(0.0)  # A frame with nothing new redraws nothing.
	assert_int(_ghosts.redraw_count()).is_equal(redraws + 1)


func test_a_frame_of_lifted_rigs_makes_no_object() -> void:
	_lift_on()
	var snap: MatchSnapshot = _runner.snapshot
	var row: int = _tank(TANK_HIGH)
	_frame()
	var objects: int = roundi(Performance.get_monitor(Performance.OBJECT_COUNT))
	for step: int in 40:  # Across the plateau's edge and back, so the lift changes too.
		snap.pos_x[row] = 7000 + step * 100
		snap.prev_pos_x[row] = snap.pos_x[row]
		_frame()
	assert_int(roundi(Performance.get_monitor(Performance.OBJECT_COUNT))).is_equal(objects)


func test_the_sorted_world_holds_the_relief_and_counts_each_one_it_is_given() -> void:
	var sort: WorldSort = auto_free(WorldSort.new())
	assert_bool(sort.relief.flat()).is_true()
	assert_int(sort.relief_version).is_equal(0)
	sort.set_relief(_field())
	assert_bool(sort.relief.flat()).is_false()
	assert_int(sort.relief.lift_at(10500, 4500)).is_equal(LIFT)
	assert_int(sort.relief.lift_at(20500, 20500)).is_equal(0)
	assert_int(sort.relief.lift_between(7000, 4500, 9000, 4500, 0.4)).is_equal(0)
	assert_int(sort.relief.lift_between(7000, 4500, 9000, 4500, 0.75)).is_equal(LIFT)
	assert_int(sort.relief_version).is_equal(1)
	assert_bool(ReliefField.make(PackedByteArray(), COLS, ROWS).flat()).is_true()
