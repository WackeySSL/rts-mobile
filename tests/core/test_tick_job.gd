extends GdUnitTestSuite
## TickJob's guards (ADR 0012 section 2, plan P38j): a job that may run on a worker thread holds
## only sim objects, reaches no Node and no Resource, and its files name no tree, input, OS,
## autoload, signal or deferred call. The jobs here run the perf arena (seed 42) directly, with no
## runner, the native kernels attached (ADR 0013 section 3; verify.sh always builds the library).

const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const HoldingProbe: GDScript = preload("res://tests/core/support/holding_probe.gd")
const CapturingSnapshot: GDScript = preload("res://tests/core/support/capturing_snapshot.gd")
const RecordingAi: GDScript = preload("res://tests/core/support/recording_ai.gd")
const DummyStart: GDScript = preload("res://tests/core/support/dummy_start.gd")
const SlowAi: GDScript = preload("res://tests/core/support/slow_ai.gd")
const SlowFree: GDScript = preload("res://tests/core/support/slow_free_snapshot.gd")
const ARENA_PATH: String = "res://data/scenarios/perf_arena.tres"
const SEED: int = 42
## How long before run() a late job is posted: far longer than any run, as a worker woken late.
const LATE_USEC: int = 5_000_000
## The types a TickJob property may have, and the contract's fields with theirs.
const ALLOWED_TYPES: Array[String] = [
	"World",
	"MatchLoop",
	"SimProbe",
	"MatchSnapshot",
	"Array[Command]",
	"Array[AiController]",
	"AiBatch",
	"Semaphore",
	"int",
	"bool",
]
const CONTRACT_FIELDS: Dictionary[String, String] = {
	"world": "World",
	"loop": "MatchLoop",
	"probe": "SimProbe",
	"commands": "Array[Command]",
	"controllers": "Array[AiController]",
	"batch": "AiBatch",
	"snapshot": "MatchSnapshot",
	"previous": "MatchSnapshot",
	"post_usec": "int",
	"end_usec": "int",
}
## The code of game/core that runs inside TickJob.run() on the worker (game/ai has its own scan).
const WORKER_FILES: Array[String] = [
	"res://game/core/TickJob.gd",
	"res://game/core/AiDriver.gd",
	"res://game/core/AiBatch.gd",
	"res://game/core/MatchSnapshot.gd",
	"res://game/core/TimingProbe.gd",
	"res://game/core/StepProbe.gd",
]
## The banned names, each matched in code after string literals and comments are stripped, with a
## line it must flag and a legal line it must pass, at the same index. `get_node` is a prefix, so
## get_node_or_null and the other get_node* lookups are banned too; emit_signal is a signal
## emission like `.emit(`.
const BANNED: Array[String] = [
	r"\bget_tree\b",
	r"\bget_node",
	r"\bEngine\.",
	r"\bInput\.",
	r"\bOS\.",
	r"\bCommandQueue\b",
	r"\bDetRng\b",
	r"\bsignal\s",
	r"\.emit\(",
	r"\bcall_deferred\(",
	r"\bemit_signal\b",
]
const FLAGGED: Array[String] = [
	"var tree: SceneTree = get_tree()",
	'var hud: Node = holder.get_node_or_null("Hud")',
	"var frame: int = Engine.get_process_frames()",
	'if Input.is_action_pressed("ui_accept"):',
	"OS.delay_msec(1)",
	"CommandQueue.drain_into(commands)",
	"var rng: DetRandom = DetRng.create(1, 2)",
	"signal published(tick: int)",
	"published.emit(snapshot.tick)",
	'call_deferred("publish")',
	'emit_signal(&"published", snapshot.tick)',
]
const LEGAL: Array[String] = [
	"var budget_tree: int = 0",
	"var budget_node: int = 0",
	'var label: String = "Engine.get_process_frames()"',
	"TouchInput.reset()",
	"var x: int = pos_x[0]  # OS.delay_msec(1) is banned",
	"var stats: CommandQueueStats = null",
	"var rng: DetRandom = world.rng  # not DetRng",
	"var signal_count: int = 0",
	"var count: int = probe.emitted(1)",
	"var call_deferred_count: int = 0",
	"var emit_signal_count: int = 0",
]
const STRING_LITERAL: String = r"\"(?:[^\"\\]|\\.)*\"|'(?:[^'\\]|\\.)*'"


