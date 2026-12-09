class_name FlowCache
extends RefCounted
## The flow fields of a match (ADR 0008 section 3): FlowField slots keyed by (goal cell, move
## class, map version) and shared by every unit with that key. References are derived: recount()
## counts the slots a `field` column points at, so nothing releases a slot; acquire() adds a
## provisional reference that the next recount() overwrites. Derived state, never hashed (ADR
## 0007 section 8). configure() allocates every slot's arrays; nothing allocates after it, and
## all state advance() changes is Packed arrays, ints and FlowField members (ADR 0013 section 2).
## run() is the FLOW phase's entry: it hands the phase to the native kernel when the World's mask
## has its bit. recount() and advance() have the same C++ twin as FlowField (core/flow.cpp), and so
## has acquire(), which the INTEGRATE kernel calls for the ATTACK re-key and a unit's own field (the
## GDScript callers in Movement.run keep calling this one): a change to it edits both twins.

## WAITING: the key is set and integration starts at the slot's turn in advance(), the only call
## that has the costs. ACTIVE: begun, done once its field has no pending cells.
enum Status { FREE = 0, WAITING = 1, ACTIVE = 2 }

## Every Packed array of the cache, one entry per slot.
const STATE_ARRAYS: Array[StringName] = [
	&"key_goal",
	&"key_class",
	&"key_version",
	&"last_used",
	&"ref_count",
	&"requested",
	&"status",
	&"again"
]
## Nothing here is in the state hash; UNHASHED names every int and Packed array member once (ADR
## 0007 section 8); a literal that repeats STATE_ARRAYS, because `+` on typed constants gives an
## untyped Array. `fields` and the Status enum need no list; the walk reaches the slots through
## `fields` and each FlowField lists its own members.
const HASHED: Array[StringName] = []
const UNHASHED: Array[StringName] = [
	&"key_goal",
	&"key_class",
	&"key_version",
	&"last_used",
	&"ref_count",
	&"requested",
	&"status",
	&"again",
	&"cols",
	&"rows",
	&"classes",
	&"requests"
]
var cols: int = 0
var rows: int = 0
## A key's move class is 0..classes - 1.
var classes: int = 0
## Requests so far: a new key and a re-integration each take the next number.
var requests: int = 0
## The key of a slot that is not FREE.
var key_goal: PackedInt32Array = PackedInt32Array()
var key_class: PackedInt32Array = PackedInt32Array()
var key_version: PackedInt32Array = PackedInt32Array()
## The tick of the slot's last acquire().
var last_used: PackedInt32Array = PackedInt32Array()
## Rows pointing at the slot at the last recount(), plus one per acquire() of the slot since.
var ref_count: PackedInt32Array = PackedInt32Array()
## The number of the slot's request. Only a record of the order of the requests: advance() serves
## every working slot alike (row 99).
var requested: PackedInt32Array = PackedInt32Array()
var status: PackedInt32Array = PackedInt32Array()
## 1 while the slot's integration in progress began under a map older than its key's version: when
## it completes the slot is requested again (invalidate() sets it, _request() clears it).
var again: PackedInt32Array = PackedInt32Array()
var fields: Array[FlowField] = []

## Creates `slots` fields for a cols x rows map and `classes` move classes, all FREE. The only
## place that allocates. The parameters keep the contract's names, so they shadow the members.
@warning_ignore("shadowed_variable")
func configure(cols: int, rows: int, classes: int, slots: int) -> void:
	self.cols = maxi(cols, 0)
	self.rows = maxi(rows, 0)
	self.classes = maxi(classes, 0)
	requests = 0
	fields.clear()
	for i: int in maxi(slots, 0):
		var created: FlowField = FlowField.new()
		created.reserve(self.cols, self.rows)
		fields.append(created)
	for array_name: StringName in STATE_ARRAYS:
		var zeros: PackedInt32Array = PackedInt32Array()  # alloc-ok
		zeros.resize(fields.size())
		set(array_name, zeros)


## The slot of the key: the one holding it (its last use becomes `tick`), else a free slot, else
## the least recently used slot with no references, ties to the lower slot. -1 when the goal is
## no cell of the map or the class is none of `classes`, or when every slot is referenced. A new
## key serves nothing (cost UNREACHED, `complete` false, also for the same key on another map
## version) until advance() has integrated it. The slot returned counts as referenced until the
## next recount(), because the unit stores it in the column only after this call: no new key in
## the same gap takes it. Call invalidate() with a new map version before the first acquire()
## under it, or two slots can end up holding the same key.
func acquire(goal_cell: int, move_class: int, map_version: int, tick: int) -> int:
	if goal_cell < 0 or goal_cell >= cols * rows or move_class < 0 or move_class >= classes:
		return -1
	var free: int = -1
	var oldest: int = -1
	for slot: int in status.size():
		if status[slot] == Status.FREE:
			if free == -1:
				free = slot
		elif (
			key_goal[slot] == goal_cell
			and key_class[slot] == move_class
			and key_version[slot] == map_version
		):
			last_used[slot] = tick
			ref_count[slot] += 1
			return slot
		elif ref_count[slot] == 0 and (oldest == -1 or last_used[slot] < last_used[oldest]):
			oldest = slot
	var pick: int = free if free != -1 else oldest
	if pick == -1:
		return -1
	key_goal[pick] = goal_cell
	key_class[pick] = move_class
	key_version[pick] = map_version
	last_used[pick] = tick
	ref_count[pick] += 1
	_request(pick)
	fields[pick].complete = false
	fields[pick].cost.fill(FlowField.UNREACHED)
	return pick


