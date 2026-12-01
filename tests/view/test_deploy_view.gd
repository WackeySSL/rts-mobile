extends GdUnitTestSuite
## The HQ vehicle's fold-out in the view (plan P863, ADR 0063 section 9, `DeployView`): the brace
## frames and the turn to the deploy heading (`UnitLayer`), the rise of the Headquarters' body in
## region trims behind the dust (`BuildingLayer`), the hide at half time, whole at the swap, flag 6
## drawing nothing, `reduced`, a resume, an enemy through the fog, and a frame path that allocates
## nothing. The set-up is armed on the world as the sim leaves it (`Deploy.run`'s fields) and the
## swap is the sim's own (`Deploy.finish`); a frame is a snapshot tick and an alpha, as everywhere
## in the life suites. Fixture: a 32 x 32 map, player 1's Spudder (the Ironward HQ vehicle) at tile
## (6, 6) and a tanker (a hull with art, standing in for the vehicle until P857), player 2's Hubcar
## at (20, 20).

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const Recoil: GDScript = preload("res://tests/view/support/recoil_rig.gd")
const SourceScan: GDScript = preload("res://tests/view/support/source_scan.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const SCRIPT_PATH: String = "res://game/view/DeployView.gd"
const FRAME_PATH: Array[String] = [
	"play",
	"_play_rise",
	"_find",
	"progress",
	"hull_step",
	"rise_step",
	"setting_up",
	"heading_rad",
	"brace_part",
	"brace_frame",
]
const ALLOCATING: Array[String] = [
	"Array(",
	".new(",
	".append",
	".push_back(",
	".resize(",
	".duplicate(",
	"func(",
	"{",
	"[]",
	"= [",
	": Array",
]
const FOSSIL_SPOT: Vector2i = Vector2i(5, 5)  ## The footprint of player 1's set-up, top-left tile.
const RENEW_SPOT: Vector2i = Vector2i(19, 19)
const STEPS: int = 6

var _runner: MatchRunner
var _sort: WorldSort
var _life: LifeSettings
var _buildings: BuildingLayer
var _units: UnitLayer
var _air: AirFx
var _camera: RtsCamera
var _start: int = 0  ## The tick a set-up began.
var _total: int = 0  ## Its length in ticks.
var _reveal: bool = true  ## Whether the layers show every enemy whatever the fog says.
var _bake: float = 1.0  ## The sorted world's bake scale (a test may lower it before `_open`).
var _window_size_before: Vector2i  ## Restored after each test: one sets every ScreenSizes size.


func before_test() -> void:
	_window_size_before = get_window().size
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	_life = Recoil.calmed(null)
	_bake = 1.0


func after_test() -> void:
	UiStateGuard.restore(get_window(), _window_size_before)
	CommandQueue.clear()


func test_the_brace_and_the_rise_follow_the_set_ups_progress_from_the_snapshot_alone() -> void:
	_open()
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	var snap: MatchSnapshot = _runner.snapshot
	assert_int(_total).is_equal(45)
	assert_bool(DeployView.setting_up(snap, row)).is_true()
	# 40 % bracing in 3 frames, the last held until 50 %, then hidden.
	var braces: Array[Array] = [[0.0, 0], [0.1, 0], [0.14, 1], [0.27, 2], [0.4, 2], [0.49, 2]]
	for case: Array in braces:
		assert_int(DeployView.hull_step(snap, row, _ms(case[0]), _life)).is_equal(case[1])
	assert_int(DeployView.hull_step(snap, row, _ms(0.5), _life)).is_equal(DeployView.HIDDEN)
	assert_int(DeployView.hull_step(snap, row, _ms(0.99), _life)).is_equal(DeployView.HIDDEN)
	# The rise: nothing before the hide, then 6 equal shares, whole for the last.
	var rises: Array[Array] = [
		[0.49, 0], [0.5, 1], [0.58, 1], [0.59, 2], [0.7, 3], [0.9, 5], [0.92, 6]
	]
	for case: Array in rises:
		assert_int(DeployView.rise_step(snap, row, _ms(case[0]), _life)).is_equal(case[1])
	assert_int(DeployView.rise_step(snap, row, _ms(1.0), _life)).is_equal(STEPS)
	snap.ready_tick[row] = 0  # No set-up: nothing to draw.
	assert_int(DeployView.hull_step(snap, row, _ms(0.7), _life)).is_equal(DeployView.NONE)


func test_the_numbers_come_from_the_settings_not_from_the_code() -> void:
	_open()
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	var snap: MatchSnapshot = _runner.snapshot
	_life.deploy_brace_frames = 5
	_life.deploy_brace_percent = 20
	_life.deploy_hide_percent = 30
	_life.deploy_rise_steps = 2
	assert_int(DeployView.hull_step(snap, row, _ms(0.19), _life)).is_equal(4)
	assert_int(DeployView.hull_step(snap, row, _ms(0.3), _life)).is_equal(DeployView.HIDDEN)
	assert_int(DeployView.rise_step(snap, row, _ms(0.3), _life)).is_equal(1)
	assert_int(DeployView.rise_step(snap, row, _ms(0.7), _life)).is_equal(2)
	var file: LifeSettings = load("res://data/life_settings.tres") as LifeSettings
	(
		assert_array(
			[
				file.deploy_brace_percent,
				file.deploy_brace_frames,
				file.deploy_hide_percent,
				file.deploy_rise_steps
			]
		)
		. is_equal([40, 3, 50, 6])
	)


func test_the_hull_turns_to_the_deploy_heading_and_shows_the_brace_steps_in_that_one_heading(
) -> void:
	_open()
	var row: int = _arm_tanker(FOSSIL_SPOT)
	var sheet: IsoSheetDef = _sort.sheet(
		_runner.snapshot.type_ids[_runner.snapshot.type_index[row]]
	)
	var hull: Sprite2D = _units.rig(row).get_node("Hull")
	_frame(0.02)
	_frame(0.02, 1.0)  # A long frame: the turn is done.
	var want: float = deg_to_rad(float(_life.deploy_heading_degrees))
	assert_float(_units.heading(row)).is_equal_approx(want, 1e-6)
	var dir: int = UnitLayer.frame_of(want, sheet.counts[0])
	var steps: Array[Array] = [[0.05, 0], [0.2, 1], [0.35, 2], [0.45, 2]]
	for case: Array in steps:
		_frame(case[0], 0.0)
		assert_int((_units.rig(row) as UnitLayer.Rig).brace).is_equal(case[1])
		# The tanker has no brace part: the hull's own frame of the heading for every step.
		assert_that(hull.region_rect).is_equal(
			Rect2(_sort.atlas.frame_region(_sort.base_of(sheet, &"hull", dir, 1), 0))
		)
		assert_bool(_units.rig(row).visible).is_true()


func test_a_real_brace_part_shows_its_frames_in_the_deploy_heading_and_the_hull_comes_back(
) -> void:
	_open()
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	var sheet: IsoSheetDef = _sort.sheet(&"fossil_hq_vehicle")
	var hull: Sprite2D = _units.rig(row).get_node("Hull")
	var heading: int = UnitLayer.frame_of(DeployView.heading_rad(_life), sheet.counts[0])
	assert_int(sheet.brace_dir).override_failure_message("art and view heading").is_equal(heading)
	assert_int(DeployView.brace_dir(sheet, 3)).is_equal(heading)
	assert_str(DeployView.brace_part(sheet)).is_equal("brace")
	_frame(0.02)
	_frame(0.02, 1.0)
	var rest_region: Rect2 = Rect2(
		_sort.atlas.frame_region(_sort.base_of(sheet, &"hull", heading, 1), 0)
	)
	var rest_scale: float = WorldSort.ART_SCALE / _sort.texels(sheet, &"hull").x
	for step: int in 3:
		_frame([0.05, 0.2, 0.35][step], 0.0)
		var base: int = _sort.base_of(sheet, &"brace", heading, 1)
		assert_that(hull.region_rect).is_equal(Rect2(_sort.atlas.frame_region(base, step)))
		assert_bool(hull.visible).is_true()
		var per_px: Vector2 = _sort.texels(sheet, &"brace")
		assert_float(hull.scale.x).is_equal_approx(WorldSort.ART_SCALE / per_px.x, 1e-6)
	assert_that(hull.region_rect).is_not_equal(rest_region)
	_runner.snapshot.ready_tick[row] = 0  # The set-up ended: the hull's own picture again.
	_frame(0.6)
	assert_int((_units.rig(row) as UnitLayer.Rig).brace).is_equal(-1)
	assert_float(hull.scale.x).is_equal_approx(rest_scale, 1e-6)
	assert_that(hull.region_rect).is_equal(rest_region)


func test_the_vehicle_hides_at_half_time_and_comes_back_to_its_hull_if_the_set_up_ends() -> void:
	_open()
	var row: int = _arm_tanker(FOSSIL_SPOT)
	_frame(0.02, 1.0)
	_frame(0.45)
	assert_bool(_units.rig(row).visible).is_true()
	_frame(0.5)
	assert_bool(_units.rig(row).visible).is_false()
	_runner.snapshot.ready_tick[row] = 0  # The set-up ended without a swap (refused or retargeted).
	_frame(0.6)
	assert_bool(_units.rig(row).visible).is_true()
	assert_int((_units.rig(row) as UnitLayer.Rig).brace).is_equal(-1)


func test_the_hqs_body_rises_in_six_trims_by_region_with_its_foot_on_the_ground() -> void:
	_open()
	var vehicle: int = Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle")
	var row: int = _arm(vehicle, FOSSIL_SPOT)
	var id: int = _runner.snapshot.unit_id[row]
	var deploy: DeployView = _buildings.deploy()
	_frame(0.3)
	assert_int(deploy.count()).is_equal(0)  # Not yet braced.
	_frame(0.41)  # The dust and the node start where the bracing ends; the body is not up yet.
	assert_int(deploy.count()).is_equal(1)
	var node: Node2D = deploy.node_of(id)
	var body: Sprite2D = node.get_child(0)
	assert_bool(node.visible).is_false()
	assert_object(node.get_parent()).is_same(_sort)
	var cases: Array[Array] = [[0.5, 1], [0.59, 2], [0.7, 3], [0.8, 4], [0.9, 5], [0.95, 6]]
	var heights: Array[float] = []
	var feet: Array[float] = []
	for case: Array in cases:
		_frame(case[0])
		assert_int(deploy.step_of(id)).is_equal(case[1])
		assert_bool(node.visible).is_true()
		heights.append(body.region_rect.size.y)
		feet.append(body.offset.y + body.region_rect.size.y)  # The foot, in the picture's texels.
	var whole: Rect2 = body.region_rect  # The last step is the whole picture.
	assert_that(whole).is_equal(Rect2(_sort.atlas.region(&"headquarters", &"hull", -1, 0)))
	assert_float(whole.size.y).is_equal(roundf(whole.size.y))  # Whole texel rows.
	assert_float(heights[0]).is_equal_approx(whole.size.y / STEPS, 1.0)
	for at: int in feet.size():
		assert_float(feet[at]).is_equal_approx(feet[feet.size() - 1], 1e-3)  # The foot stays put.
		if at > 0:
			assert_float(heights[at]).is_greater(heights[at - 1])  # Each step shows more rows.


func test_at_the_swap_the_hq_stands_whole_where_the_rise_stood_and_the_vehicle_leaves_no_trace(
) -> void:
	_open()
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	var id: int = _runner.snapshot.unit_id[row]
	var deploy: DeployView = _buildings.deploy()
	_frame(0.97)
	var node: Node2D = deploy.node_of(id)
	var body: Sprite2D = node.get_child(0)
	var seen: Array = [body.region_rect, body.offset, body.scale, node.position + body.position]
	var buildings: int = _buildings.building_count()
	var craters: int = _buildings.decals.crater_count()
	var swapped: int = -1
	for _tick: int in _total + 3:  # The sim's own swap (`Deploy.finish`).
		_runner.run_ticks(1)
		if _runner.snapshot.index_of(id) < 0:
			swapped = _runner.snapshot.tick
			break
	assert_int(swapped).is_equal(_start + _total)
	var flag: int = BuildingCollapse.died_flag(_runner.snapshot, id)
	assert_int(flag).is_equal(Removal.FLAG_DEPLOYED)
	Recoil.at(_runner, swapped, 0.0)
	_buildings._process(0.0)
	_units._process(0.0)
	assert_int(_buildings.building_count()).is_equal(buildings + 1)
	assert_int(deploy.count()).is_equal(0)  # The rise is freed in the frame the real one appears.
	assert_object(node.get_parent()).is_null()
	var hq: int = _runner.snapshot.index_of(_hq_id(FOSSIL_SPOT))
	var real: Node2D = _buildings.building(_runner.snapshot.unit_id[hq])
	var real_body: Sprite2D = real.get_node("Body")
	assert_that(real_body.region_rect).is_equal(seen[0])
	assert_that(real_body.offset).is_equal(seen[1])
	assert_that(real_body.scale).is_equal(seen[2])
	assert_that(real.position + real_body.position).is_equal(seen[3])
	assert_int(_buildings.collapse().count()).is_equal(0)  # A flag 6 is no collapse.
	assert_int(_buildings.decals.crater_count()).is_equal(craters)
	assert_int(_units.rig_count()).is_equal(
		_runner.snapshot.unit_count() - _buildings.building_count()
	)


func test_rows_of_dust_on_the_cut_line_start_where_the_bracing_ends_and_reduced_has_one_puff(
) -> void:
	_open()
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	var id: int = _runner.snapshot.unit_id[row]
	var puffs: int = _life.deploy_dust_puffs
	_frame(0.3)
	assert_int(_air.collapses().ring.count()).is_equal(0)
	_frame(0.41)  # The first row, where the bracing ends.
	assert_int(_air.collapses().ring.count()).is_equal(puffs)
	assert_int(_air.collapses().count()).is_equal(0)  # Puffs only: no collapse, flash or fire.
	_frame(0.55)
	var rising: Node2D = _buildings.deploy().node_of(id)
	var picture: Sprite2D = rising.get_child(0)
	# The cut edge: the bottom of the drawn picture, which every puff sits on.
	var cut_y: float = (
		rising.position.y + picture.position.y + picture.get_rect().end.y * picture.scale.y
	)
	var xs: Array[float] = []
	for index: int in _air.collapses().ring.count():
		assert_int(_air.collapses().ring.puff_style(index)).is_equal(CollapseFx.Style.DUST)
		assert_float(_air.collapses().ring.puff_at(index).y).is_equal_approx(cut_y, 1.0)
		xs.append(_air.collapses().ring.puff_at(index).x)
	assert_int(xs.size() % puffs).is_equal(0)
	assert_int(xs.size()).is_greater(puffs)  # Rows keep coming: denser than one ring.
	var spread: float = xs.max() - xs.min()
	assert_float(spread).is_greater(0.0)
	_frame(0.99)
	var rows_due: int = (
		floori(
			(
				(
					_ms(0.99)
					- LifeClock.tick_ms(_start + (_total * _life.deploy_brace_percent + 99) / 100)
				)
				/ float(_life.deploy_dust_gap_ms)
			)
		)
		+ 1
	)
	assert_int(_buildings.deploy().waves_of(id)).is_equal(rows_due)
	_open(true)
	row = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	id = _runner.snapshot.unit_id[row]
	_frame(0.45)
	assert_int(_buildings.deploy().count()).is_equal(0)  # No node before the hide.
	assert_int(_air.collapses().ring.count()).is_equal(0)
	_frame(0.5)
	var node: Node2D = _buildings.deploy().node_of(id)
	var body: Sprite2D = node.get_child(0)
	assert_bool(node.visible).is_true()  # Whole at once, no trim.
	assert_int(_buildings.deploy().step_of(id)).is_equal(STEPS)
	assert_that(body.region_rect).is_equal(
		Rect2(_sort.atlas.region(&"headquarters", &"hull", -1, 0))
	)
	assert_int(_air.collapses().ring.count()).is_equal(1)  # One puff.
	assert_int(_air.collapses().ring.puff_style(0)).is_equal(CollapseFx.Style.DUST)
	assert_int(_air.collapses().count()).is_equal(0)  # No ring of dust, no collapse.
	_frame(0.7)
	_frame(0.9)
	assert_int(_air.collapses().ring.count()).is_less_equal(1)  # Never a second puff.
	assert_int(_buildings.deploy().step_of(id)).is_equal(STEPS)


func test_a_resume_draws_the_same_picture_as_a_match_that_played_up_to_it() -> void:
	_open()
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	var id: int = _runner.snapshot.unit_id[row]
	for done: float in [0.2, 0.45, 0.55]:
		_frame(done)
	_frame(0.75)
	var played: Node2D = _buildings.deploy().node_of(id)
	var played_body: Sprite2D = played.get_child(0)
	var picture: Array = [
		_buildings.deploy().step_of(id),
		played_body.region_rect,
		played_body.offset,
		played.position,
		played.visible,
		_units.rig(row).visible,
	]
	_close()
	_open_layers()  # A fresh view over the same snapshot: a resume.
	_frame(0.75)
	var fresh: Node2D = _buildings.deploy().node_of(id)
	var fresh_body: Sprite2D = fresh.get_child(0)
	(
		assert_array(
			[
				_buildings.deploy().step_of(id),
				fresh_body.region_rect,
				fresh_body.offset,
				fresh.position,
				fresh.visible,
				_units.rig(row).visible,
			]
		)
		. is_equal(picture)
	)


func test_an_enemy_in_set_up_shows_the_same_picture_once_its_footprint_is_seen() -> void:
	_open(false, false)  # The fog counts.
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"renew_hq_vehicle"), RENEW_SPOT)
	var id: int = _runner.snapshot.unit_id[row]
	assert_int(_runner.snapshot.owner[row]).is_equal(2)
	Rig.see(_runner.snapshot, 1, [])
	_frame(0.45)
	_frame(0.8)
	var deploy: DeployView = _buildings.deploy()
	assert_int(deploy.count()).is_equal(1)
	assert_bool(deploy.node_of(id).visible).is_false()  # Unseen: nothing shows.
	assert_int(_air.collapses().count()).is_equal(0)  # And no dust tells where it is.
	assert_bool(_units.rig(row).visible).is_false()
	var tiles: Array = []
	for col: int in range(RENEW_SPOT.x, RENEW_SPOT.x + 3):
		tiles.append(Vector2i(col, RENEW_SPOT.y + 1))
	Rig.see(_runner.snapshot, 1, tiles)
	_frame(0.8)
	assert_bool(deploy.node_of(id).visible).is_true()
	var own: int = _rise_of_fraction(0.8)
	assert_int(deploy.step_of(id)).is_equal(own)
	assert_int(own).is_equal(DeployView.rise_step(_runner.snapshot, row, _ms(0.8), _life))
	assert_int(DeployView.hull_step(_runner.snapshot, row, _ms(0.8), _life)).is_equal(
		DeployView.HIDDEN
	)