## Every script variable of a TickJob has an allowed type, and the contract's fields are there with
## theirs. run() steps the tick, captures it, and empties the command list after the step: the
## command is applied once, and a second run neither records nor stamps it again.
func test_the_property_list_holds_only_the_allowed_types_and_run_clears_the_commands() -> void:
	var job: TickJob = _arena_job()
	var types: Dictionary[String, String] = {}
	for property: Dictionary in job.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			types[String(property["name"])] = _type_name(property)
	var wrong: Array[String] = []
	for name: String in types:
		if not ALLOWED_TYPES.has(types[name]):
			wrong.append("%s: %s" % [name, types[name]])
	assert_array(wrong).is_empty()
	for name: String in CONTRACT_FIELDS:
		assert_str(types.get(name, "missing")).override_failure_message(name).is_equal(
			CONTRACT_FIELDS[name]
		)
	var command: Command = Command.move(1, PackedInt32Array([1]), 30500, 20500)
	job.commands.append(command)
	job.run()
	assert_bool(job.commands.is_empty()).is_true()
	# The arena's two scenario orders come first.
	assert_array([command.tick, command.sequence, job.loop.next_sequence]).is_equal([0, 2, 3])
	assert_array([job.snapshot.tick, job.world.tick]).is_equal([1, 1])
	var logged: int = job.loop.replay.commands.size()
	job.previous = job.snapshot
	job.snapshot = _new_snapshot()
	job.run()
	assert_array([command.tick, command.sequence, job.loop.next_sequence]).is_equal([0, 2, 3])
	assert_array([job.snapshot.tick, job.loop.replay.commands.size()]).is_equal([2, logged])


## job_usec is the job's own wall clock on the thread that ran it (ADR 0012 section 1), not the wait
## since the post: a job posted 5 s before run() keeps that post_usec, ends inside the run, and its
## job_usec is at least Sim.step and at most the run.
func test_job_usec_is_the_run_and_not_the_wait_since_the_post() -> void:
	var job: TickJob = _arena_job()
	var before: int = Time.get_ticks_usec()
	job.post_usec = before - LATE_USEC
	job.run()
	var after: int = Time.get_ticks_usec()
	var snap: MatchSnapshot = job.snapshot
	assert_array([snap.post_usec, snap.end_usec]).is_equal([job.post_usec, job.end_usec])
	assert_int(snap.end_usec).is_between(before, after)
	assert_int(snap.end_usec - snap.post_usec).is_greater_equal(LATE_USEC)
	assert_int(snap.step_usec).is_greater(0)
	assert_int(snap.job_usec).is_between(snap.step_usec, after - before)


## Row 211 PR 4: the free of the discarded snapshot is timed apart (`discard_usec`): it is outside
## job_usec, which starts after it, and inside the span from the run's start to its end; a job with
## nothing to free reports -1.
func test_the_discard_free_is_timed_apart_from_the_job() -> void:
	var job: TickJob = _arena_job()
	job.run()
	assert_int(job.snapshot.discard_usec).is_equal(-1)  # Nothing was handed over.
	var next: TickJob = _arena_job()
	next.discard = SlowFree.new()
	var before: int = Time.get_ticks_usec()
	next.run()
	var snap: MatchSnapshot = next.snapshot
	assert_object(next.discard).is_null()
	assert_int(snap.discard_usec).is_greater_equal(SlowFree.FREE_USEC)
	assert_int(snap.discard_usec + snap.job_usec).is_less_equal(snap.end_usec - before)


## The timings come after the capture, and job_usec counts the capture with the step (ADR 0012
## section 4): with a snapshot whose capture() takes 2 ms more and stamps where it returns, the
## end is at or after that stamp, and job_usec holds Sim.step plus the whole capture.
func test_the_timings_come_after_the_capture_and_count_it() -> void:
	var job: TickJob = _arena_job()
	var snap: MatchSnapshot = CapturingSnapshot.new()
	snap.match_serial = 1
	job.snapshot = snap
	job.run()
	var captured: int = snap.captured_usec
	var capture_length: int = snap.capture_usec
	assert_int(snap.tick).is_equal(1)
	assert_int(captured).is_greater(0)
	assert_int(snap.end_usec).is_greater_equal(captured)
	assert_int(job.end_usec).is_equal(snap.end_usec)
	assert_int(snap.job_usec).is_greater_equal(snap.step_usec + capture_length)


