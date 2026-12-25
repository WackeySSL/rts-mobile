class_name Crush
extends RefCounted
## Tread contact (ADR 0070; row CRUSH1). Integers only, GDScript only: FIRE has no kernel, so there
## is no C++ twin (ADR 0013 section 1).
##
## `run`, in FIRE after `Mines.run`, on the positions INTEGRATE left. A crusher is a row whose type
## has `type_crush_damage` above 0, that is on the GROUND layer, complete (`build_left` 0), alive,
## and whose steering step of this tick (`intent_x/y`, still held in FIRE) is at least
## `crush_min_step_milli` (squared compare in int64), so a vehicle that is only pushed never
## crushes. A type that harvests crushes only on a MOVE of its owner (row 255, ADR 0070's note):
## order MOVE with `harvest_mode` IDLE, which `Harvest.release` sets on the owner's orders. Its own
## trips have order MOVE too, in SEEK and RETURN, and hurt nobody; nor does a new one that drives
## out of its factory (SEEK). Crushers run in ascending row order. Each one walks the 3x3 block of
## `sep_grid` round its cell, as `Separation.run` does: a row of another layer is skipped and not
## counted, every other row looked at counts toward `crush_scan` (the walk stops at the cap) and
## adds to `stats[CRUSH_CHECKS]`. A hit is a living, crushable GROUND row of another player of 1 or
## more whose distance is below the radii sum (`d2 < (r_c + r_v)^2`, int64). It loses
## `crush_damage` hp, flat: no armour and no upgrades, so hits add up and the order of crushers
## does not matter.
## A hit that takes a victim from above 0 hp to 0 or below writes one CRUSHED record
## `[13, victim id, x, y, type, owner, crusher id, crusher owner]` (the first six ints as
## `WorldRows.write_unit_event`); later crushers skip that victim, so there is one per victim. A row
## already at 0 hp or below (shot this tick) is not hit. REMOVE writes the DIED after it.
##
## Dormant (no crusher type, or `crush_scan` 0 or less): the call returns at once, so the state of
## a run is the same as without it. It draws no random number.
##
## Grid cover: the grid holds the cells of the start of the tick, so the 3x3 block still holds
## every contact after INTEGRATE while max crusher radius + max crushable radius + max crushable
## speed + `separation_push_max` is at most the cell side (1000). Shipped: 450 + 300 + 80 + 60.
## A world past the bound misses contacts but stays deterministic.

const BLOCK_SIDE: int = 3
const BLOCK_CELLS: int = 9


static func run(world: World) -> void:
	var scan_cap: int = world.crush_scan
	if scan_cap <= 0:
		return
	var damages: PackedInt32Array = world.type_crush_damage
	var crushable: PackedInt32Array = world.type_crushable
	var types: PackedInt32Array = world.type_index
	var layers: PackedInt32Array = world.type_layer_bit
	var radii: PackedInt32Array = world.type_radius
	var count: int = types.size()
	# Dormant: the type table decides, so a world with no crusher type does no row pass.
	var any: bool = false
	for damage: int in damages:
		if damage > 0:
			any = true
			break
	if not any:
		return
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var intent_x: PackedInt32Array = world.intent_x
	var intent_y: PackedInt32Array = world.intent_y
	var hp: PackedInt32Array = world.hp
	var owners: PackedInt32Array = world.owner
	var ids: PackedInt32Array = world.unit_id
	var build_left: PackedInt32Array = world.build_left
	var orders: PackedInt32Array = world.order
	var harvest_modes: PackedInt32Array = world.harvest_mode
	var harvests: PackedInt32Array = world.type_harvest
	var stats: PackedInt32Array = world.stats
	var grid: SpatialGrid = world.sep_grid
	var heads: PackedInt32Array = grid.head
	var links: PackedInt32Array = grid.next
	var cols: int = grid.cols
	var lines: int = grid.rows
	var side: int = grid.cell_milli
	if cols == 0 or side < 1:
		return
	var min_step: int = world.crush_min_step_milli
	var min_step2: int = min_step * min_step
	var ground: int = World.Layer.GROUND
	var checks: int = 0
	for row: int in count:
		var damage: int = damages[types[row]]
		if damage <= 0 or layers[types[row]] != ground or build_left[row] != 0 or hp[row] <= 0:
			continue
		if harvests[types[row]] > 0:
			if orders[row] != World.Order.MOVE or harvest_modes[row] != World.HarvestMode.IDLE:
				continue  # A harvester at work: only a move order of its owner crushes.
		var step_x: int = intent_x[row]
		var step_y: int = intent_y[row]
		if step_x * step_x + step_y * step_y < min_step2:
			continue
		var x: int = pos_x[row]
		var y: int = pos_y[row]
		var reach_c: int = radii[types[row]]
		var owner: int = owners[row]
		var column: int = clampi(x / side, 0, cols - 1)
		var line: int = clampi(y / side, 0, lines - 1)
		var looked: int = 0
		var block: int = 0
		while block < BLOCK_CELLS and looked < scan_cap:
			var scan_column: int = column + block % BLOCK_SIDE - 1
			var scan_line: int = line + block / BLOCK_SIDE - 1
			block += 1
			if scan_column < 0 or scan_column >= cols or scan_line < 0 or scan_line >= lines:
				continue
			var next: int = heads[scan_line * cols + scan_column]
			while next != -1 and looked < scan_cap:
				var other: int = next
				next = links[other]
				if other == row or layers[types[other]] != ground:
					continue
				looked += 1
				if crushable[types[other]] != 1 or owners[other] < 1 or owners[other] == owner:
					continue
				if hp[other] <= 0:
					continue
				var dx: int = x - pos_x[other]
				var dy: int = y - pos_y[other]
				var reach: int = reach_c + radii[types[other]]
				if dx * dx + dy * dy >= reach * reach:
					continue
				hp[other] -= damage
				if hp[other] <= 0:
					_record(world, other, row)
		checks += looked
	stats[World.Stat.CRUSH_CHECKS] += checks


## One CRUSHED record for `victim`, crushed by `crusher`.
static func _record(world: World, victim: int, crusher: int) -> void:
	var events: PackedInt32Array = world.events
	var at: int = events.size()
	events.resize(at + World.EVENT_STRIDE)
	WorldRows.write_unit_event(world, at, World.Event.CRUSHED, victim)
	events[at + 6] = world.unit_id[crusher]
	events[at + 7] = world.owner[crusher]
