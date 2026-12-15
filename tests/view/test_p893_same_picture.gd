extends GdUnitTestSuite
## Plan P893a cut per-frame work in the sorted world's view layers, and the picture must not move.
## Each case draws two view stacks over one runner, so both read the same published snapshot: the
## new code, and the code from before the cut (`support/p893_old/`: the changed methods with their
## old bodies, in the same process, so no golden file and no libm across machines). After every
## frame the observable state of every node of both stacks (texture, region, offset, scale,
## position, rotation, visible, z, a cargo bar's steps) must be equal:
## - a rig walking along a raised wall (near cells, silhouettes), up a ramp and onto a plateau
##   (relief), standing, turning its turret to a target, kicked by a shot, and an enemy rig shown
##   and hidden by the fog (cuts 1 and 2);
## - a tanker docking at its refinery, unloading and leaving while a unit of a row before it dies
##   (the rows move under the dock state), the sim's own ticks (cut 3);
## - a door opening, holding for a leaving unit and closing (cut 4);
## - an HQ vehicle setting up, its rise and the swap, the sim's own ticks (cut 4);
## - by a wall: a squad walking in its poses, an HQ vehicle bracing (its Hull dressed again), and a
##   rig that goes to the pool when its tank dies and comes out for a new tank there (cut 1).
## The old stack's rigs carry the old silhouettes from the moment they are made, so the first step
## (inside `_merge`) and the first after a pooled rig's `reset` are compared too.
## And a rig whose parts do not change makes no silhouette write in a frame (cut 1).

