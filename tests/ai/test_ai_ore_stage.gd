extends GdUnitTestSuite
## Depleted ore (plan row 104, Michael 2026-12-09): the AI reads the stage a player sees of each
## explored ore cell (`PlayerView.ore_stage`, the field art's `OreStage` rule) and nothing of a cell
## it never explored; with `ore_stage_aware` it passes over DRY ore when it aims a refinery, unless
## every known own-kind cell is DRY, and ranks the aim again at each refinery it places.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")
const FileScan: GDScript = preload("res://tests/support/file_scan.gd")

## Every ore cell this close (in tiles) to the cell the AI aims at is mined out: its field.
const FIELD_TILES: int = 6


func test_the_view_gives_the_field_arts_stage_of_an_explored_cell_and_none_of_an_unexplored(
) -> void:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	world.fog.explored.fill(0)
	var most: int = world.ore_cell_max
	var amounts: Array[int] = [most, most * 2 / 3 + 1, most * 2 / 3, most / 3 + 1, most / 3, 0]
	for at: int in amounts.size():
		world.ore_amount[at] = amounts[at]
		world.fog.explored[world.ore_cell[at]] = 1  # Player 1's block comes first.
	world.ore_amount[amounts.size()] = 0  # A dry cell player 1 never explored.
	var view: PlayerView = PlayerView.of(world, 1)
	for at: int in amounts.size():
		assert_int(view.ore_stage(at)).override_failure_message(str(amounts[at])).is_equal(
			FieldLayer.stage_of(amounts[at], most)
		)
	assert_int(view.ore_stage(0)).is_equal(OreStage.FULL)
	assert_int(view.ore_stage(1)).is_equal(OreStage.FULL)
	assert_int(view.ore_stage(2)).is_equal(OreStage.HALF)
	assert_int(view.ore_stage(4)).is_equal(OreStage.DRY)
	assert_int(view.ore_stage(amounts.size())).is_equal(-1)  # Under the shroud: nothing known.
	assert_int(view.ore_stage(-1)).is_equal(-1)
	assert_int(view.ore_stage(world.ore_cell.size())).is_equal(-1)
	world.ore_amount[0] = 0  # A copy: the view does not follow the World.
	assert_int(view.ore_stage(0)).is_equal(OreStage.FULL)


func test_a_refinery_aims_past_a_mined_out_field_and_the_old_level_does_not() -> void:
	var world: World = _flats()
	var first: Vector2i = _aim_after_refinery(_economy(true), world)
	_mine_out(world, first)
	var aware: AiEconomy = _economy(true)
	var aim: Vector2i = _aim_after_refinery(aware, world)
	assert_object(aim).is_not_equal(first)
	assert_int(_stage_at(world, aim)).is_not_equal(OreStage.DRY)
	assert_object(_aim_after_refinery(_economy(false), world)).is_equal(first)


func test_the_aim_is_ranked_again_at_the_next_refinery() -> void:
	var world: World = _flats()
	var aware: AiEconomy = _economy(true)
	var blind: AiEconomy = _economy(false)
	var first: Vector2i = _aim_after_refinery(aware, world)
	assert_object(_aim_after_refinery(blind, world)).is_equal(first)
	_mine_out(world, first)
	var second: Vector2i = _aim_after_refinery(aware, world)
	assert_object(second).is_not_equal(first)
	assert_int(_stage_at(world, second)).is_not_equal(OreStage.DRY)
	assert_object(_aim_after_refinery(blind, world)).is_equal(first)  # Kept for the match.


func test_with_every_known_cell_dry_the_aim_is_the_old_one() -> void:
	var world: World = _flats()
	var first: Vector2i = _aim_after_refinery(_economy(false), world)
	world.ore_amount.fill(0)
	assert_object(_aim_after_refinery(_economy(true), world)).is_equal(first)


func test_rich_ore_the_player_never_explored_is_not_aimed_at() -> void:
	var world: World = _flats()
	var first: Vector2i = _aim_after_refinery(_economy(true), world)
	_mine_out(world, first)
	# Only the dry field is explored: the rich fields elsewhere are not known, so the aim stays.
	for index: int in world.ore_cell.size():
		if world.ore_amount[index] > 0:
			world.fog.explored[world.ore_cell[index]] = 0  # Player 1's block comes first.
	assert_object(_aim_after_refinery(_economy(true), world)).is_equal(first)


