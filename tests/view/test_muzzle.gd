extends GdUnitTestSuite
## Where a shot leaves its barrel (P896, Michael 2026-12-14): `Muzzle.point` is the turn pivot plus
## the type's barrel in ground tiles along the shot's bearing, lifted by the barrel's rise. Pinned
## here: the data's barrels against the baked frames of every shipped turret and head (all 16
## directions, within 4 world px), one table for the flash, the smoke and the shell, the three of
## them starting from one point for one SHOT, and the first shot of a target leaving along the
## barrel. Fixture: support/muzzle_art.gd (the frames), recoil_rig.gd (the match).

const Art: GDScript = preload("res://tests/view/support/muzzle_art.gd")
const Rig: GDScript = preload("res://tests/view/support/recoil_rig.gd")
const Effects: GDScript = preload("res://tests/view/support/effects_rig.gd")
const DATA: LifeSettings = preload("res://data/life_settings.tres")
const START: int = 100
const TOLERANCE_ART_PX: float = 8.0  ## 4 world px, in the sheets' 2x art px.

var _runner: MatchRunner
var _camera: RtsCamera
var _units: UnitLayer
var _buildings: BuildingLayer
var _air: AirFx
var _effects: EffectsLayer
var _projectiles: ProjectileLayer
var _life: LifeSettings


func before_test() -> void:
	_runner = auto_free(Rig.runner())
	_life = Rig.calmed(null)
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_units = auto_free(UnitLayer.new())
	_units.runner = _runner
	_units.life = _life
	_units.camera = _camera
	add_child(_units)
	_units.set_process(false)
	_units._process(0.0)
	_buildings = auto_free(BuildingLayer.new())
	_buildings.runner = _runner
	_buildings.life = _life
	_buildings.camera = _camera
	add_child(_buildings)
	_buildings.set_process(false)
	_buildings._process(0.0)
	_air = auto_free(AirFx.new())
	_air.runner = _runner
	_air.camera = _camera
	_air.life = _life
	_air.building_layer = _buildings
	_air.unit_layer = _units
	_air.reveal_enemies = true
	add_child(_air)
	_air.set_process(false)
	_effects = auto_free(EffectsLayer.new())
	_effects.runner = _runner
	_effects.life = _life
	_effects.world_sort = _buildings.world_sort
	_effects.unit_layer = _units
	_effects.reveal_enemies = true
	_effects.clock = func() -> int: return int(LifeClock.tick_ms(_runner.snapshot.tick))
	add_child(_effects)
	_effects.set_process(false)
	_projectiles = auto_free(ProjectileLayer.new())
	_projectiles.runner = _runner
	_projectiles.life = _life
	_projectiles.world_sort = _buildings.world_sort
	_projectiles.unit_layer = _units
	_projectiles.reveal_enemies = true
	add_child(_projectiles)
	_projectiles.set_process(false)
	var snap: MatchSnapshot = _runner.snapshot
	snap.weapon_ids.clear()
	snap.weapon_ids.append_array([&"tank_cannon", &"rifle", &"rocket", &"artillery_gun"])
	snap.weapon_projectile_speed = PackedInt32Array([600, 0, 300, 300])
	Rig.at(_runner, 0, 0.0)
	_air._process(0.0)


func after_test() -> void:
	CommandQueue.clear()


