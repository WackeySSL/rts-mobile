class_name DemoPlayer
extends RefCounted
## Plays a demo's commands on a runner (plan row V1): each order is built from the published world
## of the tick before its own and submitted to CommandQueue, so the runner's next tick takes it, in
## still mode (run_ticks), in movie mode (the runner's own clock) and in the headless golden test
## alike. An order whose units or building are gone is skipped and counted.

var demo: DemoScript
var runner: MatchRunner
## Orders submitted and orders skipped (nothing of the player's matched).
var sent: int = 0
var skipped: int = 0

var _next: int = 0


## Binds to `on_runner`, which has started its match (tick 0 published), and submits the orders of
## tick 1 at once (start() emits no `ticked` for tick 0).
func attach(script: DemoScript, on_runner: MatchRunner) -> void:
	demo = script
	runner = on_runner
	runner.ticked.connect(_on_ticked)
	_submit_due(runner.world.tick)


## Plays the script headless to its end tick and returns the runner's last hash (the golden test).
func play_to_end() -> int:
	while runner.world.tick < demo.end_tick and runner.snapshot.match_end_tick == 0:
		runner.run_ticks(mini(60, demo.end_tick - runner.world.tick))
	return runner.last_hash


func _on_ticked(tick: int) -> void:
	_submit_due(tick)


## Submits every order of tick `published` + 1.
func _submit_due(published: int) -> void:
	while _next < demo.commands.size():
		var order: DemoCommand = demo.commands[_next] as DemoCommand
		if order.tick > published + 1:
			break
		_next += 1
		if order.tick < published + 1:
			skipped += 1  # Its tick has passed (attached late): never played out of order.
			continue
		var command: Command = order.build(runner.world)
		if command == null:
			skipped += 1
			continue
		CommandQueue.submit(command)
		sent += 1
