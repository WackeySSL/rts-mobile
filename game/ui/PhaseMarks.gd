class_name PhaseMarks
extends RefCounted
## Sub-phase time stamps of the view layers (row 211 PR B, report-only, the perf arena only): the
## unit layer's `_process` split into its steps and the health bars' plan and draw. A layer writes
## `Time.get_ticks_usec()` into `stamps[slot]` only while `on` (one bool check; a layer that has
## no marks in use holds its own, always off); nothing is added up in the frame. The differences
## are taken after the draw by `collect`, with `ProcessProbe`'s frame record (it forwards the
## calls), so the aggregation is outside the work window.

## The boundaries a layer stamps, in order of a frame: the unit layer's 0 to 8 (steps: sync, hits,
## begin, update, catch_up, kick, damage, cargo) and the health bars' plan 9 and 10, draw 11 and 12.
const UNIT_SYNC: int = 0
const UNIT_HITS: int = 1
const UNIT_BEGIN: int = 2
const UNIT_LOOP: int = 3
const UNIT_UPDATED: int = 4
const UNIT_CATCH_UP: int = 5
const UNIT_KICK: int = 6
const UNIT_DAMAGE: int = 7
const UNIT_END: int = 8
const BAR_PLAN: int = 9
const BAR_PLANNED: int = 10
const BAR_DRAW: int = 11
const BAR_DRAWN: int = 12
const SLOTS: int = 13
## The phases: a name, the boundary it starts at and the one it ends at.
const PHASES: Array[Array] = [
	["UnitLayer.sync", UNIT_SYNC, UNIT_HITS],
	["UnitLayer.hits", UNIT_HITS, UNIT_BEGIN],
	["UnitLayer.begin", UNIT_BEGIN, UNIT_LOOP],
	["UnitLayer.update", UNIT_LOOP, UNIT_UPDATED],
	["UnitLayer.catch_up", UNIT_UPDATED, UNIT_CATCH_UP],
	["UnitLayer.kick", UNIT_CATCH_UP, UNIT_KICK],
	["UnitLayer.damage", UNIT_KICK, UNIT_DAMAGE],
	["UnitLayer.cargo", UNIT_DAMAGE, UNIT_END],
	["HealthBarLayer.plan", BAR_PLAN, BAR_PLANNED],
	["HealthBarLayer.draw", BAR_DRAW, BAR_DRAWN],
]

var on: bool = false  ## Set by the card at the top of a recorded frame, cleared when it is filed.
var stamps: PackedInt64Array = PackedInt64Array()
var tick_ms: Array[PackedFloat64Array] = []  ## Per phase, the heavy frames that published a tick.
var other_ms: Array[PackedFloat64Array] = []  ## Per phase, the heavy frames that did not.


func _init() -> void:
	stamps.resize(SLOTS)
	stamps.fill(-1)
	for _phase: int in PHASES.size():
		tick_ms.append(PackedFloat64Array())
		other_ms.append(PackedFloat64Array())


## Stamps boundary `slot` now, while on. The layers call this, so no clock is read in their files.
func mark(slot: int) -> void:
	if on:
		stamps[slot] = Time.get_ticks_usec()


## The top of a frame: the stamps cleared, then on.
func begin_frame() -> void:
	stamps.fill(-1)
	on = true


func stop() -> void:
	on = false


## A recorded frame: each phase's time (0 when a boundary was not reached) under the frame's kind.
func collect(published: bool) -> void:
	on = false
	for phase: int in PHASES.size():
		var from: int = stamps[PHASES[phase][1]]
		var spent: int = stamps[PHASES[phase][2]] - from
		var ms: float = spent / 1000.0 if from >= 0 and spent > 0 else 0.0
		(tick_ms if published else other_ms)[phase].append(ms)


func reset() -> void:
	on = false
	stamps.fill(-1)
	for phase: int in PHASES.size():
		tick_ms[phase].clear()
		other_ms[phase].clear()
