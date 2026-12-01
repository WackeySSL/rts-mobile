extends GdUnitTestSuite
## The doors of the buildings in the match view (plan P797, ADR 0060 sections 6, 8 and 9,
## `BuildingDoors`). A building whose sheet has the door part of its side gets one `Door` child
## after its Body, hidden at rest; it opens with the producer's `exit_left` and `alpha`, holds open
## while a leaving unit is inside the footprint (at most `door_hold_max_ms`), closes over
## `door_close_ms` of match time, and a pause freezes it. A site, a blackout and damage stage 2 hide
## it, an enemy's moves only while it is shown, a region is written only on a frame change and
## frames make no object. Fixtures: the crafted Heavy Yard sheet (`DoorRig`, no art) and the
## published snapshot's `exit_left` column (P791), set by hand. On the 32 x 32 map: player 1's
## Heavy Yards at (14, 3) facing SOUTH (id 1), at (3, 14) facing EAST (id 2) and at (14, 26) facing
## NORTH (id 4); player 2's at (20, 6) facing SOUTH (id 3); player 1's tank (id 5), the leaving
## unit. The arm cases (P801) make their own match: an Oil Works (id 1) with the crafted arm sheet
## (`DoorRig.arm_sheet`) and its tanker (id 2), docked by hand (UNLOAD, `home`).

const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const Recoil: GDScript = preload("res://tests/view/support/recoil_rig.gd")
const DoorRig: GDScript = preload("res://tests/view/support/door_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const PATH: String = "res://data/life_settings.tres"
const SOUTH: int = 1
const EAST: int = 2
const ENEMY: int = 3
const NORTH: int = 4
const TANK: int = 5
const TICK_MS: float = 1000.0 / 15.0
const ARM: int = 1  ## The Oil Works of the arm cases.
const TANKER: int = 2  ## Its tanker.

var _runner: MatchRunner
var _layer: BuildingLayer
var _camera: RtsCamera
var _snap: MatchSnapshot


func before_test() -> void:
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "vehicle_factory", 14, 3),
		Rig.spawn(1, "vehicle_factory", 3, 14),
		Rig.spawn(2, "vehicle_factory", 20, 6),
		Rig.spawn(1, "vehicle_factory", 14, 26),
		Rig.spawn(1, "light_tank", 8, 20),
	]
	_runner = auto_free(Rig.runner(Rig.scenario(spawns)))
	_snap = _runner.snapshot  # The layer reads this one; the tests write its rows by hand.
	_make_layer(DoorRig.sheet())


func after_test() -> void:
	CommandQueue.clear()


func test_a_building_facing_south_or_east_has_one_hidden_door_of_its_wall() -> void:
	assert_int(_facing(SOUTH)).is_equal(Buildings.Facing.SOUTH)
	assert_int(_facing(EAST)).is_equal(Buildings.Facing.EAST)
	assert_int(_facing(ENEMY)).is_equal(Buildings.Facing.SOUTH)
	assert_int(_facing(NORTH)).is_equal(Buildings.Facing.NORTH)
	for id: int in [SOUTH, EAST, ENEMY]:
		var node: Node2D = _layer.building(id)
		var doors: int = 0
		for child: Node in node.get_children():
			doors += 1 if child.name == "Door" else 0
		assert_int(doors).override_failure_message(str(id)).is_equal(1)
		var door: Sprite2D = _door(id)
		assert_int(door.get_index()).is_greater(node.get_node("Body").get_index())
		assert_bool(door.visible).override_failure_message(str(id)).is_false()  # At rest.
	assert_object(_layer.building(NORTH).get_node_or_null("Door")).is_null()  # A hidden wall.
	assert_that(_door(SOUTH).region_rect).is_equal(Rect2(_region(&"door", 0)))
	assert_that(_door(EAST).region_rect).is_equal(Rect2(_region(&"door_e", 0)))
	# A sheet without `door_e`: the EAST building has no door, the SOUTH one keeps its own.
	_make_layer(DoorRig.sheet(false))
	assert_object(_layer.building(EAST).get_node_or_null("Door")).is_null()
	assert_object(_layer.building(SOUTH).get_node_or_null("Door")).is_not_null()