const OldUnits: GDScript = preload("res://tests/view/support/p893_old/old_units.gd")
const OldBuildings: GDScript = preload("res://tests/view/support/p893_old/old_buildings.gd")
const OldSilhouette: GDScript = preload("res://tests/view/support/p893_old/old_silhouette.gd")
const FogRig: GDScript = preload("res://tests/view/support/fog_rig.gd")
const WallRig: GDScript = preload("res://tests/view/support/wall_rig.gd")
const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const Recoil: GDScript = preload("res://tests/view/support/recoil_rig.gd")
const DoorRig: GDScript = preload("res://tests/view/support/door_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const ALPHAS: Array[float] = [0.0, 0.4, 0.8]  ## The frames of a tick.
const DELTA: float = 1.0 / 60.0
const WALKER: int = 0  ## controls_test's tank 1, row 0, at (8.5, 18.5) left of the wall at (9, 18).
const RED_ROW: int = 30  ## Tank 31 at (34.5, 10.5), in the fog, by the wall at (35, 10).
const CONTROLS_MAP: String = "res://data/maps/controls_test.tres"
const COLS: int = 48  ## controls_test's map.
const ROWS: int = 48


## One view stack: a sorted world with its layers, old or new.
class Stack:
	var sort: WorldSort
	var walls: WallLayer
	var units: UnitLayer
	var buildings: BuildingLayer
	var textures: Dictionary[Texture2D, int] = {}  ## A texture's number, by first appearance.
	var frames: int = 0


var _runner: MatchRunner
var _camera: RtsCamera
var _old: Stack
var _new: Stack


func before_test() -> void:
	MenuRig.begin()
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()


func test_a_rig_along_a_wall_up_a_ramp_and_standing_draws_the_same_picture() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = FogRig.scenario(1)
	_runner.start()
	var snap: MatchSnapshot = _runner.snapshot
	var rock: int = snap.terrain_ids.find(&"rock")
	for cell: Vector2i in [Vector2i(9, 18), Vector2i(35, 10), Vector2i(16, 28)]:
		snap.terrain[cell.y * snap.map_cols + cell.x] = rock
	snap.map_version += 1
	_old = _stack(true, true, false)
	_new = _stack(false, true, false)
	var field: ReliefField = _field()
	for stack: Stack in [_old, _new]:
		stack.walls._process(0.0)
		stack.sort.set_relief(field)
	_play_frame()
	var lifted: int = 0
	var shown_on: int = 0
	var tick: int = snap.tick
	# Stand, walk west down the ramp's foot onto the plateau, stand, walk back, stand.
	var plan: Array[int] = []
	for step: int in 4:
		plan.append(8500)
	for step: int in 13:
		plan.append(8500 - 250 * step)
	for step: int in 6:
		plan.append(5500)
	for step: int in 13:
		plan.append(5500 + 250 * step)
	for step: int in 8:
		plan.append(8500)
	for index: int in plan.size():
		tick += 1
		snap.prev_pos_x[WALKER] = snap.pos_x[WALKER]
		snap.prev_pos_y[WALKER] = snap.pos_y[WALKER]
		snap.pos_x[WALKER] = plan[index]
		var moving: bool = snap.pos_x[WALKER] != snap.prev_pos_x[WALKER]
		snap.order[WALKER] = World.Order.MOVE if moving else World.Order.IDLE
		var aiming: bool = index >= 26 and index < 34  # The turret turns to tank 31 and back.
		snap.target[WALKER] = snap.unit_id[RED_ROW] if aiming else 0
		snap.target_row[WALKER] = RED_ROW if aiming else -1
		if index == 10:  # Tank 31 comes into view: its silhouette by the wall at (35, 10).
			FogRig.flip(snap, 1, [Vector2i(34, 10)] as Array[Vector2i], true)
		if index == 18:
			FogRig.flip(snap, 1, [Vector2i(34, 10)] as Array[Vector2i], false)
		var events: PackedInt32Array = PackedInt32Array()
		if index == 2 or index == 40:  # A shot kicks the turret and rocks nothing (a light gun).
			var from: Vector2i = Vector2i(snap.pos_x[WALKER], snap.pos_y[WALKER])
			events = Recoil.shot(_runner, 1, from, Recoil.EAST_ON_SCREEN, &"tank_cannon")
		Recoil.deliver(_runner, events, tick)
		for alpha: float in ALPHAS:
			Recoil.at(_runner, tick, alpha)
			_play_frame()
			var rig: UnitLayer.Rig = _new.units.rig(WALKER) as UnitLayer.Rig
			lifted += 1 if rig.lift > 0 else 0
			shown_on += 1 if rig.silhouette.on else 0
	# The case covers what it says: the walker was lifted and shown as a silhouette.
	assert_int(lifted).is_greater(0)
	assert_int(shown_on).is_greater(0)
	assert_object(_new.sort.relief).is_same(field)
	assert_int(_new.units.life_writes()).is_greater(0)  # The shots kicked.


@warning_ignore("integer_division")
## The one difference from the code before P211 (the old reference merges with a full pass, as
## main did): a merge with no new row on the tick a tank by a wall starts to turn. Before, the
## silhouette was copied before the hull turned, every frame, merge frames included; now the merge
## frame's silhouette is in step with the hull. A plain frame is the same on both.
func test_a_merge_frame_leaves_the_silhouette_in_step_with_the_turning_hull() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = FogRig.scenario(1)
	_runner.start()
	var snap: MatchSnapshot = _runner.snapshot
	snap.terrain[18 * snap.map_cols + 9] = snap.terrain_ids.find(&"rock")
	snap.map_version += 1
	_old = _stack(true, true, false, null, true)
	_new = _stack(false, true, false, null, true)
	for stack: Stack in [_old, _new]:
		stack.walls._process(0.0)
	var tick: int = snap.tick
	for _frame: int in 6:  # Stands by the wall, silhouette on.
		Recoil.at(_runner, tick, 0.0)
		_play_frame()
	assert_bool((_new.units.rig(WALKER) as UnitLayer.Rig).silhouette.on).is_true()
	tick += 1  # The tick the rows merge (`rows_version` moves, no row is new) and it starts to turn.
	snap.prev_pos_y[WALKER] = snap.pos_y[WALKER]
	snap.pos_y[WALKER] += 600
	snap.order[WALKER] = World.Order.MOVE
	snap.rows_version += 1
	Recoil.deliver(_runner, PackedInt32Array(), tick)
	Recoil.at(_runner, tick, 0.0)
	_play_frame(false)
	var new_gap: float = _silhouette_gap(_new)
	var old_gap: float = _silhouette_gap(_old)
	assert_float(new_gap).is_equal(0.0)  # In step with the hull.
	assert_float(old_gap).is_greater(0.0)  # The reference lagged a frame.
	for _frame: int in 3:  # A plain frame: both are the same picture again.
		Recoil.at(_runner, tick, 0.4)
		_play_frame()


## How far the silhouette of the walker's hull is from the hull's own region, offset and scale.
func _silhouette_gap(stack: Stack) -> float:
	var rig: UnitLayer.Rig = stack.units.rig(WALKER) as UnitLayer.Rig
	var hull: Sprite2D = rig.sprites[UnitLayer.HULL]
	var sil: Sprite2D = rig.silhouette.sprites[UnitLayer.HULL]
	var offset: Vector2 = hull.offset + hull.position / hull.scale
	var gap: float = absf(sil.offset.x - offset.x) + absf(sil.offset.y - offset.y)
	if sil.region_rect != hull.region_rect:
		gap += 1.0
	return gap


func test_a_standing_rig_by_a_wall_makes_no_silhouette_write_in_a_frame() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = FogRig.scenario(1)
	_runner.start()
	var snap: MatchSnapshot = _runner.snapshot
	snap.terrain[18 * snap.map_cols + 9] = snap.terrain_ids.find(&"rock")
	snap.map_version += 1
	_new = _stack(false, true, false, null, true)  # Calmed: no look aside writes the parts.
	_new.walls._process(0.0)
	for alpha: float in ALPHAS:
		Recoil.at(_runner, snap.tick, alpha)
		_new.units._process(DELTA)
	var sil: RigSilhouette = (_new.units.rig(WALKER) as UnitLayer.Rig).silhouette
	assert_bool(sil.on).is_true()
	assert_int(sil.writes).is_greater(0)  # It copied the parts once, as it came on.
	var writes: int = sil.writes
	for frame: int in 30:
		Recoil.at(_runner, snap.tick + frame / 3, ALPHAS[frame % 3])
		_new.units._process(DELTA)
	assert_int(sil.writes).is_equal(writes)
	assert_bool(sil.stale).is_false()
	# A turn of the hull touches the rig: the next frame copies the region, and only what changed.
	var rig: UnitLayer.Rig = _new.units.rig(WALKER) as UnitLayer.Rig
	_new.units._aim[WALKER] = PI / 2.0
	_new.units._heading[WALKER] = PI / 2.0
	_new.units._show_hull(WALKER, 1)
	assert_bool(sil.stale).is_true()
	_new.units._process(DELTA)
	assert_int(sil.writes).is_between(writes + 1, writes + 3)
	assert_that(sil.sprites[UnitLayer.HULL].region_rect).is_equal(
		rig.sprites[UnitLayer.HULL].region_rect
	)
	# The old step writes all five properties of both sprites in every frame.
	var old: RigSilhouette = OldSilhouette.of(sil)
	var props: int = 0
	for sprite: Sprite2D in old.sprites:
		props += 5 if sprite != null else 0
	assert_int(props).is_equal(10)


func test_a_tanker_docking_unloading_and_leaving_draws_the_same_picture() -> void:
	var spawns: Array[SpawnDef] = [Rig.spawn(1, "refinery", 4, 4)]
	spawns.append(Rig.spawn(2, "renew_refinery", 20, 4))
	spawns.append(Rig.spawn(1, "light_tank", 10, 10))  # Dies while the tanker is docked.
	spawns.append(Rig.spawn(1, "harvester", 4, 20))
	spawns.append(Rig.spawn(2, "renew_tanker", 20, 20))
	spawns.append(Rig.spawn(1, "light_tank", 12, 10))
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_old = _stack(true, false, true)
	_new = _stack(false, false, true)
	_play_frame()
	var world: World = _runner.world
	var tanker: int = Rig.row_of(_runner.snapshot, &"harvester")
	var tanker_id: int = world.unit_id[tanker]
	var victim: int = world.unit_id[Rig.row_of(_runner.snapshot, &"light_tank")]
	assert_int(victim).is_less(tanker_id)  # Its row is before the tanker's: the rows move.
	var bay: Vector2i = _new.units.docks.bay_point(0)
	world.pos_x[tanker] = bay.x
	world.pos_y[tanker] = bay.y + 400
	world.cargo[tanker] = world.type_harvest[world.type_index[tanker]]
	world.harvest_mode[tanker] = World.HarvestMode.UNLOAD
	world.home[tanker] = world.unit_id[Rig.row_of(_runner.snapshot, &"refinery")]
	var docked: int = 0
	var docked_at_death: bool = false
	var steps: Dictionary[int, bool] = {}
	for tick: int in 90:
		if tick == 2:  # Blending in: the rows compact and the dock state follows by unit id.
			docked_at_death = _new.units.docks.is_docked(_runner.snapshot.index_of(tanker_id))
			world.hp[world.unit_id.find(victim)] = 0
		_runner.run_ticks(1)
		var row: int = _runner.snapshot.index_of(tanker_id)
		if tick == 2:  # The new rows under the tick the frames last saw: the relist by rows alone.
			Recoil.at(_runner, _runner.snapshot.tick - 1, ALPHAS[ALPHAS.size() - 1])
			_play_frame()
		for alpha: float in ALPHAS:
			Recoil.at(_runner, _runner.snapshot.tick, alpha)
			_play_frame()
			docked += 1 if _new.units.docks.is_docked(row) else 0
			steps[(_new.units.rig(row) as UnitLayer.Rig).cargo.steps] = true
	assert_bool(docked_at_death).is_true()
	assert_int(_runner.snapshot.index_of(victim)).is_equal(-1)
	assert_int(docked).is_greater(0)
	assert_int(steps.size()).is_greater(1)  # It unloaded: the bar stepped down.


func test_a_squad_a_bracing_hq_vehicle_and_a_pooled_rig_by_walls_draw_the_same_picture() -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "light_tank", 10, 10),  # Dies; a new tank takes its pooled rig there.
		Rig.spawn(1, "rifle_squad", 13, 10),  # Walks east along the wall, in its poses.
		Rig.spawn(1, "fossil_hq_vehicle", 20, 10),  # Sets up by the wall.
	]
	var scenario: ScenarioDef = Rig.scenario(spawns)
	scenario.map = load(CONTROLS_MAP) as MapDef  # A map whose terrain has rock.
	_runner = auto_free(Rig.runner(scenario))
	var world: World = _runner.world
	var rock: int = world.terrain_ids.find(&"rock")
	for col: int in range(6, 26):
		world.set_terrain(11 * world.map_cols + col, rock)
	_runner.run_ticks(1)
	_old = _stack(true, true, true)
	_new = _stack(false, true, true)
	_play_frame()
	var tank_id: int = world.unit_id[Rig.row_of(_runner.snapshot, &"light_tank")]
	var tank_type: int = world.type_index[world.unit_id.find(tank_id)]
	var squad_id: int = world.unit_id[Rig.row_of(_runner.snapshot, &"rifle_squad")]
	var hq: int = Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle")
	var hq_id: int = world.unit_id[hq]
	CommandQueue.submit(Command.move(1, PackedInt32Array([squad_id]), 17500, 10500))
	var type: int = world.type_index[hq]
	var side: int = world.type_foot_w[world.type_deploys_to[type]]
	var spot: Vector2i = Vector2i(19, 8)  # The footprint's front row is 10, by the wall in 11.
	world.pos_x[hq] = spot.x * 1000 + side * 500
	world.pos_y[hq] = spot.y * 1000 + side * 500 + 500
	world.order[hq] = World.Order.IDLE
	world.carry_mode[hq] = Deploy.DEPLOYING
	world.deploy_cell[hq] = spot.y * world.map_cols + spot.x + 1
	world.ready_tick[hq] = world.tick + 1 + world.type_deploy_ticks[type]
	Buildings.block(world, spot.x, spot.y, side, side)
	var seen: Dictionary[StringName, bool] = {}
	var made: int = -1
	var new_id: int = 0
	for tick: int in 30:
		if tick == 4:
			world.hp[world.unit_id.find(tank_id)] = 0
		if tick == 6:  # Into the pool at tick 5, out of it for the new tank here.
			made = _new.units.rigs_made()
			new_id = world.add_unit(1, tank_type, 10500, 10500)
		_runner.run_ticks(1)
		var snap: MatchSnapshot = _runner.snapshot
		for alpha: float in ALPHAS:
			Recoil.at(_runner, snap.tick, alpha)
			_play_frame()
			_note_seen(seen, &"squad", snap.index_of(squad_id))
			_note_seen(seen, &"tank", snap.index_of(tank_id))
			_note_seen(seen, &"new tank", snap.index_of(new_id) if new_id > 0 else -1)
			var braced: int = snap.index_of(hq_id)
			if braced >= 0 and (_new.units.rig(braced) as UnitLayer.Rig).brace >= 0:
				_note_seen(seen, &"bracing hq", braced)
	# The case covers what it says: each rig showed its silhouette, the squad walked in its poses,
	# the HQ vehicle braced by the wall, and the new tank's rig came out of the pool.
	for name: StringName in [&"squad", &"tank", &"new tank", &"bracing hq"]:
		assert_bool(seen.has(name)).override_failure_message(String(name)).is_true()
	assert_int(new_id).is_greater(0)
	assert_int(_new.units.rigs_made()).is_equal(made)
	var squad: int = _runner.snapshot.index_of(squad_id)
	assert_int(_runner.snapshot.pos_x[squad]).is_greater(14000)


