extends GdUnitTestSuite
## The HQ vehicle's declared state (plan row P852, ADR 0063 sections 1, 2, 5, 6 and 12): the row
## column `deploy_cell` and the type tables `type_deploys_to`, `type_deploy_ticks` and
## `type_owned_max` in the layout (STATE_FORMAT 11), the snapshot's copies, the PlayerView's
## accessors, Command type 21 (a unit that cannot deploy: dropped and counted), the events 10 and
## 11, `Deploy.DEPLOYING` and `Deploy.DEPLOYED` with DIED flag 6 and the `count_losses` skip. No
## rule uses any of it yet, so every default leaves a run as it was.

const ViewWorlds: GDScript = preload("res://tests/sim/support/view_worlds.gd")
const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const ARENA_PATH: String = "res://data/scenarios/perf_arena.tres"
const SEED: int = 42
const TYPE_TABLES: Array[StringName] = [&"type_deploys_to", &"type_deploy_ticks", &"type_owned_max"]


func _other_lists() -> Array:
	var lists: Array = [World.WEAPON_ARRAYS, World.PROJECTILE_ARRAYS, World.MAP_ARRAYS]
	lists.append_array([World.SCRATCH_ARRAYS, World.RUNTIME_ARRAYS, World.PLAYER_ARRAYS])
	lists.append_array([World.ORE_ARRAYS, World.GHOST_ARRAYS, World.DERIVED_ARRAYS])
	lists.append_array([World.SETUP_ARRAYS, World.PAD_ARRAYS, World.UPGRADE_ARRAYS])
	lists.append_array([World.PASSENGER_ARRAYS, World.MINE_ARRAYS, World.MINE_SEEN_ARRAYS])
	return lists


## The layout version, the lists, and that each new array is in exactly one shape list.
func test_the_layout_version_and_the_new_arrays_are_the_contract() -> void:
	assert_int(World.STATE_FORMAT).is_equal(13)  # 11 at P852; 12 P697f; 13 row 125.
	assert_int(World.ROW_ARRAYS.size()).is_equal(37)  # P697f: three columns; row 125: `stagger`.
	assert_array(World.ROW_ARRAYS.slice(30, 33)).is_equal(
		[&"exit_left", &"exit_dir", &"deploy_cell"]
	)
	# Row 240 appended type_exit_front last.
	assert_array(World.TYPE_ARRAYS.slice(-6)).is_equal(
		[&"type_door_depth", &"type_door_depth_e"] + TYPE_TABLES + [&"type_exit_front"]
	)
	var names: PackedStringArray = World.hash_section_names()
	assert_str(names[34]).is_equal("deploy_cell")
	assert_array(names.slice(35, 39)).is_equal(
		["field_best", "field_stall", "field_near", "stagger"]
	)
	assert_int(names.size()).is_equal(World.ROW_ARRAYS.size() + World.HASH_OTHER_SECTIONS)
	var lists: Array = _other_lists()
	for column: StringName in [&"deploy_cell"] + TYPE_TABLES:
		assert_int(typeof(World.new().get(column))).is_equal(TYPE_PACKED_INT32_ARRAY)
		var found: int = 0
		for list: Array in lists + [World.ROW_ARRAYS, World.TYPE_ARRAYS]:
			found += 1 if list.has(column) else 0
		assert_int(found).override_failure_message(column).is_equal(1)
	assert_bool(World.ROW_ARRAYS.has(&"deploy_cell")).is_true()
	for column: StringName in TYPE_TABLES:
		assert_bool(World.TYPE_ARRAYS.has(column)).override_failure_message(column).is_true()


## The sanitizer reader accepts the format (a harness dump of format 11 must load).
func test_the_sanitizer_reader_knows_the_format() -> void:
	var text: String = FileAccess.get_file_as_string("res://native/sim_kernels/sanitizer/dump.h")
	var at: int = text.find("KNOWN_FORMATS[] = {")
	assert_int(at).is_greater(0)
	var list: String = text.substr(at, text.find("}", at) - at)
	assert_bool(list.contains(" %d " % World.STATE_FORMAT)).is_true()