## The walk goes from a job on the prepared arena through script variables and Array and
## Dictionary keys and values: the World (with the native kernels as a leaf), the MatchLoop and
## its Replay, the StepProbe and a TimingProbe, the command list, the controllers (the shipped
## dummy of player 2 with its stream, ADR 0020 section 2) and both snapshots. It finds no Node and
## no Resource, before and after a run in which the dummy thinks. A probe behind the StepProbe that
## holds a Node, or a Resource in an Array or a Dictionary, is found, and so are kernels that are a
## Node.
func test_nothing_reachable_from_a_job_is_a_node_or_a_resource() -> void:
	var job: TickJob = _arena_job()
	assert_array(SimImpls.use(job.world, SimImpls.Impl.NATIVE)).is_empty()
	var step: StepProbe = job.probe as StepProbe
	var timing: TimingProbe = TimingProbe.new()
	step.target = timing
	var command: Command = Command.move(1, PackedInt32Array([1]), 30500, 20500)
	job.commands.append(command)
	var stream: DetRandom = DetRandom.create(SEED, DetRandom.STREAM_AI_BASE + 2)
	var dummy: DummyAi = DummyAi.create(DummyStart.dummy_def(), 2, stream)
	# Its turn on tick 0, so it thinks in the run below.
	dummy.think_offset = 0
	job.controllers.append(dummy)
	var visited: Dictionary = {}
	assert_array(_engine_objects(job, visited)).is_empty()
	var reached: Array[Object] = [job.world, job.world.rng, job.world.fog, job.world.flow]
	reached.append_array([job.loop, job.loop.replay, step, timing, command, dummy, stream])
	reached.append_array([job.previous, job.previous.fog, job.snapshot])
	for object: Object in reached:
		(
			assert_bool(visited.has(object.get_instance_id()))
			. override_failure_message(str(object))
			. is_true()
		)
	assert_bool(visited.has(job.world.kernels.get_instance_id())).is_false()
	job.run()
	visited.clear()
	assert_array(_engine_objects(job, visited)).is_empty()
	assert_bool(visited.has(job.snapshot.fog.get_instance_id())).is_true()
	assert_bool(visited.has(dummy.get_instance_id())).is_true()
	var holding: SimProbe = HoldingProbe.new()
	step.target = holding
	var node: Node = auto_free(Node.new())
	holding.held = node
	assert_array(_engine_objects(job, {})).is_equal(["job.probe.target.held: Node"])
	var resource: Resource = Resource.new()
	holding.held = [{&"inner": resource}]
	assert_array(_engine_objects(job, {})).is_equal(["job.probe.target.held[0][inner]: Resource"])
	holding.held = {resource: 1}
	assert_array(_engine_objects(job, {})).is_equal(["job.probe.target.held.key: Resource"])
	# A cycle ends at the visited set; without it the walk would recurse until the stack overflows.
	holding.held = holding
	assert_array(_engine_objects(job, {})).is_empty()
	holding.held = null
	job.world.kernels = node
	assert_array(_engine_objects(job, {})).is_equal(["job.world.kernels: Node"])


## The walk with an OpponentAi (built by the factory at Hard, with its AiMemory) finds no Node and
## no Resource either, before and after a run in which it thinks: the controller copies the defs
## into ints and arrays and keeps neither.
func test_the_walk_with_an_opponent_ai_finds_no_node_and_no_resource() -> void:
	var job: TickJob = _arena_job()
	var def: AiDef = load("res://data/ai/opponent_fossil.tres") as AiDef
	var level: AiDifficultyDef = load("res://data/ai/difficulty/hard.tres") as AiDifficultyDef
	var stream: DetRandom = DetRandom.create(SEED, DetRandom.STREAM_AI_BASE + 2)
	var ai: AiController = AiFactory.create(def, level, 2, stream)
	assert_bool(ai is OpponentAi).is_true()
	ai.think_offset = 0
	job.controllers.append(ai)
	var visited: Dictionary = {}
	assert_array(_engine_objects(job, visited)).is_empty()
	assert_bool(visited.has(ai.get_instance_id())).is_true()
	job.run()
	assert_array((ai as OpponentAi).slot_thinks).is_equal(PackedInt32Array([1, 0, 0]))
	visited.clear()
	assert_array(_engine_objects(job, visited)).is_empty()
	assert_bool(visited.has(ai.get_instance_id())).is_true()
	assert_bool(visited.has((ai as OpponentAi).memory.get_instance_id())).is_true()