func test_only_the_live_levels_read_the_stage_and_the_frozen_ones_do_not() -> void:
	for level: String in ["easy", "normal", "hard"]:
		var live: AiDifficultyDef = Rig.level_of(level)
		assert_int(live.ore_stage_aware).override_failure_message(level).is_equal(1)
		for frozen_dir: String in ["res://data/dev/arena/ai/", "res://data/dev/arena/ai_4b/"]:
			var path: String = frozen_dir + "difficulty/" + level + ".tres"
			var frozen: AiDifficultyDef = load(path) as AiDifficultyDef
			assert_int(frozen.ore_stage_aware).override_failure_message(path).is_equal(0)


## Michael's yes for the missions too (Beslutninger row 72): every mission opponent that is an
## `OpponentDef` (the others are scripted `TutorialAi`s, which aim no refinery) plays a level that
## reads the ore stage, a missing level counting as Normal's file (`MatchRunner.opponent_levels`).
func test_every_mission_opponent_that_aims_refineries_plays_a_level_that_reads_the_stage() -> void:
	var checked: int = 0
	for path: String in FileScan.list_files("res://data/missions/", ".tres"):
		var mission: MissionDef = load(path) as MissionDef
		if mission == null:
			continue  # The scripted opponents' own files.
		for index: int in mission.opponents.size():
			if not mission.opponents[index] is OpponentDef:
				continue
			var level: AiDifficultyDef = (
				mission.opponent_levels[index] if index < mission.opponent_levels.size() else null
			)
			if level == null:
				level = Rig.level_of("normal")
			var note: String = "%s seat %d" % [path, index]
			assert_int(level.ore_stage_aware).override_failure_message(note).is_equal(1)
			checked += 1
	assert_int(checked).is_greater_equal(2)  # c1m6 and c2m6 at least.


# --- Helpers ---------------------------------------------------------------------------------


## The fossil mirror of Kestrel Flats with the fog open.
func _flats() -> World:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	AiRig.explore_all(world)
	return world


## An economy of player 1 at the live Normal level, reading the ore stage or not.
func _economy(aware: bool) -> AiEconomy:
	var level: AiDifficultyDef = Rig.level_of("normal").duplicate() as AiDifficultyDef
	level.ore_stage_aware = 1 if aware else 0
	return AiEconomy.create(Rig.def_of("fossil"), level, 1)


## The ore tile `economy` aims its refinery at once it has placed one (which then stands).
func _aim_after_refinery(economy: AiEconomy, world: World) -> Vector2i:
	var type: int = AiRig.type_of(world, "refinery")
	var queue: int = 1 * World.TABS + World.Tab.STRUCTURES
	world.queue_type[queue * world.queue_slots] = type
	world.queue_count[queue] = 1
	world.queue_progress[queue] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK
	var mind: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	var placed: Array[Command] = []
	for _think: int in 12:
		mind.commands_left = 99
		var out: Array[Command] = []
		economy.run(
			PlayerView.of(world, 1), mind, DetRandom.create(1, DetRandom.STREAM_AI_BASE), out
		)
		for command: Command in out:
			if command.type == Command.Type.PLACE:
				placed.append(command)
		if not placed.is_empty():
			break
	assert_int(placed.size()).is_equal(1)
	world.queue_count[queue] = 0
	world.add_building(
		1,
		type,
		placed[0].target_x / PlayerView.MILLI_PER_TILE,
		placed[0].target_y / PlayerView.MILLI_PER_TILE
	)
	return economy._ore


## Mines out every ore cell within `FIELD_TILES` of `tile`.
func _mine_out(world: World, tile: Vector2i) -> void:
	for index: int in world.ore_cell.size():
		var cell: int = world.ore_cell[index]
		var at: Vector2i = Vector2i(cell % world.map_cols, cell / world.map_cols)
		if absi(at.x - tile.x) <= FIELD_TILES and absi(at.y - tile.y) <= FIELD_TILES:
			world.ore_amount[index] = 0


## The stage player 1 sees of the ore cell on `tile` (-1: none there).
func _stage_at(world: World, tile: Vector2i) -> int:
	var index: int = world.ore_cell.find(tile.y * world.map_cols + tile.x)
	return PlayerView.of(world, 1).ore_stage(index)
