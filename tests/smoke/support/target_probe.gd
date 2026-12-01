extends AiController
## A controller for tests/smoke/test_smoke_expired.gd (SEAT2-4, ADR 0065 section 12): on the think
## whose view is of `view_tick` it sends one ATTACK of `unit_id` on `target_id`, and nothing on any
## other think. `sent` counts what it sent. Not a test suite.

var view_tick: int = -1
var unit_id: int = -1
var target_id: int = -1
var sent: int = 0


func think(view: PlayerView, out: Array[Command]) -> void:
	if view.tick == view_tick:
		out.append(Command.attack(player_id, PackedInt32Array([unit_id]), target_id))
		sent += 1
