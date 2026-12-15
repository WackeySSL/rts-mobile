extends SimProbe
## Logs every call of Sim.step's probe: phases as "m<id>", parts as "p<id>", spans as "s" and
## "e<id>". It reads the world's line-check count at the TARGETING and INTENTS marks (a test may;
## the real probes never see the World), so the checks Movement made are told from Targeting's.
## Not a test suite; test_sim_probe_parts.gd preloads it. It is a file of its own, not an inner
## class, because an inner class with a script base would name itself at run time.

var calls: Array[String] = []
var world: World
var movement_checks: int = 0
var _at_targeting: int = 0


func mark(phase: int) -> void:
	calls.append("m%d" % phase)
	if phase == SimProbe.Phase.TARGETING:
		_at_targeting = world.stats[World.Stat.LINE_CHECKS]
	elif phase == SimProbe.Phase.INTENTS:
		movement_checks = world.stats[World.Stat.LINE_CHECKS] - _at_targeting


func part(id: int) -> void:
	calls.append("p%d" % id)


func span_begin() -> void:
	calls.append("s")


func span_end(id: int) -> void:
	calls.append("e%d" % id)