func test_a_vehicle_that_dies_in_set_up_frees_its_rise_and_the_picture_does_not_move_on_a_resize(
) -> void:
	_open()
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	var id: int = _runner.snapshot.unit_id[row]
	_frame(0.7)
	var node: Node2D = _buildings.deploy().node_of(id)
	var seen: Array = [
		_buildings.deploy().step_of(id), node.position, node.get_child(0).region_rect
	]
	# The picture is the world's: no window size or dp moves it (landscape or portrait).
	for size: Vector2i in ScreenSizes.ALL:
		get_window().size = size
		_frame(0.7)
		(
			assert_array(
				[_buildings.deploy().step_of(id), node.position, node.get_child(0).region_rect]
			)
			. is_equal(seen)
		)
	_runner.world.hp[_runner.world.index_of(id)] = 0
	_runner.run_ticks(1)
	_buildings._process(0.0)
	assert_int(_buildings.deploy().count()).is_equal(0)
	assert_object(node.get_parent()).is_null()


func test_the_frame_path_allocates_nothing() -> void:
	for name: String in FRAME_PATH:
		var code: String = SourceScan.function(SCRIPT_PATH, name)
		assert_int(code.count("\n")).is_greater(2)
		for token: String in ALLOCATING:
			var note: String = "%s makes an array or grows one with %s" % [name, token]
			assert_bool(code.contains(token)).override_failure_message(note).is_false()
	_open()
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	var deploy: DeployView = _buildings.deploy()
	_frame(0.7)
	var snap: MatchSnapshot = _runner.snapshot
	var before: int = roundi(Performance.get_monitor(Performance.OBJECT_COUNT))
	for frame: int in 200:
		var now: float = _ms(0.5 + 0.4 * float(frame) / 200.0)
		deploy.play(snap, now, 1, true, _life, _air)
		DeployView.hull_step(snap, row, now, _life)
	assert_int(roundi(Performance.get_monitor(Performance.OBJECT_COUNT))).is_equal(before)