func test_the_barrel_is_within_4_px_of_the_baked_tip_in_all_16_frames_of_every_turret() -> void:
	for row: Array in Art.TYPES:
		var barrel: Vector2 = DATA.muzzle_barrel[row[2]]
		var sheet: IsoSheetDef = Art.sheet_of(row)
		# A barrel that points along the screen's vertical (or, for an elevated rack, near it) is not
		# told from the body behind it by its silhouette: there the baked frame must only reach
		# the predicted tip, not stop at it.
		var elevated: bool = barrel.y > 15.0
		for dir: int in 16:
			var tip: float = Art.tip_art_px(sheet, row[3], dir, barrel)
			var line: Vector2 = Art.projected(Art.angle_of(dir), barrel.x)
			var predicted: float = line.length() * 2.0
			var sideways: float = absf(line.x) / line.length()
			var exact: bool = sideways >= (0.85 if elevated else 0.5)
			var note: String = (
				"%s d%02d: baked tip %.1f, predicted %.1f art px" % [row[2], dir, tip, predicted]
			)
			var off: float = tip - predicted
			if exact:
				off = absf(off)
			assert_float(off).override_failure_message(note).is_greater_equal(-TOLERANCE_ART_PX)
			if exact:
				assert_float(off).override_failure_message(note).is_less_equal(TOLERANCE_ART_PX)


func test_every_shipped_sheet_with_a_turret_or_head_has_a_barrel_and_is_measured_here() -> void:
	var measured: Array[StringName] = []
	for row: Array in Art.TYPES:
		measured.append(row[2])
	var found: int = 0
	for sheet: IsoSheetDef in IsoAtlas.load_sheets():
		if sheet.has_part(&"turret") or sheet.has_part(&"head"):
			found += 1
			var note: String = String(sheet.art_id)
			(
				assert_bool(DATA.muzzle_barrel.has(sheet.art_id))
				. override_failure_message(note)
				. is_true()
			)
			assert_bool(measured.has(sheet.art_id)).override_failure_message(note).is_true()
	assert_int(found).is_equal(Art.TYPES.size())
	assert_int(DATA.muzzle_barrel.size()).is_equal(found)


func test_the_point_is_the_pivot_plus_the_barrel_in_ground_tiles_lifted_by_its_rise() -> void:
	var barrel: Vector2 = Vector2(1.0, 6.0)
	var mount: Vector2 = Vector2(-8.0, -16.0)
	var east: Vector2 = Muzzle.point(5000, 5000, 9000, 5000, barrel, mount, 0.0)
	var expected: Vector2 = IsoProjection.ground_to_px(6000, 5000) + mount - Vector2(0.0, 6.0)
	assert_vector(east).is_equal_approx(expected, Vector2(0.001, 0.001))
	# The barrel foreshortens with the projection: a tile south is the same ground length, a
	# different length on the screen.
	var south: Vector2 = Muzzle.point(5000, 5000, 5000, 9000, barrel, Vector2.ZERO, 0.0)
	assert_vector(south).is_equal_approx(
		IsoProjection.ground_to_px(5000, 6000) - Vector2(0.0, 6.0), Vector2(0.001, 0.001)
	)
	# A target nearer than the barrel is long: the point is on its ground point; relief lifts.
	var near: Vector2 = Muzzle.point(5000, 5000, 5100, 5000, barrel, Vector2.ZERO, 3.0)
	assert_vector(near).is_equal_approx(
		IsoProjection.ground_to_px(5100, 5000) - Vector2(0.0, 9.0), Vector2(0.001, 0.001)
	)
	assert_float(Muzzle.ground_share(0, 0, 4000, 0, 1.0)).is_equal_approx(0.25, 0.0001)
	assert_float(Muzzle.ground_share(0, 0, 500, 0, 1.0)).is_equal(1.0)


func test_a_type_with_no_row_uses_the_default_barrel_at_the_sheets_muzzle_height() -> void:
	var fallback: Vector2 = Muzzle.barrel(DATA, &"rifle_squad", 11.0)
	assert_float(fallback.x).is_equal_approx(DATA.muzzle_default_tiles, 0.0001)
	assert_float(fallback.y).is_equal(11.0)
	assert_vector(Muzzle.barrel(DATA, &"heavy_tank", 11.0)).is_equal_approx(
		Vector2(1.17, 6.7), Vector2(0.0001, 0.0001)
	)


