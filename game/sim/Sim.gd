class_name Sim
extends RefCounted
## One simulation tick (ADR 0003 sections 3 to 5, ADR 0007 sections 4 and 5). Integers only. An
## invalid command is dropped and counted in `world.dropped_commands`; nothing here calls
## push_error.

const TICK_RATE: int = 15
## Same value as World.MILLI_PER_TILE (a test pins the pair).
const MILLI_PER_TILE: int = 1000


## Prepares the world, clears the last tick's events and stats, sorts `commands` in place with
## Command.compare and applies those whose tick is `world.tick`. A null or any other command is
## dropped and counted. Then the flow cache advances (FLOW), the separation and targeting grids are
## rebuilt (GRIDS), units pick their targets and engage them (TARGETING: acquisition, the ATTACK
## lock, holding and chasing), ordered units choose their steps (intents), overlapping units are
## pushed apart (SEPARATION), the steps and pushes are integrated, shells in flight move and those
## that arrive hit (PROJECTILES: `Combat.advance_projectiles`), armed units with a target in range
## fire (FIRE: `Combat.fire`, a hitscan hit or a new shell; a defence on low power keeps its target
## and waits; then `Strike.run` lands a due rupture, its damage lowering `hp` like a shot,
## P110; then `Mines.run` blasts the triggered mines),
## dead rows leave (REMOVE: boarding squads first, `Carry.board`, then a mission's PLANT charges,
## `Mission.charge_step`, then a dead carrier's squads, ejected or killed, `Carry.perish`, then the
## mission's captives at their extraction areas and its claim marks, `Mission.remove_step`, then the
## HQ vehicles whose set-up ended, `Deploy.finish`) and their vision ends, a claimed row comes back
## with its id for its new owner (REMOVE: `Mission.claim_insert`, P724), then a space centre's
## sweep follows its building (REMOVE: `Reveal.run`, P233), the players whose turn it is move
## their fog (FOG: `FogUpdate.run`, every `fog_period_ticks`, after `FogUpdate.begin` emptied their
## dirty lists), the economy runs (ECONOMY: `Power.run`,
## `Harvest.run`, `Air.run`, `Carry.run`, `Repair.run`, `Mend.run`, `Mines.lay`, `Deploy.run`), the
## queues advance and the match outcome is checked (PRODUCTION: `Production.run`, `Mission.run`,
## `Outcome.run`),
## the last-seen records update (MEMORY: `LastSeen.run`; ADR 0017 section 5), and the tick counts.
## Of those modules `Power.run` rebuilds the derived row lists (P71) and sums the power made and
## used per player (P74), `Harvest.run` runs the ore and the harvest loop (P75), `Production.run`
## advances the queues, the structures' too, at `low_power_percent` of the rate on low power (P73,
## P73b, P74), and `Outcome.run` defeats a player that lost its last producer and ends the match
## (P76); `LastSeen.run` keeps each player's last-seen building records on that player's fog turn
## (P77). A probe gets `begin()` first and a `mark` after each phase that exists (ADR 0007 section
## 4); it never sees the World.
static func step(world: World, commands: Array[Command], probe: SimProbe = null) -> void:
	if probe != null:
		probe.begin()
	world.prepare()
	world.events.clear()
	world.stats.fill(0)
	while commands.has(null):
		commands.erase(null)
		world.dropped_commands += 1
	commands.sort_custom(Command.compare)
	for command: Command in commands:
		if command.tick == world.tick:
			_apply(world, command)
		else:
			world.dropped_commands += 1
	# Tick-0 power (row 140): FIRE of tick 0 runs before the first ECONOMY, so the totals must
	# already stand. prepare() sums them for a loaded scenario; a hand-built World gets its rows
	# after prepare(), so the first step sums them again (one pass, the same Power.run).
	if world.tick == 0:
		Power.run(world)
	if probe != null:
		probe.mark(SimProbe.Phase.COMMANDS)
	# MatchLoop hashes after this step, on the tick this one counts last: no flow slice on that step
	# (ADR 0012 section 5).
	var hashing: bool = (world.tick + 1) % Replay.CHECKPOINT_PERIOD == 0
	FlowCache.run(world, 0 if hashing else world.flow_cells_per_tick)
	if probe != null:
		probe.mark(SimProbe.Phase.FLOW)
	world.sep_grid.rebuild(world.pos_x, world.pos_y, world.unit_count())
	world.target_grid.rebuild(world.pos_x, world.pos_y, world.unit_count())
	if probe != null:
		probe.mark(SimProbe.Phase.GRIDS)
	Targeting.run(world)
	if probe != null:
		probe.mark(SimProbe.Phase.TARGETING)
	Movement.run(world, probe)
	if probe != null:
		probe.mark(SimProbe.Phase.INTENTS)
	Separation.run(world)
	if probe != null:
		probe.mark(SimProbe.Phase.SEPARATION)
	Movement.integrate(world)
	if probe != null:
		probe.mark(SimProbe.Phase.INTEGRATE)
	Combat.advance_projectiles(world)
	if probe != null:
		probe.mark(SimProbe.Phase.PROJECTILES)
	Combat.fire(world)
	Strike.run(world)  # A due rupture lands inside the FIRE mark (ADR 0023 section 10).
	Mines.run(world)  # Triggered mines blast (ADR 0037 section 8).
	Crush.run(world)  # Driving crushers hurt touched enemy infantry (ADR 0070).
	if probe != null:
		probe.mark(SimProbe.Phase.FIRE)
	FogUpdate.begin(world)
	Carry.board(world)  # Boarding squads leave in this tick's REMOVE (ADR 0036 section 8).
	Mission.charge_step(world)  # PLANT charges, before a killed carrier ejects (ADR 0056 s. 8).
	Carry.perish(world)  # A dying carrier ejects its squads, the rest die.
	Mission.remove_step(world)  # Captives leave at their pick-up, claims are marked (ADR 0056).
	Deploy.finish(world)  # Set-up vehicles become their Headquarters (ADR 0063 section 5).
	world.remove_dead()
	Mission.claim_insert(world)  # A claimed row comes back with its id for its new owner.
	Reveal.run(world)  # The space centre's sweep follows its building (ADR 0036 section 11).
	if probe != null:
		probe.mark(SimProbe.Phase.REMOVE)
	FogUpdate.run(world)
	if probe != null:
		probe.mark(SimProbe.Phase.FOG)
	# The ECONOMY sub-steps each end with a part mark (P893d, report-only; `probe.part` reads the
	# clock outside game/sim).
	Power.run(world)
	if probe != null:
		probe.part(SimProbe.Part.POWER)
	Harvest.run(world)
	if probe != null:
		probe.part(SimProbe.Part.HARVEST)
	Air.run(world)
	if probe != null:
		probe.part(SimProbe.Part.AIR)
	Carry.run(world)  # Unloading carriers; rebuilds the building lists after its inserts.
	if probe != null:
		probe.part(SimProbe.Part.CARRY)
	Repair.run(world)  # Ground repair buildings and medics (ADR 0037 sections 5 and 6).
	if probe != null:
		probe.part(SimProbe.Part.REPAIR)
	Mend.run(world)
	if probe != null:
		probe.part(SimProbe.Part.MEND)
	Mines.lay(world)  # Minelayers that have arrived start and finish a lay.
	if probe != null:
		probe.part(SimProbe.Part.MINES_LAY)
	Deploy.run(world)  # HQ vehicles that have arrived start their set-up (ADR 0063 section 3).
	if probe != null:
		probe.part(SimProbe.Part.DEPLOY)
		probe.mark(SimProbe.Phase.ECONOMY)
	Production.run(world)
	Mission.run(world)  # The mission's objectives and end (ADR 0056 section 2), before Outcome.
	Outcome.run(world)
	if probe != null:
		probe.mark(SimProbe.Phase.PRODUCTION)
	LastSeen.run(world)
	MineMemory.run(world)  # The mines a player's detectors found (ADR 0037 section 8).
	if probe != null:
		probe.mark(SimProbe.Phase.MEMORY)
	world.tick += 1