## A new row starts with no deploy target; the type tables of a hand-built type are padded.
func test_defaults_are_zero_and_padded() -> void:
	var world: World = World.new()
	world.type_ids.append(&"tank")
	world.prepare()
	for _i: int in 3:
		world.add_unit(0, 0, 2000, 2000)
	assert_array(world.deploy_cell).is_equal([0, 0, 0])
	assert_array(world.type_deploys_to).is_equal([-1])
	assert_array(world.type_deploy_ticks).is_equal([0])
	assert_array(world.type_owned_max).is_equal([0])


## The loader copies the three UnitDef fields; a type with none keeps the defaults.
func test_world_load_copies_the_unit_def_fields() -> void:
	var hq: BuildingDef = BuildingDef.new()
	hq.type_id = &"hq_probe"
	var vehicle: UnitDef = UnitDef.new()
	vehicle.type_id = &"vehicle_probe"
	vehicle.deploys_to = hq
	vehicle.deploy_ticks = 45
	vehicle.owned_max = 1
	var plain: UnitDef = UnitDef.new()
	plain.type_id = &"plain_probe"
	var world: World = World.new()
	var at: int = WorldLoad._type_for(world, vehicle)
	var plain_at: int = WorldLoad._type_for(world, plain)
	world.prepare()
	assert_int(world.type_deploys_to[at]).is_equal(world.type_ids.find(&"hq_probe"))
	assert_int(world.type_deploy_ticks[at]).is_equal(45)
	assert_int(world.type_owned_max[at]).is_equal(1)
	(
		assert_array(
			[
				world.type_deploys_to[plain_at],
				world.type_deploy_ticks[plain_at],
				world.type_owned_max[plain_at]
			]
		)
		. is_equal([-1, 0, 0])
	)
	assert_int(world.type_deploys_to[world.type_ids.find(&"hq_probe")]).is_equal(-1)
	assert_int(UnitDef.new().deploy_ticks + UnitDef.new().owned_max).is_equal(0)
	assert_object(UnitDef.new().deploys_to).is_null()


## A change in `deploy_cell` alone changes the state hash and its own section only.
func test_the_column_feeds_only_its_own_section() -> void:
	var world: World = World.new()
	world.prepare()
	world.add_unit(0, 0, 2000, 2000)
	world.add_unit(0, 0, 4000, 2000)
	var base: int = world.state_hash()
	var sections: PackedStringArray = World.hash_section_names()
	var before: PackedInt64Array = WorldHash.hash_parts(world)
	world.deploy_cell[1] = 7
	assert_int(world.state_hash()).is_not_equal(base)
	var after: PackedInt64Array = WorldHash.hash_parts(world)
	var moved: PackedStringArray = PackedStringArray()
	for at: int in sections.size():
		if after[at] != before[at]:
			moved.append(sections[at])
	assert_array(moved).is_equal(["deploy_cell"])
	world.deploy_cell[1] = 0
	assert_int(world.state_hash()).is_equal(base)


## The type tables are rules: a change moves the definitions hash, not the state hash.
func test_the_type_tables_feed_the_definitions_hash() -> void:
	var world: World = World.new()
	world.type_ids.append(&"tank")
	world.prepare()
	var defs: int = world.defs_hash()
	for column: StringName in TYPE_TABLES:
		var values: PackedInt32Array = world.get(column)
		values[0] += 1
		world.set(column, values)
		assert_int(world.defs_hash()).override_failure_message(column).is_not_equal(defs)
		values[0] -= 1
		world.set(column, values)
		assert_int(world.defs_hash()).override_failure_message(column).is_equal(defs)


