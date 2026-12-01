extends GdUnitTestSuite
## A refinery's arm (plan P801, ADR 0060 sections 8 and 10, `BuildingDoors` driven by `DockView`):
## folded at rest and always drawn, it swings out over `arm_swing_ms` from the tick a tanker docks,
## shows the connected hose and alternates hose and pump lamp every `pump_frame_ms`, and lifts back
## over `arm_swing_ms` from the tick the tanker leaves; a re-dock mid-lift turns it back without a
## jump. A blackout folds it, a site and KRITISK hide it, a collapse hides it, an enemy tanker works
## it only on a seen cell, and the match scene shares the unit layer's docks. Fixture: a crafted Oil
## Works sheet (`DoorRig.arm_sheet`, plain shapes) for player 1's refinery (id 1) at (14, 3) facing
## SOUTH and its tanker (id 2), docked by hand (UNLOAD, `home`) in the published snapshot.

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const Recoil: GDScript = preload("res://tests/view/support/recoil_rig.gd")
const DoorRig: GDScript = preload("res://tests/view/support/door_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const PATH: String = "res://data/life_settings.tres"
const TICK_MS: float = 1000.0 / 15.0
const ARM: int = 1  ## The Oil Works.
const TANKER: int = 2  ## Its tanker.

var _runner: MatchRunner
var _layer: BuildingLayer
var _camera: RtsCamera
var _snap: MatchSnapshot


func after_test() -> void:
	CommandQueue.clear()


## P801 (ADR 0060 section 10): a refinery's arm against scripted UNLOADs of 20 ticks (the Oil
## Works) and 18 (the Salt Hall's): folded at rest, it swings out over `door_close_ms` from the
## tick the tanker docks (frames 1 and 2), shows the connected hose (3) and then alternates hose
## and pump lamp (3, 4) every `pump_frame_ms`, and from the tick the tanker leaves lifts back over
## `door_close_ms` (2, 1) to the fold (0). The same tick and alpha give the same frame.
func test_the_arm_swings_out_pumps_and_lifts_back_for_a_20_and_an_18_tick_unload() -> void:
	for ticks: int in [20, 18]:
		_make_arm()
		var why: String = "%d-tick unload" % ticks
		_frame(90, 0.0)
		assert_bool(_door(ARM).visible).override_failure_message(why).is_true()
		assert_int(_arm_frame(ARM)).override_failure_message(why).is_equal(0)
		_dock(true)
		var seen: Array[int] = []
		for step: int in ticks * 4:  # Four frames a tick.
			_frame(100 + step / 4, (step % 4) / 4.0)
			var frame: int = _arm_frame(ARM)
			var age: float = step * TICK_MS / 4.0
			assert_int(frame).override_failure_message("%s at %.0f ms" % [why, age]).is_equal(
				_arm_expected(age)
			)
			if seen.is_empty() or seen[-1] != frame:
				seen.append(frame)
		assert_array(seen.slice(0, 4)).override_failure_message(why).is_equal([1, 2, 3, 4])
		_frame(100 + ticks - 1, 0.5)
		var again: int = _arm_frame(ARM)
		_frame(100 + ticks - 1, 0.5)  # The same tick and alpha: the same frame.
		assert_int(_arm_frame(ARM)).override_failure_message(why).is_equal(again)
		_dock(false)  # The tanker leaves at tick 100 + ticks.
		var lifted: Array[int] = []
		for step: int in 24:  # Six ticks, 400 ms: past `arm_swing_ms`.
			_frame(100 + ticks + step / 4, (step % 4) / 4.0)
			var frame: int = _arm_frame(ARM)
			var since: float = step * TICK_MS / 4.0
			(
				assert_int(frame)
				. override_failure_message("%s, lifting %.0f ms" % [why, since])
				. is_equal(_lift_expected(since))
			)
			if lifted.is_empty() or lifted[-1] != frame:
				lifted.append(frame)
		assert_array(lifted).override_failure_message(why).is_equal([2, 1, 0])


## A tanker that docks again while the arm still lifts turns the arm back from where the lift has
## brought it: early in the lift (frame 2) it goes on to the hose with no dip (no 2, 1, 2), later
## (frame 1) it swings up through 2; either way the frames never jump.
func test_a_re_dock_mid_lift_turns_the_arm_back_without_a_jump() -> void:
	for redock: int in [121, 123]:  # 67 ms and 200 ms into the 267 ms lift.
		_make_arm()
		_dock(true)
		for tick: int in range(100, 120):
			_frame(tick, 0.0)
		_dock(false)
		var changes: Array[int] = []
		for step: int in range(120 * 4, (redock + 6) * 4):
			if step == redock * 4:
				_dock(true)
			_frame(step / 4, (step % 4) / 4.0)
			var frame: int = _arm_frame(ARM)
			if changes.is_empty() or changes[-1] != frame:
				changes.append(frame)
		var want: Array[int] = [2, 1, 2, 3, 4]
		if redock == 121:
			want = [2, 3, 4]
		assert_array(changes).override_failure_message(str(redock)).is_equal(want)


## P801: `reduced` takes away the dock's snap, not the arm. A blackout folds it (harvest has no
## power check: tankers still unload), a site and KRITISK hide it and end its sequence, and it
## comes back folded.
func test_the_arm_runs_under_reduced_folds_in_a_blackout_and_hides_on_a_site_and_at_kritisk(
) -> void:
	_make_arm()
	var calm: LifeSettings = _life().duplicate()
	calm.reduced = true
	_layer.life = calm
	_dock(true)
	_frame(100, 0.0)
	_frame(105, 0.0)  # 333 ms: past the swing.
	assert_int(_arm_frame(ARM)).is_equal(3)
	var row: int = _snap.index_of(ARM)
	_snap.offline_until[row] = 200  # A blackout: folded, still drawn.
	_frame(106, 0.0)
	assert_int(_arm_frame(ARM)).is_equal(0)
	_snap.offline_until[row] = 0
	_frame(107, 0.0)  # The dock goes on: a new swing from this tick.
	assert_int(_arm_frame(ARM)).is_equal(1)
	_snap.build_left[row] = 10  # A site.
	_frame(108, 0.0)
	assert_int(_arm_frame(ARM)).is_equal(-1)
	_snap.build_left[row] = 0
	_dock(false)
	_frame(109, 0.0)
	assert_int(_arm_frame(ARM)).is_equal(0)
	_layer._entries[ARM].stage_shown = BuildingDamage.KRITISK
	_frame(110, 0.0)
	assert_int(_arm_frame(ARM)).is_equal(-1)


## P801 (ADR 0027 section 6): an enemy tanker works the enemy's arm only where the local player
## sees it. The enemy Oil Works is shown from one seen footprint cell, but its tanker at the bay
## stands on an unseen cell: the arm stays folded; once that cell is seen, it swings.
func test_an_enemy_tanker_on_an_unseen_cell_does_not_work_the_arm() -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(2, "refinery", 14, 3),
		Rig.spawn(2, "harvester", 14, 8),
		Rig.spawn(1, "light_tank", 4, 28),
	]
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_snap = _runner.snapshot
	_make_layer(DoorRig.arm_sheet())
	_layer.reveal_enemies = false
	var tanker: int = _snap.index_of(TANKER)
	var bay: Vector2i = DockView.bay_of(
		DoorRig.arm_sheet(),
		Vector2i(_snap.pos_x[_snap.index_of(ARM)], _snap.pos_y[_snap.index_of(ARM)]),
		_facing(ARM)
	)
	_snap.pos_x[tanker] = bay.x  # Parked at the bay, still (`prev == cur`).
	_snap.pos_y[tanker] = bay.y
	_snap.prev_pos_x[tanker] = bay.x
	_snap.prev_pos_y[tanker] = bay.y
	var bay_cell: Vector2i = Vector2i(bay.x / 1000, bay.y / 1000)
	Rig.see(_snap, 1, [Vector2i(14, 3)])
	_frame(100, 0.0)
	assert_bool(_layer.is_shown(_snap.index_of(ARM))).is_true()
	assert_bool(Vector2i(14, 3) == bay_cell).is_false()
	_frame(103, 0.0)
	assert_int(_arm_frame(ARM)).is_equal(0)
	Rig.see(_snap, 1, [Vector2i(14, 3), bay_cell])
	_frame(104, 0.0)
	_frame(105, 0.0)
	assert_int(_arm_frame(ARM)).is_greater(0)