func test_a_door_opening_holding_and_closing_draws_the_same_picture() -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "vehicle_factory", 14, 3),
		Rig.spawn(1, "vehicle_factory", 3, 14),
		Rig.spawn(2, "vehicle_factory", 20, 6),
		Rig.spawn(1, "light_tank", 8, 20),
	]
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	var snap: MatchSnapshot = _runner.snapshot
	_old = _stack(true, false, true, DoorRig.sheet())
	_new = _stack(false, false, true, DoorRig.sheet())
	var tank: int = snap.index_of(4)
	var shown: int = 0
	var tick: int = 10
	for producer: int in [1, 2]:  # The SOUTH door, then the EAST one.
		var at: int = snap.index_of(producer)
		for left: int in [3, 2, 1]:  # The gate opens.
			snap.exit_left[at] = left
			tick = _ticks(tick, 1)
		snap.exit_left[at] = 0
		snap.pos_x[tank] = snap.pos_x[at]  # A leaving unit inside: the door holds.
		snap.pos_y[tank] = snap.pos_y[at] + 1000
		snap.exit_left[tank] = 3
		tick = _ticks(tick, 3)
		shown += 1 if _new.buildings.building(producer).get_node("Door").visible else 0
		snap.pos_x[tank] = 8500  # Out on the apron: it closes.
		snap.pos_y[tank] = 20500
		snap.exit_left[tank] = 0
		tick = _ticks(tick, 8)
	# A unit that stays inside holds the door up to its cap, then it closes all the same.
	var south: int = snap.index_of(1)
	snap.exit_left[south] = 1
	tick = _ticks(tick, 1)
	snap.exit_left[south] = 0
	snap.pos_x[tank] = snap.pos_x[south]
	snap.pos_y[tank] = snap.pos_y[south] + 1000
	snap.exit_left[tank] = 5
	tick = _ticks(tick, 40)
	assert_int(shown).is_equal(2)