func test_the_opening_follows_the_gate_timer_and_alpha() -> void:
	# A gate of 4 ticks: the frame is int((4 - left + alpha) / 4 x 3) of three, the last at the end.
	var cases: Array = [[4, 0.0, 0], [4, 0.5, 0], [3, 0.4, 1], [2, 0.9, 2], [1, 0.9, 2]]
	for case: Array in cases:
		_gate(SOUTH, case[0])
		_frame(10 + 4 - int(case[0]), case[1])
		var note: String = str(case)
		assert_bool(_door(SOUTH).visible).override_failure_message(note).is_true()
		assert_that(_door(SOUTH).region_rect).override_failure_message(note).is_equal(
			Rect2(_region(&"door", case[2]))
		)
	assert_bool(_door(EAST).visible).is_false()  # Only the producer whose timer runs opens.


func test_it_holds_open_while_a_leaving_unit_is_inside_and_then_closes() -> void:
	_gate(SOUTH, 2)
	_frame(20, 0.0)
	_gate(SOUTH, 0)
	_leave(TANK, SOUTH, 3)  # Born inside the doorway, three steps to go.
	for tick: int in [21, 22, 23]:
		_frame(tick, 0.5)
		assert_that(_door(SOUTH).region_rect).is_equal(Rect2(_region(&"door", 2)))
		assert_bool(_door(SOUTH).visible).is_true()
	_leave(TANK, -1, 0)  # Out on the apron: the hold ends at tick 24 and the gate closes.
	_frame(24, 0.0)
	assert_that(_door(SOUTH).region_rect).is_equal(Rect2(_region(&"door", 2)))
	_frame(26, 0.25)  # 150 ms into 300: half shut, frame 1.
	assert_that(_door(SOUTH).region_rect).is_equal(Rect2(_region(&"door", 1)))
	assert_bool(_door(SOUTH).visible).is_true()
	_frame(28, 0.5)  # 300 ms: at rest.
	assert_bool(_door(SOUTH).visible).is_false()


func test_a_unit_that_stays_inside_holds_it_at_most_door_hold_max_ms() -> void:
	_gate(SOUTH, 1)
	_frame(30, 0.0)
	_gate(SOUTH, 0)
	_leave(TANK, SOUTH, 5)
	_frame(31, 0.0)  # The hold begins at tick 31.
	var cap_ticks: int = int(ceil(_life().door_hold_max_ms / TICK_MS))  # 2000 ms: 30 ticks.
	_frame(31 + cap_ticks - 1, 0.0)
	assert_bool(_door(SOUTH).visible).is_true()
	assert_that(_door(SOUTH).region_rect).is_equal(Rect2(_region(&"door", 2)))
	_frame(31 + cap_ticks + 5, 0.0)  # Past the cap and the closing: shut though it is inside.
	assert_bool(_door(SOUTH).visible).is_false()


func test_a_pause_freezes_the_door() -> void:
	_gate(SOUTH, 3)
	_frame(40, 0.3)
	var shown: Rect2 = _door(SOUTH).region_rect
	var writes: int = _layer.life_writes()
	for _frame_index: int in 30:
		OS.delay_msec(2)  # The frame clock goes on, match time does not.
		_layer._process(1.0 / 60.0)
	assert_that(_door(SOUTH).region_rect).is_equal(shown)
	assert_int(_layer.life_writes()).is_equal(writes)  # And nothing is written again.


func test_a_site_a_blackout_and_stage_2_hide_the_door() -> void:
	var row: int = _snap.index_of(SOUTH)
	_gate(SOUTH, 2)
	_frame(50, 0.5)
	assert_bool(_door(SOUTH).visible).is_true()
	_snap.build_left[row] = 10  # A site.
	_frame(50, 0.6)
	assert_bool(_door(SOUTH).visible).is_false()
	_snap.build_left[row] = 0
	_snap.offline_until[row] = 60  # A blackout.
	_frame(51, 0.0)
	assert_bool(_door(SOUTH).visible).is_false()
	_snap.offline_until[row] = 0
	_frame(51, 0.5)
	assert_bool(_door(SOUTH).visible).is_true()
	_layer._entries[SOUTH].stage_shown = BuildingDamage.KRITISK  # Stage 2 (dmg2 shown).
	_frame(52, 0.0)
	assert_bool(_door(SOUTH).visible).is_false()


func test_an_enemy_door_moves_only_while_its_building_is_shown() -> void:
	_layer.reveal_enemies = false
	Rig.see(_snap, 1, [])  # Nothing seen; a new fog version makes the layer read it.
	_frame(60, 0.0)
	assert_bool(_layer.is_shown(_snap.index_of(ENEMY))).is_false()  # Not on a seen tile.
	_gate(ENEMY, 2)
	_frame(61, 0.5)
	assert_bool(_door(ENEMY).visible).is_false()
	Rig.see(_snap, 1, [Vector2i(21, 7)])
	_frame(61, 0.6)
	assert_bool(_layer.is_shown(_snap.index_of(ENEMY))).is_true()
	assert_bool(_door(ENEMY).visible).is_true()


