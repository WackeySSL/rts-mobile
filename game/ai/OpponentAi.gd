class_name OpponentAi
extends AiController
## The opponent AI's controller (ADR 0030, plan row P175): one `AiMemory` and, in the rows after
## this one, five managers (economy, production, intel, army, strikes) that read the `PlayerView` of
## the think and write Commands to the think's list. This row is the skeleton: the slot of every
## think, the difficulty and def copied into ints, the memory, the counters, and the cap on the
## Commands of a think. A manager row adds its call to its slot's function below and nothing else.
##
## A think happens every `think_period` (5) ticks and runs one of three slots, chosen from the tick
## alone: the count of this player's thinks before it, `% SLOTS` (`slot_of`). Slot ECONOMY runs
## economy, then production, then the economy's mend (P274), slot ARMY the intel refresh then the
## army, slot INTEL intel then strikes, so every manager runs once a second and a think carries a
## third of the AI. The offset puts player `p` on `tick % 5 == (p + 4) % 5`, never on 4, every
## player with the same slot order one tick after the one before (SEAT1): a checkpoint hashes in
## the step that starts at `tick % 15 == 14` and no think falls there (players 1 to 4). Like every
## controller it reads the match only through the view, uses no clock, and draws only from `rng`.

enum Slot { ECONOMY, ARMY, INTEL }
const SLOTS: int = 3

## The memory between thinks and the slot of the last think (-1 before the first).
var memory: AiMemory = null
## The intel manager (P177).
var intel: AiIntel = null
var last_slot: int = -1
## Thinks per slot, for the suites.
var slot_thinks: PackedInt32Array = PackedInt32Array([0, 0, 0])
## Commands cut because a think sent more than the level allows.
var commands_cut: int = 0
## The economy manager (P176), slot ECONOMY.
var economy: AiEconomy = null
## The production manager (P178), slot ECONOMY after the economy.
var production: AiProduction = null
## The army manager (P179), slot ARMY after the intel refresh.
var army: AiArmy = null
## The ground support manager (P283), slot ARMY after the army (army, repairer, holder): repair
## trips and the medics.
var repairer: AiRepair = null
## The hold position manager (P300), slot ARMY after the repairer: the waves' artillery holds.
var holder: AiHold = null
var air: AiAir = null
## The HQ rebuild (P867), slot ECONOMY between the economy and the production.
var rebuilder: AiRebuild = null
## The recovery from a raid (row 278), slot ECONOMY before the economy, with an `adapt_target` only.
var recoverer: AiRecover = null
## The superweapon manager (P181), slot INTEL after the intel run (`strikes` is the counter).
var striker: AiStrikes = null
## The mine manager (P295), slot INTEL after the strikes: lays, sweeps and scouts with minelayers.
var miner: AiMines = null

## The level and def, copied into ints. A manager copies the values it reads itself when it is made
## (plan row of ADR 0030 section 6), so only what the controller uses is here.
var def_id: StringName = &""
var level_id: StringName = &""
var tier: int = 0
var commands_per_think_max: int = 0
## The player this one adapts to (ADR 0069 section 3; 0 = none): the human seat in a Skirmish,
## set by `MatchRunner`. With it, `AiDriver` hands each think `strength`: that player's totals
## (`SideStrength`) at the view's tick, read only to hold back (ADR 0069 section 2; ADAPT3).
var adapt_target: int = 0
var strength: SideStrength = null
## The cap made from `strength` each think (ADAPT3); off at Hard and with no target.
var adapt: AiAdapt = null

## A controller for `player_id` on `def` at `level`, which it copies and does not keep. A null level
## plays as the script defaults, which are Normal's but for the mend fields (0: it never mends).
@warning_ignore("shadowed_variable")
static func create(
	def: OpponentDef, level: AiDifficultyDef, player_id: int, rng: DetRandom
) -> OpponentAi:
	var chosen: AiDifficultyDef = level if level != null else AiDifficultyDef.new()
	var ai: OpponentAi = OpponentAi.new()
	ai.player_id = player_id
	ai.rng = rng
	ai.think_period = maxi(def.think_period, 1)
	ai.think_offset = posmod(-(def.think_tick + player_id - 2), ai.think_period)
	ai.memory = AiMemory.create(def)
	ai.intel = AiIntel.create(def, chosen, player_id)
	ai.def_id = def.id
	ai.level_id = chosen.id
	ai.tier = clampi(chosen.build_order_tier, 0, OpponentDef.TIERS - 1)
	ai.commands_per_think_max = maxi(chosen.commands_per_think_max, 0)
	ai.economy = AiEconomy.create(def, chosen, player_id)
	ai.production = AiProduction.create(def, chosen, player_id)
	ai.rebuilder = AiRebuild.create(chosen, player_id)
	ai.recoverer = AiRecover.create(def, chosen, player_id)
	ai.army = AiArmy.create(def, chosen, player_id)
	ai.repairer = AiRepair.create(def, chosen)
	ai.holder = AiHold.create(def, chosen)
	ai.air = AiAir.create(def, chosen, player_id)
	ai.striker = AiStrikes.create(def, chosen, player_id)
	ai.miner = AiMines.create(def, chosen)
	ai.adapt = AiAdapt.create(chosen, ai.think_period)
	return ai