## The walk with a TutorialAi (built by the factory from a script with a step of each kind) finds no
## Node and no Resource either, before and after a run in which it thinks: it copies the script into
## ints and arrays and keeps neither the def nor its steps.
func test_the_walk_with_a_tutorial_ai_finds_no_node_and_no_resource() -> void:
	var job: TickJob = _arena_job()
	var def: TutorialScriptDef = TutorialScriptDef.new()
	var first: TutorialStepDef = TutorialStepDef.new()
	first.id = &"first"
	first.trigger = TutorialStepDef.Trigger.TICK
	first.action = TutorialStepDef.Action.STOP
	var second: TutorialStepDef = TutorialStepDef.new()
	second.id = &"second"
	second.after_step = &"first"
	second.action = TutorialStepDef.Action.QUEUE
	second.action_type = &"rifle_squad"
	def.steps = [first, second]
	var stream: DetRandom = DetRandom.create(SEED, DetRandom.STREAM_AI_BASE + 2)
	var ai: AiController = AiFactory.create(def, null, 2, stream)
	assert_bool(ai is TutorialAi).is_true()
	ai.think_offset = 0
	job.controllers.append(ai)
	var visited: Dictionary = {}
	assert_array(_engine_objects(job, visited)).is_empty()
	assert_bool(visited.has(ai.get_instance_id())).is_true()
	job.run()
	assert_int(ai.work_max).is_greater(0)
	assert_int((ai as TutorialAi).fired_count()).is_greater(0)
	visited.clear()
	assert_array(_engine_objects(job, visited)).is_empty()
	assert_bool(visited.has(ai.get_instance_id())).is_true()


## think_usec is 0 on a tick that collects no batch (none seated, none made the tick before), and on
## the tick that collects one it is that batch's time, at least 1 (ADR 0038 section 7): a think at
## tick 15 reads on tick 16.
func test_think_usec_is_zero_without_a_batch_and_the_batchs_time_on_the_tick_that_collects(
) -> void:
	var job: TickJob = _arena_job()
	job.run()
	assert_int(job.snapshot.think_usec).is_equal(0)
	var controller: AiController = RecordingAi.new()
	controller.player_id = 2
	controller.think_period = 15
	controller.think_offset = 0
	controller.set(&"journal", [])
	job.controllers.append(controller)
	var read: Array[int] = []
	for _step: int in 31:
		var tick: int = job.world.tick
		job.previous = job.snapshot
		job.snapshot = _new_snapshot()
		job.run()
		if tick % 15 == 1 and tick > 1:
			read.append(tick)
			assert_int(job.snapshot.think_usec).is_greater_equal(1)
		else:
			assert_int(job.snapshot.think_usec).is_equal(0)
	assert_array(read).is_equal([16, 31])


## A think that takes time is counted, on the tick that collects it: a controller that waits for the
## clock to move by SlowAi.THINK_USEC makes think_usec at least that and at most the job_usec of
## the job that ran the think; the job that made it reads 0.
func test_think_usec_counts_a_think_that_takes_time() -> void:
	var job: TickJob = _arena_job()
	var slow: AiController = SlowAi.new()
	slow.player_id = 2
	job.controllers.append(slow)
	job.run()
	var made_in: int = job.snapshot.job_usec
	assert_int(job.snapshot.think_usec).is_equal(0)
	job.previous = job.snapshot
	job.snapshot = _new_snapshot()
	job.run()
	assert_int(job.snapshot.think_usec).is_between(SlowAi.THINK_USEC, made_in)