## The snapshot lists and copies what the view reads, not views of the World's arrays.
func test_the_snapshot_copies_what_copied_lists() -> void:
	# `type_owned_max` too since P859: the build drawer shows the limit (FULL).
	for column: StringName in TYPE_TABLES + [&"deploy_cell"]:
		assert_bool(MatchSnapshot.COPIED.has(column)).override_failure_message(column).is_true()
		(
			assert_bool(MatchSnapshot.NOT_COPIED.has(column))
			. override_failure_message(column)
			. is_false()
		)
	var world: World = World.new()
	world.type_ids.append(&"tank")
	world.prepare()
	world.add_unit(0, 0, 2000, 2000)
	world.add_unit(0, 0, 4000, 2000)
	world.deploy_cell[1] = 9
	world.type_deploys_to[0] = 5
	world.type_deploy_ticks[0] = 45
	world.type_owned_max[0] = 1
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	assert_array(snap.deploy_cell).is_equal([0, 9])
	assert_array(snap.type_deploys_to).is_equal([5])
	assert_array(snap.type_deploy_ticks).is_equal([45])
	assert_array(snap.type_owned_max).is_equal([1])
	world.deploy_cell[1] = 0
	assert_array(snap.deploy_cell).is_equal([0, 9])


## Player 1 owns a vehicle (row of RIFLE_1) and sees player 2's NEAR_FOE; the two are given the
## deploy state by hand. `ViewWorlds.crafted` has real fog: FAR_FOE is hidden from player 1.
func _deploying_world() -> World:
	var world: World = ViewWorlds.crafted()
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	world.type_deploys_to[rifle] = Worlds.type_of(world, "headquarters")
	world.type_deploy_ticks[rifle] = 40
	world.tick = 100
	return world


func _put(world: World, id: int, cell: int, ready: int) -> int:
	var row: int = world.index_of(id)
	world.deploy_cell[row] = cell
	world.carry_mode[row] = Deploy.DEPLOYING
	world.ready_tick[row] = ready
	return row


## An own row shows its cell always and its progress once it counts down; a seen enemy row only
## from the set-up on; a hidden row never; a row that does not deploy shows 0.
func test_the_view_shows_an_own_target_and_a_seen_enemy_only_in_set_up() -> void:
	var world: World = _deploying_world()
	var own: int = _put(world, ViewWorlds.RIFLE_1, 77, 0)  # Driving: no ready_tick yet.
	var foe: int = _put(world, ViewWorlds.NEAR_FOE, 88, 0)
	var hidden: int = _put(world, ViewWorlds.FAR_FOE, 99, 0)
	var view: PlayerView = PlayerView.of(world, 1)
	assert_int(view.row_deploy_cell(own)).is_equal(77)
	assert_int(view.row_deploy_progress(own)).is_equal(0)
	assert_int(view.row_deploy_cell(foe)).is_equal(0)  # Driving: the target stays hidden.
	assert_int(view.row_deploy_progress(foe)).is_equal(0)
	assert_int(view.row_deploy_cell(view.row_of(world.unit_id[hidden]))).is_equal(
		PlayerView.MISSING
	)
	assert_int(view.row_deploy_cell(-1)).is_equal(PlayerView.MISSING)
	assert_int(view.row_deploy_progress(999)).is_equal(PlayerView.MISSING)
	# Set-up: ready_tick = tick + 20 of 40 ticks is half done, for the own row and the seen enemy.
	world.ready_tick[own] = 120
	world.ready_tick[foe] = 130
	view = PlayerView.of(world, 1)
	assert_int(view.row_deploy_cell(foe)).is_equal(88)
	assert_array([view.row_deploy_progress(own), view.row_deploy_progress(foe)]).is_equal([50, 25])
	# Over the end it stays at 100; a row with the cell but no mode shows no progress.
	world.ready_tick[own] = 90
	world.carry_mode[foe] = 0
	view = PlayerView.of(world, 1)
	assert_int(view.row_deploy_progress(own)).is_equal(100)
	assert_array([view.row_deploy_cell(foe), view.row_deploy_progress(foe)]).is_equal([0, 0])
	var other: PlayerView = PlayerView.of(world, 2)
	assert_int(other.row_deploy_cell(other.row_of(world.unit_id[own]))).is_equal(PlayerView.MISSING)
	assert_int(view.type_deploys_to[world.type_index[own]]).is_greater_equal(0)
	assert_int(view.type_deploy_ticks[world.type_index[own]]).is_equal(40)