## The slot of a think at `tick`: how many thinks this player has had before it, round the three
## slots, so every player's first think is ECONOMY and the players keep one slot order, each only
## its stagger tick after the one before (SEAT1; the shifted phase gave player 2 its ARMY slot
## first and so a four-tick lead in every slot).
@warning_ignore("integer_division")
func slot_of(tick: int) -> int:
	var first: int = posmod(-think_offset, think_period)  # The tick of this player's first think.
	return (maxi(tick - first, 0) / think_period) % SLOTS


func think(view: PlayerView, out: Array[Command]) -> void:
	var before: int = out.size()
	work = 1
	memory.commands_left = commands_per_think_max
	memory.unit_cap = view.unit_cap
	# The cap only holds back (ADR 0069): production's army queue and the wave's launch value.
	if adapt != null:
		adapt.update(strength)
		if production != null:
			production.adapt_cap = adapt.cap
		if army != null:
			army.wave_size.adapt_value = adapt.wave_value
			army.wave_size.adapt_total = production.army_built if production != null else 0
	_take_relief(view)
	# The first think's slot from its view's tick, each later think the next of the three (ADR 0065,
	# accepted): a seat may think on a view built a tick before its think. The driver runs a
	# controller on every tick it is due, so this equals `slot_of(view.tick)` on its think ticks,
	# also for a rig that starts mid-match. The rule assumes the driver calls think() on every due
	# tick: a skipped think would shift every later slot by one.
	last_slot = slot_of(view.tick) if last_slot < 0 else (last_slot + 1) % SLOTS
	slot_thinks[last_slot] += 1
	match last_slot:
		Slot.ECONOMY:
			_run_economy_slot(view, out)
		Slot.ARMY:
			_run_army_slot(view, out)
		_:
			_run_intel_slot(view, out)
	# A guard, not the budget: managers check `memory.can_send` before they append, so the cut
	# stays 0 (the manager suites assert `commands_cut == 0`).
	var sent: int = out.size() - before
	if sent > commands_per_think_max:
		out.resize(before + commands_per_think_max)
		commands_cut += sent - commands_per_think_max
		sent = commands_per_think_max
	commands += sent
	work_max = maxi(work_max, work)


## Once, at the first think that sees an own Headquarters: the static relief facts of the map, with
## the ground distance from the lowest-id Headquarters' centre tile (ADR 0055 section 11). A flat
## map gets inactive facts, which no manager reads.
func _take_relief(view: PlayerView) -> void:
	if memory.relief != null or intel == null:
		return
	var hq: int = view.type_index_of(intel.hq_type)
	for row: int in view.own_rows:
		if view.row_type(row) != hq:
			continue
		var at: Vector2i = view.row_pos(row) / PlayerView.MILLI_PER_TILE
		memory.relief = view.relief_facts(at.y * view.map_cols + at.x)
		return


## Slot 0: P176 adds `AiEconomy`, P178 `AiProduction`, then the economy's mend (P274).
func _run_economy_slot(view: PlayerView, out: Array[Command]) -> void:
	# In a Skirmish against a human only, like the cap (row 278).
	if adapt_target > 0:
		recoverer.run(view, memory, out)
		economy.recovering = recoverer.active
	economy.run(view, memory, rng, out)
	work += economy.passes
	# Before production, so the vehicle's price is held back from it (P867).
	rebuilder.run(view, memory, economy, out)
	production.run(view, memory, rng, out)
	work += production.passes
	# Last, so mending takes only the Commands that production left (plan row P274).
	economy.mend(view, memory, out, production.spent_credits)


## Slot 1: P177 adds the intel refresh, P179 `AiArmy`, then P283's `AiRepair`, P300's `AiHold`.
func _run_army_slot(view: PlayerView, out: Array[Command]) -> void:
	intel.refresh(view, memory)
	work += intel.passes
	army.run(view, memory, rng, out)
	waves = army.waves
	retreats = army.retreats
	repairer.run(view, memory, out)
	holder.run(view, memory, out)
	# After the ground army, so the aircraft take only the Commands it left (P251).
	air.run(view, memory, out)
	work += air.passes


## Slot 2: P177 adds `AiIntel`, P181 `AiStrikes`, P295 `AiMines`.
func _run_intel_slot(view: PlayerView, out: Array[Command]) -> void:
	intel.run(view, memory, rng, out)
	work += intel.passes
	scouts = intel.scouts
	striker.run(view, memory, rng, out)
	work += striker.passes
	strikes = striker.strikes
	dusk_fires_radar_known = striker.fires_radar_known
	dusk_fires_radar_coverable = striker.fires_radar_coverable
	dusk_fires_radar_chosen = striker.fires_radar_chosen
	miner.run(view, memory, out)