## With about 1000 controllers seated and none due (period 2 on an odd tick) nothing thinks, and
## think_usec is 0 although the driver scanned them all.
func test_think_usec_is_zero_with_many_controllers_and_none_due() -> void:
	var job: TickJob = _arena_job()
	job.run()
	assert_int(job.world.tick).is_equal(1)
	for index: int in 1000:
		var controller: AiController = RecordingAi.new()
		controller.player_id = 1 + index % 2
		controller.think_period = 2
		controller.think_offset = 0
		controller.set(&"journal", [])
		job.controllers.append(controller)
	job.previous = job.snapshot
	job.snapshot = _new_snapshot()
	job.run()
	assert_int(job.snapshot.think_usec).is_equal(0)


## run() lets the controllers think on the World before the step and applies their Commands one
## step later, after the human's (ADR 0038 section 1): a recording controller of player 2 that
## thinks on every tick sees the view of tick 0 with an empty list of its own, and its STOP is
## stamped tick 1, after the human's command of tick 1 and recorded in the replay in that order. A
## batch made at the last think is still collected after the controllers are gone, and then nothing
## is added.
func test_run_lets_the_controllers_think_before_the_step_after_the_listed_commands() -> void:
	var job: TickJob = _arena_job()
	var journal: Array = []
	var controller: AiController = RecordingAi.new()
	controller.player_id = 2
	controller.set(&"journal", journal)
	job.controllers.append(controller)
	var command: Command = Command.move(1, PackedInt32Array([1]), 30500, 20500)
	job.commands.append(command)
	job.run()
	assert_int(journal.size()).is_equal(1)
	# The view's player and tick, and the size of the list the think appended to.
	assert_array([journal[0][1], journal[0][2], journal[0][4]]).is_equal([2, 0, 0])
	assert_bool(job.commands.is_empty()).is_true()
	# The arena's two scenario orders come first (sequences 0 and 1), then the human's: no STOP yet.
	assert_array(_records(job.loop.replay).slice(2)).is_equal([[0, 1, 2, Command.Type.MOVE]])
	job.previous = job.snapshot
	job.snapshot = _new_snapshot()
	job.commands.append(Command.move(1, PackedInt32Array([1]), 30500, 20500))
	job.run()
	assert_array(_records(job.loop.replay).slice(3)).is_equal(
		[[1, 1, 3, Command.Type.MOVE], [1, 2, 4, Command.Type.STOP]]
	)
	assert_int(journal.size()).is_equal(2)
	job.controllers.clear()
	job.previous = job.snapshot
	job.snapshot = _new_snapshot()
	job.run()
	assert_array(_records(job.loop.replay).slice(5)).is_equal([[2, 2, 5, Command.Type.STOP]])
	job.previous = job.snapshot
	job.snapshot = _new_snapshot()
	job.run()
	assert_array([journal.size(), job.loop.next_sequence]).is_equal([2, 6])


func test_the_worker_files_use_none_of_the_banned_names() -> void:
	var patterns: Array[RegEx] = _compile_all(BANNED)
	var strings: RegEx = RegEx.create_from_string(STRING_LITERAL)
	var violations: Array[String] = []
	for path: String in WORKER_FILES:
		var source: String = FileAccess.get_file_as_string(path)
		assert_str(source).override_failure_message(path).contains("func ")
		var lines: PackedStringArray = source.split("\n")
		for index: int in lines.size():
			if _banned_in(lines[index], patterns, strings) >= 0:
				violations.append("%s:%d: %s" % [path, index + 1, lines[index]])
	assert_array(violations).is_empty()


## Each banned name flags its own fixture line, and its legal line (the name inside another word,
## in a string or in a comment, or a near miss) passes every pattern.
func test_the_scan_flags_each_banned_name_and_passes_its_legal_line() -> void:
	var patterns: Array[RegEx] = _compile_all(BANNED)
	var strings: RegEx = RegEx.create_from_string(STRING_LITERAL)
	assert_array([FLAGGED.size(), LEGAL.size()]).is_equal([BANNED.size(), BANNED.size()])
	for index: int in BANNED.size():
		(
			assert_int(_banned_in(FLAGGED[index], patterns, strings))
			. override_failure_message(FLAGGED[index])
			. is_equal(index)
		)
		(
			assert_int(_banned_in(LEGAL[index], patterns, strings))
			. override_failure_message(LEGAL[index])
			. is_equal(-1)
		)