## Applies a command of the right tick by type (ADR 0007 section 5), or drops and counts it. Every
## type needs a player in 1..player_count and at most MAX_PAYLOAD payload ints; a type without a
## branch (NONE, 19, 22-29, anything else) is dropped as unknown before any id rule runs.
## The ids of a mission's LOCKED rows leave a Command's `unit_ids` first (a copy; the recorded
## Command is never changed), and a Command they leave with none is dropped (P725, ADR 0056 s. 8).
## The Phase 3 types (ADR 0017 section 4) also need a player who is not defeated. Once the match has
## ended (`match_end_tick` above 0, P76) every command of any type is dropped. Each `_apply_*` and
## each module's `apply_*` is the ADR's per-type validation: it checks the ids through the shared
## helpers and applies the rows it accepted.
static func _apply(world: World, command: Command) -> void:
	command = MissionRoutes.unlocked(world, command)  # A convoy's rows take no Command (P725).
	if command == null:
		world.dropped_commands += 1
		return
	var applied: bool = false
	if (
		world.match_end_tick == 0
		and command.player_id >= 1
		and command.player_id <= world.player_count
		and command.payload.size() <= Command.MAX_PAYLOAD
	):
		match command.type:
			Command.Type.ATTACK_MOVE:
				applied = _apply_point(world, command, World.Order.ATTACK_MOVE)
			Command.Type.MOVE:
				applied = _apply_point(world, command, World.Order.MOVE)
			Command.Type.ATTACK:
				applied = _apply_attack(world, command)
			Command.Type.STOP:
				applied = _apply_stop(world, command)
			Command.Type.STANCE:
				applied = _apply_stance(world, command)
			Command.Type.LOAD:
				applied = _playing(world, command) and Carry.apply_load(world, command)
			Command.Type.UNLOAD:
				applied = _playing(world, command) and Carry.apply_unload(world, command)
			Command.Type.PLACE:
				applied = _playing(world, command) and Production.apply_place(world, command)
			Command.Type.QUEUE:
				applied = _playing(world, command) and Production.apply_queue(world, command)
			Command.Type.CANCEL:
				applied = _playing(world, command) and Production.apply_cancel(world, command)
			Command.Type.RALLY:
				applied = _playing(world, command) and Outcome.apply_rally(world, command)
			Command.Type.HARVEST:
				applied = _playing(world, command) and Harvest.apply_harvest(world, command)
			Command.Type.SUPERWEAPON:
				applied = _playing(world, command) and Strike.apply_superweapon(world, command)
			Command.Type.CANCEL_BUILD:
				applied = _playing(world, command) and Production.apply_cancel_build(world, command)
			Command.Type.SELL:
				applied = _playing(world, command) and Production.apply_sell(world, command)
			Command.Type.MEND:
				applied = _playing(world, command) and Mend.apply_mend(world, command)
			Command.Type.REPAIR:
				applied = _playing(world, command) and Air.apply_repair(world, command)
			Command.Type.LAY_MINE:
				applied = _playing(world, command) and Mines.apply_lay(world, command)
			Command.Type.SURRENDER:
				applied = _playing(world, command) and Outcome.apply_surrender(world, command)
			Command.Type.DEPLOY:
				applied = _playing(world, command) and Deploy.apply_deploy(world, command)
	if not applied:
		world.dropped_commands += 1


