extends "res://tests/smoke/smoke_count.gd"
## A SmokeCount for tests/smoke/test_smoke_expired.gd (SEAT2-4): after the step that leaves the
## World at `kill_at`, it removes the unit `victim` (hp 0, then `remove_dead`), as if it had died in
## that step. Not a test suite.

var kill_at: int = -1
var victim: int = -1


func after_step(world: World) -> void:
	if world.tick == kill_at:
		var row: int = world.index_of(victim)
		if row >= 0:
			world.hp[row] = 0
			world.remove_dead()
	super(world)