## A match of the fixture: layers over a shared sorted world, an `AirFx` wired to the collapses.
func _open(reduced: bool = false, reveal: bool = true) -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "headquarters", 2, 2),
		Rig.spawn(2, "renew_hq", 26, 26),
		Rig.spawn(1, "fossil_hq_vehicle", 6, 6),
		Rig.spawn(1, "harvester", 12, 12),
		Rig.spawn(2, "renew_hq_vehicle", 20, 20),
	]
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_life.reduced = reduced
	_reveal = reveal
	_open_layers()


func _open_layers() -> void:
	_sort = auto_free(WorldSort.new())
	_sort.runner = _runner
	_sort.bake_scale = _bake
	add_child(_sort)
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_buildings = auto_free(BuildingLayer.new())
	_buildings.runner = _runner
	_buildings.world_sort = _sort
	_buildings.camera = _camera
	_buildings.life = _life
	_buildings.reveal_enemies = _reveal
	add_child(_buildings)
	_buildings.set_process(false)
	_units = auto_free(UnitLayer.new())
	_units.runner = _runner
	_units.world_sort = _sort
	_units.camera = _camera
	_units.life = _life
	_units.reveal_enemies = _reveal
	add_child(_units)
	_units.set_process(false)
	_air = auto_free(AirFx.new())
	_air.runner = _runner
	_air.camera = _camera
	_air.life = _life
	_air.building_layer = _buildings
	add_child(_air)
	_air.set_process(false)
	_air.collapses().read(_life)  # The ring the first tick of a match sizes.
	_buildings._process(0.0)
	_units._process(0.0)