## Command type 21 exists; a DEPLOY for a unit whose type does not deploy (the rifle) is dropped and
## counted, and nothing moves (the whole rule is `test_deploy.gd`, P854).
func test_deploy_command_is_dropped_and_counted() -> void:
	assert_int(Command.Type.DEPLOY).is_equal(21)
	var world: World = _deploying_world()
	var row: int = world.index_of(ViewWorlds.RIFLE_1)
	var command: Command = Command.new()
	command.type = Command.Type.DEPLOY
	command.player_id = 1
	command.unit_ids = PackedInt32Array([ViewWorlds.RIFLE_1])
	command.target_x = 5500
	command.target_y = 5500
	var before: int = world.dropped_commands
	var hash_before: int = world.state_hash()
	Sim.step(world, [command] as Array[Command])
	assert_int(world.dropped_commands).is_equal(before + 1)
	assert_int(world.carry_mode[row]).is_equal(0)
	assert_int(world.deploy_cell[row]).is_equal(0)
	assert_int(world.order[row]).is_equal(World.Order.IDLE)
	assert_int(hash_before).is_not_equal(0)


func test_the_event_numbers_and_the_constants() -> void:
	assert_int(World.Event.DEPLOYED).is_equal(10)
	assert_int(World.Event.DEPLOY_REFUSED).is_equal(11)
	assert_int(World.Event.REPAIRED).is_equal(8)
	assert_int(Deploy.DEPLOYING).is_equal(4)
	assert_int(Deploy.DEPLOYED).is_equal(-6)
	assert_int(Removal.FLAG_DEPLOYED).is_equal(6)
	assert_int(Removal.died_flag(Deploy.DEPLOYED)).is_equal(6)
	assert_int(Removal.died_flag(Production.SOLD)).is_equal(3)
	assert_int(Removal.died_flag(0)).is_equal(0)


## A row marked DEPLOYED counts no loss; an unmarked death of the same owner counts one.
func test_a_deployed_row_counts_no_loss() -> void:
	var world: World = ViewWorlds.crafted()
	world.had_producer[1] = 1
	var deployed: int = world.index_of(ViewWorlds.RIFLE_1)
	var plain: int = world.index_of(ViewWorlds.HARVESTER_1)
	world.hp[deployed] = 0
	world.build_left[deployed] = Deploy.DEPLOYED
	Outcome.count_losses(world)
	assert_int(world.stat_lost_units[1]).is_equal(0)
	world.hp[plain] = 0
	Outcome.count_losses(world)
	assert_int(world.stat_lost_units[1]).is_equal(1)


func test_the_died_record_carries_flag_6() -> void:
	var world: World = ViewWorlds.crafted()
	var row: int = world.index_of(ViewWorlds.RIFLE_1)
	world.hp[row] = 0
	world.build_left[row] = Deploy.DEPLOYED
	world.events.clear()
	world.remove_dead()
	var at: int = -1
	for i: int in range(0, world.events.size(), World.EVENT_STRIDE):
		if world.events[i] == World.Event.DIED and world.events[i + 1] == ViewWorlds.RIFLE_1:
			at = i
	assert_int(at).is_greater_equal(0)
	assert_int(world.events[at + Removal.DIED_FLAG_AT]).is_equal(Removal.FLAG_DEPLOYED)


## Nothing writes the state yet: 300 ticks of the arena leave `deploy_cell` at 0 and no row in
## `Deploy.DEPLOYING` or marked `Deploy.DEPLOYED`.
func test_the_arena_keeps_the_new_columns_at_zero_for_300_ticks() -> void:
	var scenario: ScenarioDef = load(ARENA_PATH) as ScenarioDef
	var world: World = World.from_scenario(scenario, DetRandom.create(SEED, DetRandom.STREAM_SIM))
	var loop: MatchLoop = MatchLoop.create(scenario, ARENA_PATH, SEED, world)
	var none: Array[Command] = []
	for _tick: int in 300:
		loop.step(world, none)
		assert_int(world.deploy_cell.count(0)).is_equal(world.deploy_cell.size())
		assert_int(world.carry_mode.count(Deploy.DEPLOYING)).is_equal(0)
		assert_int(world.build_left.count(Deploy.DEPLOYED)).is_equal(0)
	for table: StringName in TYPE_TABLES:
		var values: PackedInt32Array = world.get(table)
		assert_int(values.count(values[0])).is_equal(values.size())
