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