func _close() -> void:
	for node: Node in [_air, _units, _buildings, _camera, _sort]:
		node.queue_free()
		remove_child(node)


## Starts the set-up of the HQ vehicle in `row` on the footprint at `spot`, as `Deploy.run` leaves
## it, and publishes it with one tick. Returns the row (the rows do not move).
func _arm(row: int, spot: Vector2i) -> int:
	var world: World = _runner.world
	var type: int = world.type_index[row]
	_total = world.type_deploy_ticks[type]
	var hq: int = world.type_deploys_to[type]
	var side: int = world.type_foot_w[hq]
	world.pos_x[row] = spot.x * 1000 + side * 500
	world.pos_y[row] = spot.y * 1000 + side * 500
	world.order[row] = World.Order.IDLE
	world.carry_mode[row] = Deploy.DEPLOYING
	world.deploy_cell[row] = spot.y * world.map_cols + spot.x + 1
	world.ready_tick[row] = world.tick + 1 + _total
	Buildings.block(world, spot.x, spot.y, side, side)
	_runner.run_ticks(1)
	_start = _runner.snapshot.tick
	_buildings._process(0.0)
	_units._process(0.0)
	return row


## The tanker, patched to deploy to the Headquarters on the footprint at `spot`: a vehicle with art
## in the snapshot (the unit layer reads the snapshot only).
func _arm_tanker(spot: Vector2i) -> int:
	var snap: MatchSnapshot = _runner.snapshot
	var row: int = Rig.row_of(snap, &"harvester")
	var type: int = snap.type_index[row]
	_total = 45
	snap.type_deploys_to[type] = snap.type_ids.find(&"headquarters")
	snap.type_deploy_ticks[type] = _total
	snap.deploy_cell[row] = spot.y * snap.map_cols + spot.x + 1
	_start = snap.tick
	snap.ready_tick[row] = _start + _total
	_units._process(0.0)
	return row


