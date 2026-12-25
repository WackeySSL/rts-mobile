extends GdUnitTestSuite
## The hidden-row rule of `PlayerView.columns()` (plan row P198, ADR 0020 section 1, ADR 0030
## section 7): the AI indexes the columns only at rows of `own_rows` and `seen_rows` or a `row_of()`
## answer of 0 or more. Two Normal `OpponentAi` play the first ticks of `perf_ai.tres` (the scout,
## first contact and the wave, as `tests/perf/test_ai_perf.gd`) on the views of `PlayerView.of`,
## once as they are and once with every hidden row of the view's columns poisoned: type
## `0x7FFFFFFF` (any table read of it fails) and every other field MISSING. A manager that read a
## hidden row would send other Commands or end on another state hash. After every think the
## poisoned copies still equal the World at the visible rows, and the World's own state is the one
## it was before the think (the hash): a manager wrote through no column.
##
## Phase 4b (ROADMAP Phase 4b AI row, audit row 259, plan row P4B-2): the same proof on the shipped
## Kestrel Flats skirmish with the shipped defs at Normal and Hard, long enough for the Phase 4b
## duties to fire. Each case plays ONE match with two sets of controllers (same seeds): the clean
## set drives the World and the poisoned set thinks on poisoned views of the same ticks, so the sim
## steps once. The clean play must emit the Phase 4b Commands of `P4B_TYPES` (mines and Hold), at
## Hard of `P4B_TYPES_HARD` (REPAIR and MEND too), and reach contact and a wave (the `perf_ai` case
## covers the strike search), and the poisoned set's Commands must be byte-equal to the clean set's.
## No `perf_ai_4b` case: its frozen `ai_4b` defs switch the Phase 4b duties off (no mine layer, no
## drone, air or tech types) and make no contact at Hard within 900 ticks, so it proves nothing
## beyond `perf_ai`. The Normal run ends before any REPAIR or MEND, and neither run builds anti-air
## (no aircraft is seen; `test_ai_air_tech.gd` covers it). A change of shipped AI data can move the
## tick counts and types; re-read them, never relax the equality.

const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")
const PATH: String = "res://data/scenarios/perf_ai.tres"
const OPPONENTS: Array[String] = [
	"res://data/dev/arena/ai/opponent_fossil.tres", "res://data/dev/arena/ai/opponent_renew.tres"
]
const LEVEL: String = "res://data/dev/arena/ai/difficulty/normal.tres"
const SEED: int = 42
## Long enough for both scouts, the first contact and a wave launch (tick 300 of the frozen defs).
const TICKS: int = 420
const POISON_TYPE: int = 0x7FFFFFFF
## Kestrel Flats with the shipped defs, seed 42: Normal first lays a mine at tick 4511 and holds at
## 5901; Hard lays at 5246, repairs at 6605, holds at 7251 and mends at 8340 (run to 8700).
const TICKS_NORMAL: int = 6000
const TICKS_HARD: int = 8700
## A vehicle goes to repair in few matches (1 of 6 measured), so the Hard run does not wait for one:
## at this tick every living armed ground vehicle drops to a quarter of its hp, for both sets alike.
## Before the first wave, since a wave keeps its hurt vehicles.
const HURT_TICK: int = 6600
## The Phase 4b Commands the clean play must emit at both levels: a mine laid and a stance (Hold).
const P4B_TYPES: Array[int] = [Command.Type.LAY_MINE, Command.Type.STANCE]
## The same at Hard, whose run also reaches the repair of a vehicle and the mend of a building.
const P4B_TYPES_HARD: Array[int] = [
	Command.Type.LAY_MINE, Command.Type.STANCE, Command.Type.REPAIR, Command.Type.MEND
]


## What a run leaves: the Commands as encoded ints, the final hash, the thinks made, the hidden rows
## that were poisoned, and the problems the poisoned run found.
class Result:
	var encoded: PackedInt32Array = PackedInt32Array()
	var final_hash: int = 0
	var thinks: int = 0
	var poisoned_rows: int = 0
	var problems: Array[String] = []
	var contact: bool = false
	var enemy_rows: int = 0
	var waves: int = 0
	var strike_tests: int = 0
	## Commands emitted by type (Command.Type value to count).
	var by_type: Dictionary[int, int] = {}