func test_an_hq_vehicle_setting_up_and_swapping_draws_the_same_picture() -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "headquarters", 2, 2),
		Rig.spawn(2, "renew_hq", 26, 26),
		Rig.spawn(1, "fossil_hq_vehicle", 6, 6),
		Rig.spawn(1, "harvester", 12, 12),
		Rig.spawn(2, "renew_hq_vehicle", 20, 20),
	]
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_old = _stack(true, false, true)
	_new = _stack(false, false, true)
	_play_frame()
	var world: World = _runner.world
	var row: int = Rig.row_of(_runner.snapshot, &"fossil_hq_vehicle")
	var id: int = world.unit_id[row]
	var type: int = world.type_index[row]
	var total: int = world.type_deploy_ticks[type]
	var side: int = world.type_foot_w[world.type_deploys_to[type]]
	var spot: Vector2i = Vector2i(5, 5)
	world.pos_x[row] = spot.x * 1000 + side * 500
	world.pos_y[row] = spot.y * 1000 + side * 500
	world.order[row] = World.Order.IDLE
	world.carry_mode[row] = Deploy.DEPLOYING
	world.deploy_cell[row] = spot.y * world.map_cols + spot.x + 1
	world.ready_tick[row] = world.tick + 1 + total
	Buildings.block(world, spot.x, spot.y, side, side)
	var risen: int = 0
	for _tick: int in total + 6:  # Through the set-up, the sim's own swap and past it.
		_runner.run_ticks(1)
		for alpha: float in ALPHAS:
			Recoil.at(_runner, _runner.snapshot.tick, alpha)
			_play_frame()
			risen += _new.buildings.deploy().count()
	assert_int(risen).is_greater(0)
	assert_int(_runner.snapshot.index_of(id)).is_equal(-1)  # Swapped.


