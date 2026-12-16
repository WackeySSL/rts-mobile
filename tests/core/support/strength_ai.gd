extends OpponentAi
## An OpponentAi for tests/core (plan row ADAPT2): each think appends [view tick, the strength it
## was handed (or null)] to `journal` and sends nothing. Not a test suite.

var journal: Array = []


func think(view: PlayerView, _out: Array[Command]) -> void:
	journal.append([view.tick, strength])
