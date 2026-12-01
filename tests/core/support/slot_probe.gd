extends AiController
## A controller for tests/core/test_seat_slot.gd (ADR 0065): each think logs `[player, view.tick,
## view.lag_ticks]` into `journal` and sends one MOVE of its player for no unit, tagged with the
## tick of its view (`target_x`) so a case can read the view from the Command log. Not a test suite.

var journal: Array = []


func think(view: PlayerView, out: Array[Command]) -> void:
	journal.append([player_id, view.tick, view.lag_ticks])
	out.append(Command.move(player_id, PackedInt32Array(), view.tick, 0))