# --- Helpers ---------------------------------------------------------------------------------


## A stack over `_runner`: the old code or the new, with walls, with a building layer, and with
## `sheet` baked for the Heavy Yard, and with the idle life `calm`ed (also with a sheet). The layers
## are out of the frame loop.
func _stack(
	old: bool, walled: bool, built: bool, sheet: IsoSheetDef = null, calm: bool = false
) -> Stack:
	var stack: Stack = Stack.new()
	stack.sort = auto_free(WorldSort.new())
	stack.sort.runner = _runner
	if sheet != null:
		var sheets: Array[IsoSheetDef] = [sheet]
		stack.sort.extra_sheets = sheets
	add_child(stack.sort)
	if walled:
		stack.walls = auto_free(WallLayer.new())
		stack.walls.runner = _runner
		stack.walls.world_sort = stack.sort
		stack.walls.walls_enabled = true
		stack.walls.loader = Callable(self, "_pieces")
		add_child(stack.walls)
		stack.walls.set_process(false)
	stack.units = auto_free(OldUnits.new() if old else UnitLayer.new())
	stack.units.runner = _runner
	stack.units.camera = _camera
	stack.units.world_sort = stack.sort
	stack.units.walls = stack.walls
	if calm:
		stack.units.life = Recoil.calmed(null)
	add_child(stack.units)
	stack.units.set_process(false)
	if built:
		stack.buildings = auto_free(OldBuildings.new() if old else BuildingLayer.new())
		stack.buildings.runner = _runner
		stack.buildings.camera = _camera
		stack.buildings.world_sort = stack.sort
		stack.buildings.unit_layer = stack.units
		stack.buildings.reveal_enemies = true
		if sheet != null or calm:
			stack.buildings.life = Recoil.calmed(null)
		add_child(stack.buildings)
		stack.buildings.set_process(false)
	return stack