func test_the_flash_the_smoke_and_the_shell_start_from_one_point_for_one_shot() -> void:
	var from: Vector2i = Rig.position_of(_runner, Rig.HEAVY)
	var to: Vector2i = from + Vector2i(3000, 1000)
	var weapon: int = 0  # `tank_cannon`; the point comes from the shooter's type, not the weapon.
	var events: PackedInt32Array = Effects.shot(from, to, weapon, Rig.HEAVY, 99)
	var snap: MatchSnapshot = _runner.snapshot
	var row: int = snap.index_of(Rig.HEAVY)
	var expected: Vector2 = Muzzle.point(
		from.x,
		from.y,
		to.x,
		to.y,
		Muzzle.barrel(DATA, snap.type_ids[snap.type_index[row]], 14.0),
		Muzzle.mount_of(_buildings.world_sort, _units, snap, row),
		0.0
	)
	# The flash: the core's base (`muzzle_back_px` is 0).
	Rig.deliver(_runner, events, START)
	_effects._process(0.0)
	assert_vector(_effects.flashes.origin(1)).is_equal_approx(expected, Vector2(0.01, 0.01))
	# The smoke: the puff's base anchor.
	_air._process(0.0)
	var ring: FxRing = _air.puffs().ring
	assert_int(ring.count()).is_equal(1)
	assert_vector(ring.puff_at(0)).is_equal_approx(expected, Vector2(0.01, 0.01))
	# The shell: new in this tick, shown from the next, where it starts at alpha 0.
	var slot: int = 0
	snap.proj_id[slot] = 7
	snap.prev_proj_id[slot] = 0
	snap.proj_owner[slot] = 1
	snap.proj_weapon[slot] = weapon
	snap.proj_x[slot] = from.x
	snap.proj_y[slot] = from.y
	snap.prev_proj_x[slot] = from.x
	snap.prev_proj_y[slot] = from.y
	snap.proj_aim_x[slot] = to.x
	snap.proj_aim_y[slot] = to.y
	snap.proj_ticks[slot] = 5
	_projectiles._process(0.0)
	assert_int(_projectiles.active_count()).is_equal(0)  # Not drawn in its tick.
	snap.prev_proj_id[slot] = 7
	snap.proj_x[slot] = from.x + 600
	snap.proj_y[slot] = from.y + 200
	snap.events = PackedInt32Array()
	Rig.at(_runner, START + 1, 0.0)
	_projectiles._process(0.0)
	assert_int(_projectiles.active_count()).is_equal(1)
	assert_vector(_projectiles.quad_position(0)).is_equal_approx(expected, Vector2(0.01, 0.01))
	# And it joins the sim's path within `muzzle_blend_ticks`: at the end it is where it flies.
	Rig.at(_runner, START + 1 + DATA.muzzle_blend_ticks, 0.0)
	snap.tick = START + 1 + DATA.muzzle_blend_ticks
	_projectiles._process(0.0)
	var sim: Vector2 = IsoProjection.ground_to_px(from.x, from.y)
	assert_float(_projectiles.quad_position(0).distance_to(sim)).is_less(60.0)


func test_the_first_shot_of_a_target_turns_the_turret_to_the_shots_line_at_once() -> void:
	var from: Vector2i = Rig.position_of(_runner, Rig.HEAVY)
	var to: Vector2i = from + Vector2i(-2000, 3000)
	var bearing: float = atan2(float(to.y - from.y), float(to.x - from.x))
	var row: int = _runner.snapshot.index_of(Rig.HEAVY)
	assert_float(_units.turret_angle(row)).is_not_equal(bearing)  # It rests on the hull's heading.
	Rig.deliver(_runner, Effects.shot(from, to, 0, Rig.HEAVY, 99), START)
	_units._process(0.0)
	assert_float(_units.turret_angle(row)).is_equal_approx(bearing, 0.0001)
	var dir: int = UnitLayer.frame_of(bearing, 16)
	assert_int(_units._frames[row * 2 + 1]).is_equal(dir)  # The turret frame of the shot's line.
	# The flash then stands on that barrel's tip: the baked frame's tip along the line is the
	# barrel's length from the pivot (the table test above holds it for all 16 frames).
	_effects._process(0.0)
	var pivot: Vector2 = (
		IsoProjection.ground_to_px(from.x, from.y)
		+ Muzzle.mount_of(_buildings.world_sort, _units, _runner.snapshot, row)
	)
	var tip: Vector2 = _effects.flashes.origin(1)
	var line: Vector2 = Art.projected(bearing, DATA.muzzle_barrel[&"heavy_tank"].x)
	assert_vector(tip - pivot).is_equal_approx(
		line - Vector2(0.0, DATA.muzzle_barrel[&"heavy_tank"].y), Vector2(0.5, 0.5)
	)