## Recounts every slot's references from the first `count` entries of the World's `field`
## column; -1 and a number that is no slot count for nobody.
func recount(field_column: PackedInt32Array, count: int) -> void:
	var counts: PackedInt32Array = ref_count
	counts.fill(0)
	var slots: int = counts.size()
	for row: int in mini(count, field_column.size()):
		var slot: int = field_column[row]
		if slot >= 0 and slot < slots:
			counts[slot] += 1


## The references counted at the last recount() and the acquire() calls since; 0 for a number
## that is no slot.
func refs(slot: int) -> int:
	return ref_count[slot] if slot >= 0 and slot < ref_count.size() else 0


## The field of a slot, null for a number that is no slot.
func field(slot: int) -> FlowField:
	return fields[slot] if slot >= 0 and slot < fields.size() else null


## The FLOW phase (ADR 0013 section 3): recounts the references from the World's `field` column,
## then settles at most `budget` cells and adds them to `stats[FLOW_CELLS]`. `Sim.step` passes
## `flow_cells_per_tick`, and 0 on the ticks `MatchLoop` hashes. The kernel does the same when its
## bit is set. No invalidate(): World.set_terrain() made it with the change.
static func run(world: World, budget: int) -> void:
	if ((world.native_phases >> SimProbe.Phase.FLOW) & 1) == 1:
		world.kernels.flow(world, budget)
		return
	world.flow.recount(world.field, world.unit_count())
	world.stats[World.Stat.FLOW_CELLS] += world.flow.advance(world.move_cost, budget, world)


## Settles at most `budget_cells` cells and returns how many it settled. Every working slot
## (WAITING, or ACTIVE with cells left) gets an equal share of what is left in each round, and
## rounds repeat until the budget is spent; the cells that do not divide go one each to the lowest
## slots. The order of the requests decides nothing, so two seats that request a field in the same
## tick get it in the same tick (row 99). A field that completes at once (a key `costs` cannot
## integrate) settles nothing and the round goes on. `costs` is the World's `move_cost`. With
## `world` (run() passes it), a field that completes swaps in costs its units have not measured
## their progress on: every row on that slot starts the field yield's record again (P697f-3, ADR
## 0008 section 2's note), as on a new field.
@warning_ignore("integer_division")
func advance(costs: PackedByteArray, budget_cells: int, world: World = null) -> int:
	var settled: int = 0
	while settled < budget_cells:
		var working: int = 0
		for slot: int in status.size():
			if _has_work(slot):
				working += 1
		if working == 0:
			break
		# Every working slot gets an equal share of what is left; a slot's place in the order
		# decides nothing but who gets the remainder (row 99).
		var share: int = maxi((budget_cells - settled) / working, 1)
		var round_settled: int = 0
		var began: bool = false
		for slot: int in status.size():
			if round_settled >= budget_cells - settled:
				break
			if not _has_work(slot):
				continue
			if status[slot] == Status.WAITING:
				fields[slot].begin(key_goal[slot], key_class[slot], costs, cols, rows)
				status[slot] = Status.ACTIVE
				began = true
			round_settled += fields[slot].advance(
				mini(share, budget_cells - settled - round_settled)
			)
			if fields[slot].pending == 0 and world != null:
				_restart_yield(world, slot)
			if fields[slot].pending == 0 and again[slot] != 0:
				_request(slot)
		settled += round_settled
		if round_settled == 0 and not began:
			break
	return settled


func _has_work(slot: int) -> bool:
	if status[slot] == Status.WAITING:
		return true
	return status[slot] == Status.ACTIVE and fields[slot].pending > 0


## The field yield's record of every row on `slot` starts again (`Movement.reset_nav`'s values):
## the costs it was measured against are gone. Event cadence: once per completed field.
static func _restart_yield(world: World, slot: int) -> void:
	var slot_of: PackedInt32Array = world.field
	var field_best: PackedInt32Array = world.field_best
	var field_near: PackedInt32Array = world.field_near
	var field_stall: PackedInt32Array = world.field_stall
	for row: int in world.unit_count():
		if slot_of[row] == slot:
			field_best[row] = FlowField.UNREACHED
			field_near[row] = FlowField.UNREACHED
			field_stall[row] = 0


## The map is now `map_version`: a referenced slot of another version re-integrates under the new
## one (its field serves the old costs until the swap); one nobody references is dropped, which
## spares a slot acquire() handed out since the last recount(). A waiting slot keeps its request
## number (begin() reads the newest costs), a finished one is requested again, and one integrating
## is not restarted, which a stream of changes would repeat for ever: it finishes under the costs
## it began with and advance() requests it again (`again`). Call it as soon as the version
## changes, before any acquire() under the new one (see acquire()).
func invalidate(map_version: int) -> void:
	for slot: int in status.size():
		if status[slot] == Status.FREE or key_version[slot] == map_version:
			continue
		if ref_count[slot] == 0:
			status[slot] = Status.FREE
			again[slot] = 0
			continue
		key_version[slot] = map_version
		if status[slot] == Status.ACTIVE:
			if fields[slot].pending > 0:
				again[slot] = 1
			else:
				_request(slot)


## Gives the slot the next request number and its integration a (re)start; clears `again`.
func _request(slot: int) -> void:
	requests += 1
	requested[slot] = requests
	status[slot] = Status.WAITING
	again[slot] = 0