func _pieces(_look: StringName) -> Dictionary[StringName, Image]:
	return WallRig.pieces()


## controls_test's height layer with a plateau west of the tank block (columns 2 to 5, rows 16 to
## 21) and a ramp up to it from the east (columns 6 and 7, rows 18 and 19).
func _field() -> ReliefField:
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(COLS * ROWS)
	for row: int in ROWS:
		for col: int in COLS:
			var level: int = MapRelief.LOW
			if col in [6, 7] and row in [18, 19]:
				level = MapRelief.RAMP
			elif col >= 2 and col <= 5 and row >= 16 and row <= 21:
				level = MapRelief.HIGH
			levels[row * COLS + col] = level
	return ReliefField.make(MapRelief.derive(levels, COLS, ROWS), COLS, ROWS)


## Plays `count` ticks from after `tick`, three frames each, and returns the last tick.
func _ticks(tick: int, count: int) -> int:
	var at: int = tick
	for _tick: int in count:
		at += 1
		for alpha: float in ALPHAS:
			Recoil.at(_runner, at, alpha)
			_play_frame()
	return at


## Plays one frame on both stacks, the units first as in the scene, and compares them (unless
## `compare` is false: the one known difference, P211's merge frame).
func _play_frame(compare: bool = true) -> void:
	for stack: Stack in [_old, _new]:
		if stack.walls != null:
			stack.walls._process(DELTA)
		stack.units._process(DELTA)
		if stack.buildings != null:
			stack.buildings._process(DELTA)
		stack.frames += 1
	if not compare:
		return
	var want: Array = _state(_old)
	var got: Array = _state(_new)
	if got == want:
		return
	var note: String = "frame %d: %d values against %d" % [_new.frames, got.size(), want.size()]
	for at: int in mini(got.size(), want.size()):
		if got[at] != want[at] or typeof(got[at]) != typeof(want[at]):
			note = (
				"frame %d, value %d: %s, old %s (%s)"
				% [_new.frames, at, got[at], want[at], _context(got, at)]
			)
			break
	fail(note)