## Writes shell `id` into `slot` as the sim launches it: new in this tick, at the shooter's point.
func _new_shell(
	slot: int, id: int, from: Vector2i, to: Vector2i, weapon: int, owner_id: int = 1
) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.proj_id[slot] = id
	snap.prev_proj_id[slot] = 0
	snap.proj_owner[slot] = owner_id
	snap.proj_weapon[slot] = weapon
	snap.proj_x[slot] = from.x
	snap.proj_y[slot] = from.y
	snap.prev_proj_x[slot] = from.x
	snap.prev_proj_y[slot] = from.y
	snap.proj_aim_x[slot] = to.x
	snap.proj_aim_y[slot] = to.y
	snap.proj_ticks[slot] = 5


## The shell of `slot` one tick on, shown at alpha 0 (where it starts).
func _show_next_tick(slot: int, from: Vector2i, tick: int) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.prev_proj_id[slot] = snap.proj_id[slot]
	snap.proj_x[slot] = from.x + 600
	snap.proj_y[slot] = from.y + 200
	Rig.at(_runner, tick, 0.0)
	_projectiles._process(0.0)


## The heavy tank's point with its hull facing east (what it still does after the removal).
func _expected_muzzle_east(shooter: int, from: Vector2i, to: Vector2i, lift: float) -> Vector2:
	var snap: MatchSnapshot = _runner.snapshot
	var sheet: IsoSheetDef = _buildings.world_sort.sheet(
		snap.type_ids[snap.type_index[snap.index_of(shooter)]]
	)
	return Muzzle.point(
		from.x,
		from.y,
		to.x,
		to.y,
		Muzzle.barrel(DATA, sheet.art_id, lift),
		sheet.mount(UnitLayer.D_EAST) * WorldSort.ART_SCALE,
		0.0
	)


func _expected_muzzle(shooter: int, from: Vector2i, to: Vector2i, lift: float) -> Vector2:
	var snap: MatchSnapshot = _runner.snapshot
	var row: int = snap.index_of(shooter)
	return Muzzle.point(
		from.x,
		from.y,
		to.x,
		to.y,
		Muzzle.barrel(DATA, Muzzle.art_id(_buildings.world_sort, snap, row), lift),
		Muzzle.mount_of(_buildings.world_sort, _units, snap, row),
		0.0
	)


## The tick of the stale-rows cases: the light tank (row 0) dies and every row after it moves up
## one, so the enemy tank stands on the row of the unit before it, whose heading in the unit
## layer's lists is not its own until the rows are merged. Returns the shot's two points.
func _tick_with_a_removal_and_a_shot() -> Array[Vector2i]:
	var before: int = _runner.snapshot.index_of(Rig.ENEMY_TANK)
	_units._heading[before - 1] = 2.0  # Where the enemy tank will stand: another hull's.
	_runner.world.hp[_runner.world.index_of(Rig.LIGHT)] = 0
	_runner.run_ticks(1)
	var snap: MatchSnapshot = _runner.snapshot
	assert_int(snap.index_of(Rig.LIGHT)).is_equal(-1)
	assert_int(snap.index_of(Rig.ENEMY_TANK)).is_equal(before - 1)
	var from: Vector2i = Rig.position_of(_runner, Rig.ENEMY_TANK)
	var to: Vector2i = from + Vector2i(3000, 1000)
	Rig.deliver(_runner, Effects.shot(from, to, 0, Rig.ENEMY_TANK, 99), START)
	return [from, to]