func test_a_region_is_written_only_when_the_frame_changes() -> void:
	_gate(SOUTH, 4)
	_frame(70, 0.0)
	var writes: int = _layer.life_writes()
	_frame(70, 0.2)  # Still frame 0.
	assert_int(_layer.life_writes()).is_equal(writes)
	_gate(SOUTH, 3)
	_frame(71, 0.5)  # Frame 1.
	assert_int(_layer.life_writes()).is_equal(writes + 1)


func test_frames_that_open_hold_and_close_doors_make_no_object() -> void:
	for warm: int in 8:
		_cycle(100 + warm * 20)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for turn: int in 10:
		_cycle(300 + turn * 20)
	assert_int(int(Performance.get_monitor(Performance.OBJECT_COUNT))).is_equal(before)


func test_without_an_exit_left_column_every_door_stays_at_rest() -> void:
	var plain: MatchSnapshot = MatchSnapshot.new()
	assert_int(BuildingDoors.exit_column(plain).size()).is_equal(0)  # Built by hand.
	_runner.snapshot = plain
	plain.capture(_runner.world, null)
	plain.match_serial = _snap.match_serial
	plain.exit_left = PackedInt32Array()  # A snapshot without the column.
	_frame(80, 0.5)
	for id: int in [SOUTH, EAST, ENEMY]:
		assert_bool(_door(id).visible).is_false()


func test_the_door_times_are_data() -> void:
	for settings: LifeSettings in [LifeSettings.new(), load(PATH) as LifeSettings]:
		assert_int(settings.door_close_ms).is_equal(300)
		assert_int(settings.door_hold_max_ms).is_equal(2000)
	var text: String = FileAccess.get_file_as_string(PATH)
	assert_str(text).contains("\ndoor_close_ms = ")
	assert_str(text).contains("\ndoor_hold_max_ms = ")


func test_a_ghost_gets_no_door() -> void:
	var ghost: Sprite2D = auto_free(Sprite2D.new())
	_layer.world_sort.dress(ghost, DoorRig.sheet(), &"hull")
	BuildingAnims.dress_ghost(ghost, _layer.world_sort, DoorRig.sheet(), 1)
	assert_object(ghost.get_node_or_null("Door")).is_null()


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


## Sets building `id`'s gate timer.
func _gate(id: int, left: int) -> void:
	_set_exit(_snap.index_of(id), left)


## Stands unit `id` inside building `inside`'s footprint centre with `left` steps to go, or (for
## `inside` -1) out at its spawn with `left`.
func _leave(id: int, inside: int, left: int) -> void:
	var row: int = _snap.index_of(id)
	if inside >= 0:
		var at: int = _snap.index_of(inside)
		_snap.pos_x[row] = _snap.pos_x[at]
		_snap.pos_y[row] = _snap.pos_y[at] + 1000
	else:
		_snap.pos_x[row] = 8500
		_snap.pos_y[row] = 20500
	_set_exit(row, left)


## One open, hold and close of the SOUTH door from `tick`.
func _cycle(tick: int) -> void:
	_gate(SOUTH, 2)
	_frame(tick, 0.5)
	_gate(SOUTH, 0)
	_leave(TANK, SOUTH, 2)
	_frame(tick + 1, 0.5)
	_leave(TANK, -1, 0)
	_frame(tick + 2, 0.0)
	_frame(tick + 4, 0.5)
	_frame(tick + 9, 0.0)


## Writes `exit_left` of row `row` in the published snapshot.
func _set_exit(row: int, left: int) -> void:
	_snap.exit_left[row] = left


func _door(id: int) -> Sprite2D:
	return _layer.building(id).get_node("Door") as Sprite2D


func _facing(id: int) -> int:
	var row: int = _snap.index_of(id)
	return Buildings.facing(
		_snap.map_cols, _snap.map_rows, _snap.pos_x[row], _snap.pos_y[row], _snap.map_symmetry
	)


## The atlas region of frame `frame` of the door part `part` for player 1, read by key (not by the
## layer's base).
func _region(part: StringName, frame: int) -> Rect2i:
	var sort: WorldSort = _layer.world_sort
	return sort.atlas.region(DoorRig.ART_ID, part, -1, sort.slot_of(1), frame)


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
