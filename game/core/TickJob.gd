class_name TickJob
extends RefCounted
## One tick of a match (ADR 0012 sections 1 to 3, plan P38j): MatchLoop.step on the World, the
## capture into the new MatchSnapshot, then the timings. MatchRunner runs it inline in SYNC mode,
## and on its worker thread through serve() in WORKER mode (plan P38w). The runner hands it its
## current world, loop and StepProbe before every run or post, so a swap takes effect on the next
## tick.
##
## Before the step it runs the lagged AI tick (AiDriver.lagged_tick, ADR 0038 section 1, ADR 0065,
## accepted): a think slot's Commands, held until the first tick after its last think, follow the
## human's in the list and are stamped and recorded alike (a lone seat's the tick after its view),
## and the players due now think on the views of their slot's first tick.
##
## It touches only those objects, the controllers and the PlayerViews they get, the command list and
## the two snapshots, and none of them is a Node or a Resource (tests/core/test_tick_job.gd walks
## them). It reads the clock and nothing else of the engine: no tree, no autoload, no signal, no
## deferred call.

var world: World
var loop: MatchLoop
## The runner's StepProbe, whose target is the runner's probe (a HUD's TimingProbe, or null).
## run() reads step_usec only from a StepProbe and phase_usec only from its TimingProbe target, so
## a direct driver (a perf test) passes a StepProbe whose target is the TimingProbe.
var probe: SimProbe
## This tick's commands in submission order. MatchLoop stamps them in place and only reads the
## list, so run() empties it after the step: a command passed again would be applied again.
var commands: Array[Command] = []
## The match's computer players (ADR 0020 sections 2 and 3), set by the runner at start(): run()
## hands them to AiDriver.lagged_tick before the step. A controller keeps only ints, arrays and its
## DetRandom stream, so the walk stays free of Nodes and Resources.
var controllers: Array[AiController] = []
## The AI Commands made at the previous tick, waiting for this one (ADR 0038 section 1). It lives
## as long as the match: the runner clears it at start().
var batch: AiBatch = AiBatch.new()
## The new snapshot this job fills. The runner sets its match_serial before the run, because
## capture() compares it with the one of `previous`, the published snapshot (or null).
var snapshot: MatchSnapshot
var previous: MatchSnapshot
## The snapshot the runner replaced at its last publish (row 211): the runner puts its last
## reference here and run() lets go of it first thing, so on the worker the hundreds of arrays the
## snapshot owns are freed there and not in the main thread's publish frame.
var discard: MatchSnapshot
## Time.get_ticks_usec() when the runner handed the job over, and when run() ended.
var post_usec: int = 0
var end_usec: int = 0
## The worker's hand-off (ADR 0012 section 1), set by the runner before it starts the thread: one
## `work` token per job posted, one `done` token per job run, and `quit`, read after a `work`
## token, ends serve(). The two semaphores are the only synchronisation between the threads.
var work: Semaphore
var done: Semaphore
var quit: bool = false
## The AI thread's hand-off (ADR 0038 section 2), set by the runner only while that thread runs
## (null in SYNC, and when its start failed: the thinks then run inline in run()). `ai_work` is
## posted once per batch handed over, `ai_done` once per batch thought, `ai_quit` ends serve_ai().
var ai_work: Semaphore
var ai_done: Semaphore
var ai_quit: bool = false
## The microseconds step 1 of the last run() blocked on a batch in flight (ADR 0038 section 7).
var ai_wait_usec: int = 0


## The worker thread's loop: wait for `work`, return once `quit` is set, run one job, post `done`.
## The fields run() reads are set before each `work` post and read back after the `done` token.
func serve() -> void:
	while true:
		work.wait()
		if quit:
			return
		run()
		done.post()


## The AI thread's loop: wait for `ai_work`, return once `ai_quit` is set, think the batch the job
## handed over, post `ai_done`. It touches only the batch (the controllers, their views and the
## Command list), never the World, the loop or a snapshot (ADR 0038 section 2).
func serve_ai() -> void:
	while true:
		ai_work.wait()
		if ai_quit:
			return
		var started: int = Time.get_ticks_usec()
		AiDriver.think_turns(batch)
		batch.usec = (
			batch.views_usec + batch.carried_usec + maxi(Time.get_ticks_usec() - started, 1)
		)
		ai_done.post()


## The job's step 1 wait (ADR 0038 sections 1 and 3): takes the `ai_done` token of the batch in
## flight, however long it takes, and marks it done. Returns the microseconds it blocked: 0 when the
## token was ready or no batch was in flight.
func wait_ai_done() -> int:
	if not batch.awaiting:
		return 0
	var waited: int = 0
	if not ai_done.try_wait():
		var from_usec: int = Time.get_ticks_usec()
		ai_done.wait()
		waited = maxi(Time.get_ticks_usec() - from_usec, 1)
	batch.awaiting = false
	return waited


## One tick: the controllers' thinks (their Commands appended after the ones the list holds), the
## step, the hash of the last checkpoint, the capture, then the timings: Sim.step from the
## StepProbe, the TimingProbe's phases (a copy; empty without one) and the whole job, with the
## thinks. `think_usec` is the time the batch collected this tick took to think (at least 1), 0 on
## a tick that collects no batch (ADR 0038 section 7).
func run() -> void:
	var freed_from: int = Time.get_ticks_usec()
	var freed: bool = discard != null
	discard = null
	var started: int = Time.get_ticks_usec()
	ai_wait_usec = 0
	if ai_work != null:
		_threaded_ai()
	else:
		var thought: int = AiDriver.lagged_tick(world, controllers, commands, batch)
		if thought > 0:
			# Views built ahead for later ticks are charged to the think they feed (ADR 0065 s6).
			batch.usec = (
				maxi(Time.get_ticks_usec() - started - batch.ahead_usec, 1) + batch.carried_usec
			)
	loop.step(world, commands, probe)
	commands.clear()
	var out: MatchSnapshot = snapshot
	out.last_hash = loop.last_hash
	out.think_usec = batch.collected_usec
	out.ai_wait_usec = ai_wait_usec
	# Outside job_usec (the clock above starts after the free), inside the post-to-done latency.
	out.discard_usec = started - freed_from if freed else -1
	out.capture(world, previous)
	var step_probe: StepProbe = probe as StepProbe
	if step_probe != null:
		out.step_usec = step_probe.step_usec
		var timing: TimingProbe = step_probe.target as TimingProbe
		if timing != null:
			out.phase_usec = timing.phase_usec.duplicate()
			out.part_usec = timing.part_usec.duplicate()
	out.post_usec = post_usec
	end_usec = Time.get_ticks_usec()
	out.end_usec = end_usec
	out.job_usec = end_usec - started


## Steps 1 to 3 of ADR 0038 section 1 with the AI thread: waits for the batch in flight (the time
## it blocked is `ai_wait_usec`), collects it, builds this tick's views and hands them over.
func _threaded_ai() -> void:
	ai_wait_usec = wait_ai_done()
	AiDriver.collect_slot(world, controllers, commands, batch)
	if AiDriver.build_views(world, controllers, batch) > 0:
		batch.pending = true
		batch.awaiting = true
		ai_work.post()
