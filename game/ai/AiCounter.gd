class_name AiCounter
extends RefCounted
## The counter after a won defence (review row AI3, off by default): while a threat stands at the
## base, the seen enemy value near it is followed and its peak kept; once that value falls under
## `counter_loss_percent` of the peak (the enemy wave retreats or collapses, or the threat is over)
## with the peak at least `counter_min_value`, `AiMemory.counter_due` is set: the next launch goes
## at once with the home squad, without waiting for the wave tick or the strength
## (`AiArmy._launch`). It fires once per peak. Pure reads of the view; it sends nothing.


## One ARMY think, before the threat's own handling. `near` is the seen enemy value near the threat
## (0: no threat); `level` is (percent of the peak, least peak). True when a counter is now due.
static func run(memory: AiMemory, threat: bool, near: int, level: Vector2i) -> bool:
	if threat and memory.threat_first_tick == AiMemory.NONE:
		memory.counter_due = false
		memory.counter_peak = 0
	memory.counter_peak = maxi(memory.counter_peak, near)
	var peak: int = memory.counter_peak
	if peak <= 0 or peak < level.y or near * 100 >= peak * level.x:
		if not threat:
			memory.counter_peak = 0
		return false
	memory.counter_peak = 0
	memory.counter_due = true
	memory.counters += 1
	return true