## Notes `name` in `seen` while row `row`'s rig in the new stack shows its silhouette.
func _note_seen(seen: Dictionary[StringName, bool], name: StringName, row: int) -> void:
	if row < 0:
		return
	var rig: UnitLayer.Rig = _new.units.rig(row) as UnitLayer.Rig
	if rig != null and rig.silhouette != null and rig.silhouette.on:
		seen[name] = true


## The node path just before value `at` of `state`, for a failure message.
func _context(state: Array, at: int) -> String:
	var index: int = at
	while index >= 0:
		if state[index] is String:
			return state[index]
		index -= 1
	return "?"


## The observable state of every node of `stack`, in tree order.
func _state(stack: Stack) -> Array:
	var out: Array = []
	var roots: Array[Node] = [stack.sort, stack.units]
	if stack.buildings != null:
		roots.append(stack.buildings)
	for root: Node in roots:
		var nodes: Array[Node] = [root]
		while not nodes.is_empty():
			var node: Node = nodes.pop_back()
			_note(stack, node, out)
			var children: Array[Node] = node.get_children()
			children.reverse()
			nodes.append_array(children)
	return out


func _note(stack: Stack, node: Node, out: Array) -> void:
	out.append("%s %s" % [node.get_class(), node.name if not node.name.begins_with("@") else ""])
	var item: CanvasItem = node as CanvasItem
	if item == null:
		return
	out.append_array([item.visible, item.z_index, item.z_as_relative])
	var placed: Node2D = node as Node2D
	if placed != null:
		out.append_array([placed.position, placed.scale, placed.rotation])
	var sprite: Sprite2D = node as Sprite2D
	if sprite != null:
		var number: int = -1
		if sprite.texture != null:
			if not stack.textures.has(sprite.texture):
				stack.textures[sprite.texture] = stack.textures.size()
			number = stack.textures[sprite.texture]
		out.append_array([number, sprite.region_rect, sprite.offset, sprite.region_enabled])
	var bar: TankerCargo = node as TankerCargo
	if bar != null:
		out.append(bar.steps)