## A job on the arena with seed 42 at tick 0, as the runner hands it over: the World, the loop,
## a StepProbe without a target, an empty command list, the tick-0 snapshot as `previous` and a
## new snapshot of the same match.
func _arena_job() -> TickJob:
	var scenario: ScenarioDef = load(ARENA_PATH) as ScenarioDef
	var job: TickJob = TickJob.new()
	job.world = World.from_scenario(scenario, DetRandom.create(SEED, DetRandom.STREAM_SIM))
	job.loop = MatchLoop.create(scenario, ARENA_PATH, SEED, job.world)
	job.probe = StepProbe.new()
	job.previous = _new_snapshot()
	job.previous.capture(job.world, null)
	job.snapshot = _new_snapshot()
	return job


## The replay's log as [tick, player_id, sequence, type] per command, in log order.
func _records(replay: Replay) -> Array:
	var records: Array = []
	var at: int = 0
	while at < replay.commands.size():
		var command: Command = Command.new()
		at = Command.decode(replay.commands, at, command)
		assert_int(at).is_greater(0)
		if at <= 0:
			break
		records.append([command.tick, command.player_id, command.sequence, command.type])
	return records


func _new_snapshot() -> MatchSnapshot:
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.match_serial = 1
	return snapshot


## "int", "bool", a class name, or "Array[Class]" for a typed Array; anything else by type id.
func _type_name(property: Dictionary) -> String:
	match int(property["type"]):
		TYPE_INT:
			return "int"
		TYPE_BOOL:
			return "bool"
		TYPE_OBJECT:
			return String(property["class_name"])
		TYPE_ARRAY:
			if int(property["hint"]) == PROPERTY_HINT_ARRAY_TYPE:
				return "Array[%s]" % property["hint_string"]
	return "type %d" % int(property["type"])


## Every Node or Resource reachable from `root` through script variables and Array and Dictionary
## keys and values, as "path: class". `visited` gets each object walked (instance id to path), so
## a cycle ends there. A World's NON_STATE_MEMBERS (the kernels, a RefCounted) are leaves: checked,
## never walked.
func _engine_objects(root: Object, visited: Dictionary) -> Array[String]:
	var found: Array[String] = []
	_walk(root, "job", visited, found)
	return found


func _walk(value: Variant, path: String, visited: Dictionary, found: Array[String]) -> void:
	match typeof(value):
		TYPE_ARRAY:
			var items: Array = value
			for index: int in items.size():
				_walk(items[index], "%s[%d]" % [path, index], visited, found)
		TYPE_DICTIONARY:
			var entries: Dictionary = value
			for key: Variant in entries:
				_walk(key, path + ".key", visited, found)
				_walk(entries[key], "%s[%s]" % [path, str(key)], visited, found)
		TYPE_OBJECT:
			var object: Object = value
			if object == null or _found(object, path, found):
				return
			if visited.has(object.get_instance_id()):
				return
			visited[object.get_instance_id()] = path
			var leaves: Array[StringName] = []
			if object is World:
				leaves = World.NON_STATE_MEMBERS
			for property: Dictionary in object.get_property_list():
				if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
					continue
				var name: StringName = property["name"]
				var child: Variant = object.get(name)
				var child_path: String = "%s.%s" % [path, name]
				if not leaves.has(name):
					_walk(child, child_path, visited, found)
				elif child is Object:
					_found(child, child_path, found)


## Adds `object` to `found` when it is a Node or a Resource, and says whether it did.
func _found(object: Object, path: String, found: Array[String]) -> bool:
	if object is Node or object is Resource:
		found.append("%s: %s" % [path, object.get_class()])
		return true
	return false


func _compile_all(sources: Array[String]) -> Array[RegEx]:
	var compiled: Array[RegEx] = []
	for source: String in sources:
		var regex: RegEx = RegEx.create_from_string(source)
		assert_bool(regex.is_valid()).override_failure_message(source).is_true()
		compiled.append(regex)
	return compiled


## The index of the first pattern that matches the code of `line` (string literals and the comment
## stripped), or -1.
func _banned_in(line: String, patterns: Array[RegEx], strings: RegEx) -> int:
	var code: String = strings.sub(line, '""', true)
	var comment: int = code.find("#")
	if comment >= 0:
		code = code.substr(0, comment)
	for index: int in patterns.size():
		if patterns[index].search(code) != null:
			return index
	return -1