## P801: a collapse (a death or a sale) hides the arm with the head and `anim`, at its start: the
## always-drawn arm must not hang unsunk over the falling building.
func test_a_collapse_hides_the_arm() -> void:
	_make_arm()
	_dock(true)
	_frame(100, 0.0)
	_frame(105, 0.0)
	var arm: Sprite2D = _door(ARM)
	assert_bool(arm.visible).is_true()
	_runner.world.hp[_runner.world.index_of(ARM)] = 0
	_runner.run_ticks(1)
	_layer._process(0.0)
	assert_bool(is_instance_valid(arm) and arm.visible).is_false()


## P801: in the match scene the arms follow the unit layer's `DockView`, which runs first, so the
## bays are this frame's (a rig without one keeps a DockView of its own, as the cases above).
func test_the_match_scene_shares_the_unit_layers_docks_and_runs_it_first() -> void:
	MenuRig.begin()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var buildings: BuildingLayer = main.get_node("BuildingLayer") as BuildingLayer
	var units: UnitLayer = main.get_node("UnitLayer") as UnitLayer
	assert_object(buildings.unit_layer).is_same(units)
	assert_int(units.get_index()).is_less(buildings.get_index())
	main.free()
	MenuRig.end()


## P801: the arm's swing and pump beat are data.
func test_the_arm_times_are_data() -> void:
	for settings: LifeSettings in [LifeSettings.new(), load(PATH) as LifeSettings]:
		assert_int(settings.pump_frame_ms).is_equal(180)
		assert_int(settings.arm_swing_ms).is_equal(267)
	var text: String = FileAccess.get_file_as_string(PATH)
	assert_str(text).contains("\npump_frame_ms = ")
	assert_str(text).contains("\narm_swing_ms = ")