func test_poisoned_hidden_rows_change_neither_the_commands_nor_the_state() -> void:
	var clean: Result = _play(false)
	var poisoned: Result = _play(true)
	assert_array(poisoned.problems).is_empty()
	assert_int(clean.thinks).is_greater(100)
	assert_int(poisoned.thinks).is_equal(clean.thinks)
	# The poison was there to be read: hidden rows existed in the views.
	assert_int(poisoned.poisoned_rows).is_greater(0)
	assert_bool(clean.contact).is_true()
	# The sites that read other managers' rows were reached: a wave (`_tally`, `_value_in`) and a
	# strike search (`_take_list`), and the views held enemy rows that the fog hides.
	assert_int(clean.waves).is_greater(0)
	assert_int(clean.strike_tests).is_greater(0)
	assert_int(clean.enemy_rows).is_greater(0)
	assert_int(clean.encoded.size()).is_greater(0)
	assert_array(poisoned.encoded).is_equal(clean.encoded)
	assert_int(poisoned.final_hash).is_equal(clean.final_hash)


func test_poisoned_hidden_rows_change_nothing_in_the_shipped_skirmish_at_normal() -> void:
	_judge_shipped("normal", TICKS_NORMAL, P4B_TYPES)


func test_poisoned_hidden_rows_change_nothing_in_the_shipped_skirmish_at_hard() -> void:
	_judge_shipped("hard", TICKS_HARD, P4B_TYPES_HARD)


## The poison itself: a hidden row of the copies reads as poison, a visible one as the World's.
func test_the_poison_covers_exactly_the_hidden_rows() -> void:
	var world: World = SmokeRun.world_of(SEED, PATH)
	var view: PlayerView = PlayerView.of(world, 1)
	var rows: int = view.columns()[PlayerView.Column.ID].size()
	var before: Array[PackedInt32Array] = []
	for column: PackedInt32Array in view.columns():
		before.append(column.duplicate())
	var hidden: int = _poison(view)
	assert_int(hidden).is_equal(rows - view.own_rows.size() - view.seen_rows.size())
	for row: int in rows:
		var visible: bool = view.own_rows.has(row) or view.seen_rows.has(row)
		var got: Array[int] = []
		for column: PackedInt32Array in view.columns():
			got.append(column[row])
		if visible:
			var want: Array[int] = []
			for column: PackedInt32Array in before:
				want.append(column[row])
			assert_array(got).is_equal(want)
		else:
			assert_int(got[PlayerView.Column.TYPE]).is_equal(POISON_TYPE)
			assert_int(got[PlayerView.Column.HP]).is_equal(PlayerView.MISSING)


## The shipped skirmish at `level`: the Phase 4b Command types `required` are seen in the clean
## play, which reached contact and a wave, and the poisoned set sent the same.
func _judge_shipped(level: String, ticks: int, required: Array[int]) -> void:
	var pair: Array[Result] = _play_pair(level, ticks)
	var clean: Result = pair[0]
	var poisoned: Result = pair[1]
	print("P4B-2 shipped %s %d ticks Commands by type: %s" % [level, ticks, clean.by_type])
	for type: int in required:
		(
			assert_int(clean.by_type.get(type, 0))
			. override_failure_message("no Command of type %d in the clean play" % type)
			. is_greater(0)
		)
	assert_array(poisoned.problems).is_empty()
	assert_int(clean.thinks).is_greater(100)
	assert_int(poisoned.thinks).is_equal(clean.thinks)
	assert_int(poisoned.poisoned_rows).is_greater(0)
	assert_int(clean.enemy_rows).is_greater(0)
	assert_bool(clean.contact).is_true()
	assert_int(clean.waves).is_greater(0)
	assert_int(clean.encoded.size()).is_greater(0)
	assert_array(poisoned.encoded).is_equal(clean.encoded)


## One shipped match; [clean, poisoned] results. The clean controllers' Commands drive the World.
func _play_pair(level: String, ticks: int) -> Array[Result]:
	var clean: Result = Result.new()
	var poisoned: Result = Result.new()
	var world: World = SmokeRun.world_of(SEED, SmokeRun.FLATS)
	for problem: String in SmokeRun.attach_impl(world):
		poisoned.problems.append("sim impl: " + problem)
	var levels: Array[String] = [level, level]
	SmokeRun.seat_income(world, levels)
	var set_a: Array[AiController] = SmokeRun.controllers_of(SEED, SmokeRun.FLATS, levels)
	var set_b: Array[AiController] = SmokeRun.controllers_of(SEED, SmokeRun.FLATS, levels)
	var loop: MatchLoop = SmokeRun.loop_of(world, SEED, SmokeRun.FLATS)
	for tick: int in ticks:
		var commands: Array[Command] = []
		var shadow: Array[Command] = []
		if tick == HURT_TICK:
			_hurt_vehicles(world)
		for index: int in set_a.size():
			var ai: AiController = set_a[index]
			if (tick + ai.think_offset) % maxi(ai.think_period, 1) != 0:
				continue
			_think(ai, world, tick, false, clean, commands)
			_think(set_b[index], world, tick, true, poisoned, shadow)
		for command: Command in commands:
			command.encode(clean.encoded)
			clean.by_type[command.type] = clean.by_type.get(command.type, 0) + 1
		for command: Command in shadow:
			command.encode(poisoned.encoded)
		loop.step(world, commands)
	clean.final_hash = world.state_hash()
	poisoned.final_hash = clean.final_hash
	return [clean, poisoned]