func test_a_flash_in_a_tick_that_removed_a_unit_uses_the_shooters_own_hull_frame() -> void:
	# Nothing else syncs the unit layer's rows before the effects layer's `ticked` handler here.
	_runner.ticked.disconnect(_air._on_ticked)
	_runner.ticked.disconnect(_effects._on_ticked)
	var shot: Array[Vector2i] = _tick_with_a_removal_and_a_shot()
	_effects._on_ticked(START)  # The tick's handler, before the unit layer's frame.
	_effects._process(0.0)
	var expected: Vector2 = _expected_muzzle_east(Rig.ENEMY_TANK, shot[0], shot[1], 14.0)
	assert_vector(_effects.flashes.origin(1)).is_equal_approx(expected, Vector2(0.01, 0.01))
	# A row past the end of the layer's lists is the unit layer's answer too, not an error.
	assert_float(_units.heading(9999)).is_equal(0.0)


func test_the_smoke_in_a_tick_that_removed_a_unit_uses_the_shooters_own_hull_frame() -> void:
	_runner.ticked.disconnect(_air._on_ticked)
	_runner.ticked.disconnect(_effects._on_ticked)
	var shot: Array[Vector2i] = _tick_with_a_removal_and_a_shot()
	var puffs: PuffFx = _air.puffs()
	puffs.build(_runner.snapshot, _buildings.world_sort)
	puffs.read(_life)
	var everywhere: Rect2 = Rect2(-1.0e6, -1.0e6, 2.0e6, 2.0e6)
	puffs.emit(
		_runner.snapshot, _life, everywhere, _buildings, _units, Transform2D.IDENTITY, 1, true
	)
	var expected: Vector2 = _expected_muzzle_east(Rig.ENEMY_TANK, shot[0], shot[1], 14.0)
	assert_int(puffs.ring.count()).is_equal(1)
	assert_vector(puffs.ring.puff_at(0)).is_equal_approx(expected, Vector2(0.01, 0.01))


func test_the_shell_of_a_tick_that_removed_a_unit_starts_at_the_same_point() -> void:
	var shot: Array[Vector2i] = _tick_with_a_removal_and_a_shot()
	_units._process(0.0)
	_new_shell(0, 7, shot[0], shot[1], 0, 2)
	_projectiles._process(0.0)
	_show_next_tick(0, shot[0], START + 1)
	assert_vector(_projectiles.quad_position(0)).is_equal_approx(
		_expected_muzzle_east(Rig.ENEMY_TANK, shot[0], shot[1], 14.0), Vector2(0.01, 0.01)
	)


func test_a_shell_takes_the_shot_of_its_own_aim_and_owner_not_another_at_the_same_point() -> void:
	var from: Vector2i = Rig.position_of(_runner, Rig.HEAVY)
	var west: Vector2i = from + Vector2i(-3000, 0)
	var east: Vector2i = from + Vector2i(3000, 0)
	# Two shooters of the same weapon on one point fire in opposite directions in one tick.
	var events: PackedInt32Array = Effects.shot(from, west, 0, Rig.HEAVY, 98)
	events.append_array(Effects.shot(from, east, 0, Rig.LIGHT, 99))
	Rig.deliver(_runner, events, START)
	_units._process(0.0)
	_new_shell(0, 7, from, east, 0)
	_projectiles._process(0.0)
	_show_next_tick(0, from, START + 1)
	var expected: Vector2 = _expected_muzzle(Rig.LIGHT, from, east, 14.0)
	assert_vector(_projectiles.quad_position(0)).is_equal_approx(expected, Vector2(0.01, 0.01))
	# And the same shell with the other aim starts at the other barrel's tip.
	Rig.deliver(_runner, events, START + 2)
	_new_shell(1, 8, from, west, 0)
	_projectiles._process(0.0)
	_show_next_tick(1, from, START + 3)
	var other: Vector2 = _expected_muzzle(Rig.HEAVY, from, west, 14.0)
	var found: bool = false
	for index: int in _projectiles.active_count():
		if _projectiles.quad_slot(index) == 1:
			found = true
			assert_vector(_projectiles.quad_position(index)).is_equal_approx(
				other, Vector2(0.01, 0.01)
			)
	assert_bool(found).is_true()