## Draws a frame at `done` (0 to 1) of the set-up, `alpha` into its tick.
func _frame(done: float, alpha: float = 0.0) -> void:
	var at: float = float(_start) + float(_total) * done
	Recoil.at(_runner, floori(at), at - floorf(at))
	_buildings._process(0.0)
	_units._process(alpha)
	_air.collapses().ring.compact(LifeClock.ms(_runner.snapshot, 0.0))


## Match time at `done` of the set-up, ms.
func _ms(done: float) -> float:
	return LifeClock.tick_ms(_start) + LifeClock.tick_ms(_total) * done


func _rise_of_fraction(done: float) -> int:
	var hide: float = float(_life.deploy_hide_percent) / 100.0
	return mini(floori((done - hide) / (1.0 - hide) * STEPS) + 1, STEPS)


## The unit id of the Headquarters standing on the footprint at `spot`.
func _hq_id(spot: Vector2i) -> int:
	var snap: MatchSnapshot = _runner.snapshot
	var at: Vector2i = Vector2i(spot.x * 1000 + 1500, spot.y * 1000 + 1500)
	for row: int in snap.unit_count():
		if snap.pos_x[row] == at.x and snap.pos_y[row] == at.y:
			return snap.unit_id[row]
	return -1


## MUST of lens-2 on #951: after a pause in WORKER mode the match time steps back up to a tick
## (`_micro_ticks` reset), but the fold-out reads the idle clock, which never goes back: a frame at
## alpha 0.8 of the tick that crosses the hide, then the same tick at alpha 0, keeps the vehicle
## hidden, the rise shown and its trim.
func test_a_pause_that_steps_match_time_back_never_plays_the_fold_out_backwards() -> void:
	_open()
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	var id: int = _runner.snapshot.unit_id[row]
	var crossing: int = _start + ceili(float(_total) * 0.5) - 1
	assert_bool(float(crossing - _start) / float(_total) < 0.5).is_true()
	assert_bool((float(crossing - _start) + 0.8) / float(_total) >= 0.5).is_true()
	Recoil.at(_runner, crossing, 0.8)
	_buildings._process(0.0)
	_units._process(0.8)
	assert_bool(_units.rig(row).visible).is_false()
	var step: int = _buildings.deploy().step_of(id)
	assert_int(step).is_greater(0)
	Recoil.at(_runner, crossing, 0.0)  # The resume: the same tick, its alpha back at 0.
	_buildings._process(0.0)
	_units._process(0.0)
	assert_bool(_units.rig(row).visible).is_false()
	assert_int(_buildings.deploy().step_of(id)).is_equal(step)
	assert_bool(_buildings.deploy().node_of(id).visible).is_true()