## Every living armed ground vehicle of `world` drops to at most a quarter of its type's hp.
@warning_ignore("integer_division")
func _hurt_vehicles(world: World) -> void:
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if world.hp[row] <= 0 or world.type_speed[type] <= 0 or world.type_weapon[type] < 0:
			continue
		if AiRepair.VEHICLE_CLASSES & (1 << world.type_move_class[type]) != 0:
			world.hp[row] = mini(world.hp[row], world.type_max_hp[type] / 4)


## One think of `ai` on a view of `world`, poisoned or not, and the facts it adds to `result`.
func _think(
	ai: AiController, world: World, tick: int, poison: bool, result: Result, out: Array[Command]
) -> void:
	var view: PlayerView = PlayerView.of(world, ai.player_id)
	var before: int = world.state_hash()
	if poison:
		result.poisoned_rows += _poison(view)
	else:
		result.enemy_rows += _hidden_enemies(view)
	ai.think(view, out)
	result.thinks += 1
	var opponent: OpponentAi = ai as OpponentAi
	result.waves = maxi(result.waves, opponent.army.waves)
	result.strike_tests = maxi(result.strike_tests, opponent.striker.tests)
	result.contact = result.contact or opponent.memory.seen_unit_id.size() > 0
	if poison:
		_judge(world, view, before, tick, result)


## One match of TICKS ticks. With `poison` each think gets a view whose hidden rows are poisoned.
func _play(poison: bool) -> Result:
	var result: Result = Result.new()
	var world: World = SmokeRun.world_of(SEED, PATH)
	for problem: String in SmokeRun.attach_impl(world):
		result.problems.append("sim impl: " + problem)
	var loop: MatchLoop = SmokeRun.loop_of(world, SEED, PATH)
	var level: AiDifficultyDef = load(LEVEL) as AiDifficultyDef
	var controllers: Array[AiController] = []
	for index: int in OPPONENTS.size():
		var player: int = index + 1
		var rng: DetRandom = DetRandom.create(SEED, DetRandom.STREAM_AI_BASE + player)
		var def: OpponentDef = load(OPPONENTS[index]) as OpponentDef
		controllers.append(AiFactory.create(def, level, player, rng))
	for tick: int in TICKS:
		var commands: Array[Command] = []
		for ai: AiController in controllers:
			if (tick + ai.think_offset) % maxi(ai.think_period, 1) != 0:
				continue
			_think(ai, world, tick, poison, result, commands)
		for command: Command in commands:
			command.encode(result.encoded)
		loop.step(world, commands)
	result.final_hash = world.state_hash()
	return result


## Replaces the view's seven public columns by copies in which every hidden row is poisoned; returns
## how many rows that was. The getters keep their own copies, so `row_of` and the lists are as made.
func _poison(view: PlayerView) -> int:
	var hidden: int = 0
	var columns: Array[PackedInt32Array] = view.columns()
	for row: int in columns[PlayerView.Column.ID].size():
		if view._shown[row] != 0:
			continue
		hidden += 1
		for column: int in columns.size():
			columns[column][row] = POISON_TYPE if column == PlayerView.Column.TYPE else -1
	# One more poisoned row past the end, so an index of -1 (a dropped `row < 0` guard) reads it.
	for column: int in columns.size():
		columns[column].append(POISON_TYPE if column == PlayerView.Column.TYPE else -1)
	return hidden


## How many rows of the view are hidden and belong to another player.
func _hidden_enemies(view: PlayerView) -> int:
	var found: int = 0
	for row: int in view._shown.size():
		if view._shown[row] == 0 and view._owner[row] > 0 and view._owner[row] != view.player:
			found += 1
	return found


## After a think: the visible entries of the copies still hold the World's values, and the World is
## as it was.
func _judge(world: World, view: PlayerView, before: int, tick: int, result: Result) -> void:
	var tag: String = "tick %d player %d" % [tick, view.player]
	if world.state_hash() != before:
		result.problems.append(tag + ": a think changed the World")
	var live: Array[PackedInt32Array] = [
		world.unit_id,
		world.owner,
		world.type_index,
		world.pos_x,
		world.pos_y,
		world.hp,
		world.build_left
	]
	var columns: Array[PackedInt32Array] = view.columns()
	for rows: PackedInt32Array in [view.own_rows, view.seen_rows]:
		for row: int in rows:
			for column: int in columns.size():
				if columns[column][row] != live[column][row]:
					result.problems.append("%s: column %d row %d was written" % [tag, column, row])
					return
