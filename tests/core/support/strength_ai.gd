extends OpponentAi
## An OpponentAi for tests/core (plan row ADAPT2): each think appends [view tick, the strength it
## was handed (or null)] to `journal` and sends nothing. Not a test suite.

var journal: Array = []


## With its cap on (`AiAdapt.army_percent` above 0), so the driver reads the strength for it.
func _init() -> void:
	adapt = AiAdapt.new()
	adapt.army_percent = 100


func think(view: PlayerView, _out: Array[Command]) -> void:
	journal.append([view.tick, strength])
