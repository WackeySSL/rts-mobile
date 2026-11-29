class_name MapBudget
extends RefCounted
## The deterministic cost counter of the map generator (ADR 0055 section 12): every pass over the
## grid charges the cells it visits, and a pass that would pass the limit does not run. The count
## is a pure function of the spec, so tests pin it per size; wall time is CI's `mapgen_ms`.

var visits: int = 0
var limit: int = 0
var exceeded: bool = false


static func make(limit_in: int) -> MapBudget:
	var budget: MapBudget = MapBudget.new()
	budget.limit = limit_in
	return budget


## Adds `cells` visits. False (and `exceeded` stays set) when that passes the limit; the caller
## then skips its pass.
func charge(cells: int) -> bool:
	if exceeded or visits + cells > limit:
		exceeded = true
		return false
	visits += cells
	return true