func test_a_new_shell_is_looked_up_once_not_in_every_frame_of_its_tick() -> void:
	var from: Vector2i = Rig.position_of(_runner, Rig.HEAVY)
	var to: Vector2i = from + Vector2i(3000, 1000)
	Rig.deliver(_runner, Effects.shot(from, to, 0, Rig.HEAVY, 99), START)
	_new_shell(0, 7, from, to, 0)
	_projectiles._process(0.0)
	assert_int(_projectiles._mz_seen[0]).is_equal(7)
	_runner.snapshot.events = PackedInt32Array()  # A second frame of the tick finds no events:
	_projectiles._process(0.0)  # it must not look again (and lose the note).
	_show_next_tick(0, from, START + 1)
	assert_vector(_projectiles.quad_position(0)).is_equal_approx(
		_expected_muzzle(Rig.HEAVY, from, to, 14.0), Vector2(0.01, 0.01)
	)


func test_the_launch_offset_has_a_ground_part_for_the_shadow_and_a_height_part() -> void:
	var from: Vector2i = Rig.position_of(_runner, Rig.HEAVY)
	var to: Vector2i = from + Vector2i(3000, 1000)
	Rig.deliver(_runner, Effects.shot(from, to, 0, Rig.HEAVY, 99), START)
	_units._process(0.0)
	_new_shell(0, 7, from, to, 0)
	_projectiles._process(0.0)
	var snap: MatchSnapshot = _runner.snapshot
	var row: int = snap.index_of(Rig.HEAVY)
	var barrel: Vector2 = DATA.muzzle_barrel[&"heavy_tank"]
	var mount: Vector2 = Muzzle.mount_of(_buildings.world_sort, _units, snap, row)
	var ground: Vector2 = IsoProjection.ground_to_px(from.x, from.y)
	var on_ground: Vector2 = Muzzle.ground_end(from.x, from.y, to.x, to.y, barrel.x) - ground
	assert_vector(_projectiles._mz_off[0]).is_equal_approx(
		on_ground + Vector2(mount.x, 0.0), Vector2(0.01, 0.01)
	)
	# Together they are the whole way from the sim's start (lifted by the muzzle height) to the tip.
	var total: Vector2 = _projectiles._mz_off[0] + Vector2(0.0, _projectiles._mz_up[0])
	var lift: float = SpriteLift.muzzle_lift_px(
		snap.weapon_ids, 0, _buildings.world_sort.muzzle_px(0)
	)
	var start: Vector2 = ground - Vector2(0.0, lift)
	assert_vector(start + total).is_equal_approx(
		_expected_muzzle(Rig.HEAVY, from, to, 14.0), Vector2(0.01, 0.01)
	)


func test_the_barrel_row_is_looked_up_by_the_art_a_type_wears() -> void:
	var sort: WorldSort = _buildings.world_sort
	var snap: MatchSnapshot = _runner.snapshot
	var row: int = snap.index_of(Rig.HEAVY)
	assert_str(Muzzle.art_id(sort, snap, row)).is_equal("heavy_tank")
	assert_str(Muzzle.art_id(sort, snap, -1)).is_equal("")
	sort._art_alias[&"heavy_tank"] = &"light_tank"  # A type that wears another's art.
	assert_str(Muzzle.art_id(sort, snap, row)).is_equal("light_tank")
	assert_vector(Muzzle.barrel(DATA, Muzzle.art_id(sort, snap, row), 1.0)).is_equal_approx(
		DATA.muzzle_barrel[&"light_tank"], Vector2(0.0001, 0.0001)
	)