# --- Helpers ---------------------------------------------------------------------------------


## A fresh layer over the runner whose sorted world bakes `sheet` for the Heavy Yard, dressed at
## match time 0 and out of the frame loop.
func _make_layer(sheet: IsoSheetDef) -> void:
	if is_instance_valid(_layer):
		_layer.free()
	if not is_instance_valid(_camera):
		_camera = auto_free(RtsCamera.new())
		add_child(_camera)
	var sort: WorldSort = WorldSort.new()
	sort.runner = _runner
	var sheets: Array[IsoSheetDef] = [sheet]
	sort.extra_sheets = sheets
	_layer = auto_free(BuildingLayer.new())
	_layer.runner = _runner
	_layer.camera = _camera
	_layer.life = Recoil.calmed(null)
	_layer.reveal_enemies = true
	_layer.world_sort = sort
	_layer.add_child(sort)
	add_child(_layer)
	_layer.set_process(false)
	Recoil.at(_runner, 0, 0.0)
	_layer._process(0.0)


## Plays a frame at `tick` and `alpha`.
func _frame(tick: int, alpha: float) -> void:
	Recoil.at(_runner, tick, alpha)
	_layer._process(0.0)


func _door(id: int) -> Sprite2D:
	return _layer.building(id).get_node("Door") as Sprite2D


func _facing(id: int) -> int:
	var row: int = _snap.index_of(id)
	return Buildings.facing(
		_snap.map_cols, _snap.map_rows, _snap.pos_x[row], _snap.pos_y[row], _snap.map_symmetry
	)


func _life() -> LifeSettings:
	return _layer.life


## A layer over a match with player 1's Oil Works (id 1, its arm the crafted `DoorRig.arm_sheet`)
## at (14, 3), facing SOUTH, and its tanker (id 2) parked at the bay.
func _make_arm() -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "refinery", 14, 3),
		Rig.spawn(1, "harvester", 14, 8),
	]
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_snap = _runner.snapshot
	_make_layer(DoorRig.arm_sheet())
	assert_int(_facing(ARM)).is_equal(Buildings.Facing.SOUTH)


## Docks the tanker at its Oil Works (UNLOAD with `home` the refinery) or sends it off.
func _dock(on: bool) -> void:
	var row: int = _snap.index_of(TANKER)
	_snap.harvest_mode[row] = World.HarvestMode.UNLOAD if on else World.HarvestMode.SEEK
	_snap.home[row] = ARM if on else 0


## The arm frame building `id` shows (its region among the arm's frames), -1 when hidden.
func _arm_frame(id: int) -> int:
	var sprite: Sprite2D = _door(id)
	if not sprite.visible:
		return -1
	var sort: WorldSort = _layer.world_sort
	for frame: int in DoorRig.ARM_FRAMES:
		if (
			Rect2i(sprite.region_rect)
			== sort.atlas.region(DoorRig.ARM_ID, &"door", -1, sort.slot_of(1), frame)
		):
			return frame
	return -2


## The arm frame `age_ms` after the dock began, worked out from the data: the swing over
## `arm_swing_ms` (two frames), then the pump beat of `pump_frame_ms` from the hose (3).
func _arm_expected(age_ms: float) -> int:
	var swing: float = float(_life().arm_swing_ms)
	if age_ms < swing:
		return 1 + int(age_ms / swing * 2.0)
	return 3 + int((age_ms - swing) / float(_life().pump_frame_ms)) % 2


## The arm frame `since_ms` after the tanker left: the two swing frames backwards over
## `arm_swing_ms`, half each, then folded.
func _lift_expected(since_ms: float) -> int:
	var swing: float = float(_life().arm_swing_ms)
	if since_ms >= swing:
		return 0
	return 2 - int(since_ms / swing * 2.0)  # Half the swing on each frame.