## ATTACK_MOVE and MOVE: the valid units take `order` and a formation slot around the target; the
## harvesters among them go back to the player (`Harvest.release`).
static func _apply_point(world: World, command: Command, order: int) -> bool:
	var rows: PackedInt32Array = _own_rows(world, command, false)
	if rows.is_empty():
		return false
	# Formation.assign clamps the target, but checks no owner and sets no order.
	Formation.assign(world, rows, command.target_x, command.target_y)
	var orders: PackedInt32Array = world.order
	for row: int in rows:
		orders[row] = order
	Movement.reset_nav(world, rows, World.NavMode.DIRECT)
	Harvest.release(world, rows)
	Carry.release(world, rows)
	return true


## ATTACK: the armed valid units whose weapon can hit the target's layer (`_rows_that_can_hit`,
## P238) take the order and the target, when the target is an enemy their player sees
## (`_enemy_target`); when no row is left the command is dropped and counted. The goal of a mobile
## target is `Targeting.run`'s, every tick; a target that stands still gets its goal here
## (`Buildings.aim`: a building's approach point, ADR 0017 section 1), and a unit with no passable
## ring tile around a building is left out.
static func _apply_attack(world: World, command: Command) -> bool:
	if not _enemy_target(world, command):
		return false
	var target_row: int = world.index_of(command.target_id)
	var rows: PackedInt32Array = _rows_that_can_hit(
		world, _own_rows(world, command, true), target_row
	)
	if rows.is_empty():
		return false
	rows = Buildings.aim(world, rows, target_row)
	if rows.is_empty():
		return false
	var orders: PackedInt32Array = world.order
	var order_target: PackedInt32Array = world.order_target
	var group_of: PackedInt32Array = world.group_cell
	for row: int in rows:
		orders[row] = World.Order.ATTACK
		order_target[row] = command.target_id
		group_of[row] = -1
		world.carry_mode[row] = 0  # An ATTACK ends a pending unload or deploy, as a MOVE does.
		world.deploy_cell[row] = 0
	Movement.reset_nav(world, rows, World.NavMode.DIRECT)
	return true


## The rows whose weapon can hit the target's layer (`weapon_targets & type_layer_bit`, ADR 0036
## section 5, P238), ascending as given. A row whose weapon index is past the weapon tables is
## unarmed (see `_own_rows`) and has no mask, so it stays, as `Targeting` locks it.
static func _rows_that_can_hit(
	world: World, rows: PackedInt32Array, target_row: int
) -> PackedInt32Array:
	var layer: int = world.type_layer_bit[world.type_index[target_row]]
	var hits: PackedInt32Array = world.weapon_targets
	var armed: int = world.weapon_range.size()
	var types: PackedInt32Array = world.type_index
	var weapons: PackedInt32Array = world.type_weapon
	var kept: PackedInt32Array = PackedInt32Array()
	for row: int in rows:
		var weapon: int = weapons[types[row]]
		if weapon >= armed or (hits[weapon] & layer) != 0:
			kept.append(row)
	return kept