## SHOULD 1 of lens-2: a first frame late in the set-up (a resume, an enemy first seen at 95 %)
## counts every past row of dust but adds only the rows still alive, so no live puff of another
## sequence is overwritten.
func test_a_first_frame_at_95_percent_adds_only_the_rows_still_alive() -> void:
	_open()
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	var id: int = _runner.snapshot.unit_id[row]
	_air.collapses().ring.clear()
	var at: float = float(_start) + float(_total) * 0.95
	Recoil.at(_runner, floori(at), at - floorf(at))
	_buildings._process(0.0)  # Read before any compact: what the frame added is all there.
	var gap: float = float(_life.deploy_dust_gap_ms)
	var alive_rows: int = ceili(float(_life.collapse_dust_life_ms) / gap)
	var puffs: int = _air.collapses().ring.count()
	assert_int(puffs).is_greater(0)
	assert_int(puffs).is_less_equal(alive_rows * _life.deploy_dust_puffs)
	assert_int(_buildings.deploy().waves_of(id)).is_greater(alive_rows)  # The past rows counted.
	for index: int in puffs:
		var born: float = _air.collapses().ring.puff_born(index)
		assert_float(born + float(_life.collapse_dust_life_ms)).is_greater(_ms(0.95))


## SHOULD 2 of lens-2: a Headquarters with no body frame for the owner's faction is decided once:
## no rise is made (and no sprite each frame), and the hull stays shown, on its last brace step, to
## the swap.
func test_a_headquarters_with_no_body_frame_keeps_the_hull_and_makes_nothing_each_frame() -> void:
	_open()
	var row: int = _arm(Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle"), FOSSIL_SPOT)
	var id: int = _runner.snapshot.unit_id[row]
	var snap: MatchSnapshot = _runner.snapshot
	# The Grid Hub has no frame for Ironward's faction.
	snap.type_deploys_to[snap.type_index[row]] = snap.type_ids.find(&"renew_hq")
	_frame(0.45)
	assert_int(_buildings.deploy().count()).is_equal(0)
	var shown: Array[bool] = [false, false, false, false, false]  # Filled in place: no asserts in the
	var held: Array[int] = [0, 0, 0, 0, 0]  # loop, whose objects would count.
	var nodes: Array[bool] = [true, true, true, true, true]
	var points: Array[float] = [0.5, 0.6, 0.7, 0.8, 0.9]
	var before: int = roundi(Performance.get_monitor(Performance.OBJECT_COUNT))
	for at: int in points.size():
		_frame(points[at])
		shown[at] = _units.rig(row).visible
		held[at] = DeployView.hull_step(snap, row, _ms(points[at]), _life)
		nodes[at] = _buildings.deploy().node_of(id) != null
	var after: int = roundi(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_int(after).is_equal(before)
	assert_array(shown).is_equal([true, true, true, true, true])
	var last: int = _life.deploy_brace_frames - 1
	assert_array(held).is_equal([last, last, last, last, last])
	assert_array(nodes).is_equal([false, false, false, false, false])


## P864 (lead, before the PR): a damaged HQ vehicle keeps its damage overlays at their own size
## through the brace (`BraceHull`): the Hull is dressed for the brace part, the overlays' scale is
## brought along so their drawn size is the same, and their texels follow the part; the hull's
## dressing comes back with the set-up's end.
func test_a_damaged_vehicle_keeps_its_overlays_at_their_size_through_the_brace() -> void:
	_bake = 0.6  # Below bake scale one the brace and the hull rasters round apart.
	_open()
	var row: int = Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle")
	_runner.world.hp[row] = 1  # The heaviest stage: the scar and the loose part show.
	row = _arm(row, FOSSIL_SPOT)
	var sheet: IsoSheetDef = _sort.sheet(&"fossil_hq_vehicle")
	var rig: UnitLayer.Rig = _units.rig(row) as UnitLayer.Rig
	var hull: Sprite2D = rig.get_node("Hull")
	for frame: int in 8:  # The stage write waits for its share of the frame budget.
		_frame(0.02, 1.0)
	assert_object(rig.damage).is_not_null()
	assert_bool(rig.damage.scar.visible).is_true()
	var hull_texels: Vector2 = _sort.texels(sheet, &"hull")
	assert_vector(_sort.texels(sheet, &"brace")).is_not_equal(hull_texels)  # Else nothing to test.
	var drawn: Vector2 = hull.scale * rig.damage.scar.scale  # The scar's size on the screen.
	_frame(0.2)
	assert_int(rig.brace).is_greater_equal(0)
	assert_vector(hull.scale).is_equal_approx(
		Vector2.ONE * WorldSort.ART_SCALE / _sort.texels(sheet, &"brace"), Vector2.ONE * 1e-6
	)
	assert_vector(hull.scale * rig.damage.scar.scale).is_equal_approx(drawn, Vector2.ONE * 1e-5)
	assert_vector(rig.damage.texels).is_equal(_sort.texels(sheet, &"brace"))
	assert_bool(rig.damage.scar.visible).is_true()
	_runner.snapshot.ready_tick[row] = 0  # The set-up ended: the hull's dressing again.
	_frame(0.6)
	assert_int(rig.brace).is_equal(-1)
	assert_vector(hull.scale * rig.damage.scar.scale).is_equal_approx(drawn, Vector2.ONE * 1e-5)
	assert_vector(rig.damage.texels).is_equal(hull_texels)