## STOP: the valid units go idle where they stand, with no target and no flow field; the harvesters
## among them go back to the player (`Harvest.release`).
static func _apply_stop(world: World, command: Command) -> bool:
	var rows: PackedInt32Array = _own_rows(world, command, false)
	if rows.is_empty():
		return false
	var orders: PackedInt32Array = world.order
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var goal_x: PackedInt32Array = world.goal_x
	var goal_y: PackedInt32Array = world.goal_y
	var order_target: PackedInt32Array = world.order_target
	var target: PackedInt32Array = world.target
	var group_of: PackedInt32Array = world.group_cell
	for row: int in rows:
		orders[row] = World.Order.IDLE
		goal_x[row] = pos_x[row]
		goal_y[row] = pos_y[row]
		group_of[row] = -1
		order_target[row] = 0
		target[row] = 0
	Movement.reset_nav(world, rows, World.NavMode.NONE)  # Also drops the flow field.
	Harvest.release(world, rows)
	Carry.release(world, rows)
	return true


## STANCE (ADR 0037 section 15): the payload is `[0]` (normal) or `[1]` (hold position); the own
## mobile units take it in `world.stance`. It touches no order, so a held unit still obeys every
## order, and STOP keeps it. A command with no valid unit is dropped.
static func _apply_stance(world: World, command: Command) -> bool:
	if command.payload.size() != 1 or (command.payload[0] != 0 and command.payload[0] != 1):
		return false
	var rows: PackedInt32Array = _own_rows(world, command, false)
	if rows.is_empty():
		return false
	for row: int in rows:
		world.stance[row] = command.payload[0]
	return true


## Whether the command's player has not been defeated (`defeated_tick` 0). False for a player past
## the arrays, which a hand-built world may have raised `player_count` to after prepare().
static func _playing(world: World, command: Command) -> bool:
	return playing(world, command.player_id)


## Whether `player` still plays: its entry of `defeated_tick` is 0. The gate `_playing` of the
## Commands a defeated player may no longer send (PLACE, QUEUE, SUPERWEAPON and the like), and
## `PlayerView.playing`, which the AI reads (P848b).
static func playing(world: World, player: int) -> bool:
	var defeated: PackedInt32Array = world.defeated_tick
	return player < defeated.size() and defeated[player] == 0


## Rows of the command's units, ascending and without duplicates; none when it holds more than
## MAX_UNITS ids. An id is valid when the unit exists, is the player's and can move (and, with
## `armed`, names a weapon: an index of 0 or more, though a hand-built World may name one that its
## weapon tables lack, which `Targeting` reads as unarmed); other ids are skipped silently. A
## vehicle in set-up (`Deploy.setting_up`, ADR 0063 section 3) is skipped too: its deploy is
## committed.
static func _own_rows(world: World, command: Command, armed: bool) -> PackedInt32Array:
	var rows: PackedInt32Array = PackedInt32Array()
	if command.unit_ids.size() > Command.MAX_UNITS:
		return rows
	var ids: PackedInt32Array = command.unit_ids.duplicate()
	ids.sort()
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var speeds: PackedInt32Array = world.type_speed
	var weapons: PackedInt32Array = world.type_weapon
	var modes: PackedInt32Array = world.carry_mode
	var due: PackedInt32Array = world.ready_tick
	var previous: int = 0
	for id: int in ids:
		if id == previous:
			continue
		previous = id
		var row: int = world.index_of(id)
		if row < 0 or owners[row] != command.player_id:
			continue
		if modes[row] != Deploy.DEPLOYING or due[row] <= 0:  # `Deploy.setting_up`, inlined.
			var type: int = types[row]
			if speeds[type] > 0 and (not armed or weapons[type] >= 0):
				rows.append(row)
	return rows


## Whether `target_id` is a unit of another, non-neutral player that the command's player sees
## (P46b, ADR 0010 section 1 "Users": the cell it stands in is visible to that player, by the fog as
## the previous tick left it; `Targeting.sees`). An ATTACK on an unseen enemy is dropped and counted
## like any invalid command.
static func _enemy_target(world: World, command: Command) -> bool:
	var row: int = world.index_of(command.target_id)
	if row < 0 or world.owner[row] == command.player_id or world.owner[row] == 0:
		return false
	return Targeting.sees(world, command.player_id, world.pos_x[row], world.pos_y[row])
