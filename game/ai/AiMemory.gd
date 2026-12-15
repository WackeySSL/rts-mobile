class_name AiMemory
extends RefCounted
## Everything an `OpponentAi` keeps between thinks (ADR 0030 section 3, plan row P175): ints and
## packed int arrays only, so a later `to_ints` / `from_ints` is a small row. Ids, never rows (a row
## index is good for one tick), and never a copy of the enemy's buildings (the view's ghosts are the
## sim's). Not in the World and not hashed. Each manager writes its own part; every field another
## manager reads is declared here with a "none" value, so a manager can be built and tested before
## the one that fills the field. Bounded by the caps of `OpponentDef` and the rules' `unit_cap`.

## Squad states.
enum SquadState { HOME, WAVE, RETREAT }
## The owners of a goal key: the staging point (rally, retreat), the army goal, the scout's way and
## the repair building's tile (`AiRepair`, P283) and the minelayer's goal (`AiMines`, P295).
enum Owner { STAGING, ARMY, SCOUT, REPAIR, MINE }
## The value of a point, an id or a tick that is not set.
const NONE: int = -1
## The move classes a goal key names (`World.MoveClass`; a data test pins that for every roster).
const FOOT: int = 0
const WHEELED: int = 1
const TRACKED: int = 2

## The caps, from the def and the first view (`unit_cap` is 0 until a think has set it).
var squads_max: int = 0
var sectors_max: int = 0
var goal_keys_max: int = 0
var unit_cap: int = 0

## The Commands this think may still send. `OpponentAi.think` sets it to the level's
## `commands_per_think_max` before the managers run. Every manager checks `can_send` BEFORE it
## appends a Command and before it records "sent" in this memory or in a counter, then calls
## `spent`; so the cut after the think (`commands_cut`) stays 0.
var commands_left: int = 0
## The credits production must leave this think (writer: AiEconomy, P176; reader: AiProduction,
## P178, which spends `maxi(view.credits - reserve_credits, 0)`): what the economy queued in it plus
## the price of the structure or tanker it keeps credits for. 0 = none.
var reserve_credits: int = 0
## The credits of the mines the own layers are on their way to lay (writer: AiMines; readers:
## AiEconomy, whose `reserve_credits` includes it, so AiProduction too). The sim pays a mine at its
## layer's arrival: a QUEUE sent on credits that the mine then takes is refused. 0 = none.
var mine_reserve: int = 0

## Army: the staging point and the enemy base estimate, in tiles, (NONE, NONE) when not set.
var staging_x: int = NONE
var staging_y: int = NONE
var base_x: int = NONE
var base_y: int = NONE
## Squads, `squads_max` of each (a squad is used while its `squad_role` is not NONE): role, state,
## goal point in tiles, and the army value at launch. `squad_role` is AiArmy's role code (P179) and
## `squad_state` a `SquadState`. Their members are the pairs of `member_id`
## (ascending, at most `unit_cap`) and `member_squad`.
var squad_role: PackedInt32Array = PackedInt32Array()
var squad_state: PackedInt32Array = PackedInt32Array()
var squad_goal_x: PackedInt32Array = PackedInt32Array()
var squad_goal_y: PackedInt32Array = PackedInt32Array()
var squad_launch_value: PackedInt32Array = PackedInt32Array()
## Per squad, the id of the enemy its group was last ordered to `ATTACK` (Hard's focus fire, P180b;
## NONE: none).
var squad_focus: PackedInt32Array = PackedInt32Array()
var member_id: PackedInt32Array = PackedInt32Array()
var member_squad: PackedInt32Array = PackedInt32Array()
## 1 while the home squad's goal is an unseen-hit shift AiArmy made (a probe: held while a member it
## named still moves, see `AiUnseen.probing`), else 0. A defence, a home focus, the return, a wave's
## launch and an all-in join clear it.
var home_shifted: int = 0
## The waves launched, the tick the next may start (NONE: not drawn yet) and the first tick of the
## threat now at the base (NONE: no threat). While it is set and the home goal is NONE (a recall
## cleared it off the staging point), `AiStrikes` keeps the staging point clear of a Deep Bore.
var wave_count: int = 0
var wave_start_tick: int = NONE
var threat_first_tick: int = NONE
## Intel: the scout's unit id (NONE: none) and its waypoint index, the sector map's own and enemy
## value (`sectors_max` each) and, per type index of the view's roster, the count last seen and the
## first and last tick it was seen (NONE: never). Empty until AiIntel (P177) sizes them to the
## view's type count and fills the ticks with NONE.
var scout_id: int = NONE
var scout_waypoint: int = 0
## AiIntel alone reads these: the tick the scout's trip began (NONE: none yet), the hp it had at
## the last INTEL slot, and per sector the tick it was picked as a waypoint (a sector is open on a
## trip while its tick is before the trip's start; NONE: never). A waypoint of NONE means the scout
## is on its way home.
var scout_trip_tick: int = NONE
var scout_hp: int = NONE
var scout_picked: PackedInt32Array = PackedInt32Array()
## The close-out search (`AiSearch`, P250c): the sector the base estimate now names (NONE: none),
## the ticks the wave has marched since the pick, the tick of the last call, and per sector 1 once
## it was given up (`sectors_max` entries).
var search_sector: int = NONE
var search_spent: int = 0
var search_last: int = NONE
var search_skipped: PackedInt32Array = PackedInt32Array()
## With `search_explored_percent` above 0: per sector 1 once that share of its cells was found
## explored (explored cells never turn back, so a sector is counted until it is done, then never
## again), and the cell the wave now walks to inside `search_sector` (NONE: none yet).
var search_done: PackedInt32Array = PackedInt32Array()
var search_goal: int = NONE
## The last stand (plan row P866, ADR 0063 section 11): the enemy deployer (HQ vehicle) last seen,
## nearest the own Headquarters, by id and tile (NONE: none, or the spot was looked at and it was
## gone), and the tick it was last seen (NONE: never; it stays set once a deployer was seen, so the
## re-sweep knows one may still drive about). Written by AiIntel.
var vehicle_id: int = NONE
var vehicle_x: int = NONE
var vehicle_y: int = NONE
var vehicle_tick: int = NONE
## The re-sweep of `AiSearch` (P866): the sector it now names (NONE: none), the ticks the wave has
## marched since the pick and the tick of the last call, 1 while an own row is within
## `search_visit_tiles` of that sector's centre (AiIntel's own pass sets it), and per sector 1 once
## swept in this round (`sectors_max` entries; all swept starts a new round).
var sweep_sector: int = NONE
var sweep_spent: int = 0
var sweep_last: int = NONE
var sweep_visited: int = 0
var search_swept: PackedInt32Array = PackedInt32Array()
## Set by AiIntel for AiProduction (P178): the type index of the scout it wants built (a trip is
## due, the key rule allows it and no unit of the type lives), NONE when not wanted.
var scout_wanted: int = NONE
var sector_own: PackedInt32Array = PackedInt32Array()
var sector_enemy: PackedInt32Array = PackedInt32Array()
var seen_count: PackedInt32Array = PackedInt32Array()
var seen_first_tick: PackedInt32Array = PackedInt32Array()
var seen_last_tick: PackedInt32Array = PackedInt32Array()
## Counted by `AiIntel.run` over the seen enemy rows and the remembered buildings (P250), as of its
## last run: aircraft (layer AIR), drone squads (LOW_AIR) and anti-air (a weapon that hits either),
## and the most aircraft seen at once, which `AiEconomy` sizes its anti-air buildings by.
var seen_air: int = 0
var seen_low_air: int = 0
var seen_aa: int = 0
var seen_air_peak: int = 0
## The own army value (the home and the wave squad, cost scaled by hp), refreshed every ARMY think
## by `AiArmy`; 0 before the first think. `AiEconomy` reads it for the tech gate (P250b).
var army_value: int = 0
## The seen enemy value near the threat at the base on the last ARMY think (0: no threat), kept
## by `AiArmy` only when the level's `rebuild_army_percent` is above 0 (AI2d); `AiEconomy` reads it.
var threat_value: int = 0
## What `AiIntel.refresh` fills for `AiArmy` in its own and seen pass (P179; walking is no pass):
## the own Headquarters' tile (lowest id), own buildings (centres in milli-tiles), own combat units
## but the scout type and the aircraft (P250: they join no ground squad until P251 orders them),
## and seen enemy combat units; ids ascending, rebuilt every ARMY slot. Bounds:
## `building_cap`, `unit_cap`, and for `seen_unit_id` (players - 1) x `unit_cap`.
var home_x: int = NONE
var home_y: int = NONE
var site_id: PackedInt32Array = PackedInt32Array()
var site_x: PackedInt32Array = PackedInt32Array()
var site_y: PackedInt32Array = PackedInt32Array()
var unit_id: PackedInt32Array = PackedInt32Array()
var seen_unit_id: PackedInt32Array = PackedInt32Array()
## Also filled by `refresh` (P179b): the hp of each unit of `unit_id` now (same order), and the seen
## enemy buildings' ids (at most (players - 1) x `building_cap`).
var unit_hp: PackedInt32Array = PackedInt32Array()
var seen_site_id: PackedInt32Array = PackedInt32Array()
## Filled by `AiIntel.run` for `AiStrikes` (P181) in its passes over the own and the seen rows, so
## as fresh as the INTEL slot's view: every own row that is not a building, and every seen enemy row
## that is neither a building nor a combat unit (the tankers); ids ascending, at most `unit_cap` and
## (players - 1) times `unit_cap`.
var own_mobile_id: PackedInt32Array = PackedInt32Array()
var seen_mobile_id: PackedInt32Array = PackedInt32Array()
## The sector grid `AiIntel` last used, for a reader that maps a point to its sector: tiles per side
## and sectors per row (0 before the first intel call).
var sector_side: int = 0
var sector_cols: int = 0
## Strikes: the wave count the Dusk Array last fired for (0: none; the first wave makes it 1).
var strike_wave: int = 0
## The hp each own unit had at the last ARMY slot ("hit by something unseen"), ids ascending. A unit
## whose squad's shift was not sent keeps its older value, so the hit is found again.
var hp_id: PackedInt32Array = PackedInt32Array()
var hp_value: PackedInt32Array = PackedInt32Array()
## Hard's unit control (P180b): the own units that stepped back on their own and are still under
## `unit_retreat_hp_percent` (ids ascending, at most `unit_cap`). They are left out of wave launches
## and joins only; they still take the defence, the focus, the return, the shift order and the
## all-in. The sim has no healing, so a unit stays listed until it dies.
var withdrawn_id: PackedInt32Array = PackedInt32Array()
## The live flow-cache keys of the AI's orders (ADR 0030 section 4): goal cell in tiles and move
## class, at most `goal_keys_max`, and who uses each: a mask of `1 << Owner` bits (AiArmy writes
## STAGING and ARMY and clears the SCOUT, REPAIR and MINE bits when the cap is full, AiIntel writes
## SCOUT, AiRepair writes REPAIR: the repair building's tile, only while a sent vehicle moves, and
## AiMines writes MINE: the goal of the layer last ordered, only while a layer moves). The army
## goal is one cell at a time: AiArmy releases its key before it adds the next. The scout's key is
## added only while the army goal is free or single-class.
var goal_x: PackedInt32Array = PackedInt32Array()
var goal_y: PackedInt32Array = PackedInt32Array()
var goal_class: PackedInt32Array = PackedInt32Array()
var goal_owner: PackedInt32Array = PackedInt32Array()
## The static relief facts (ADR 0055 section 11, P683), built once from the first view that knows
## the own Headquarters (`OpponentAi.think`); null until then, and inactive on a flat map, where no
## manager reads them. Packed arrays and ints only, no World.
var relief: ReliefFacts = null
## The wave's climb (`AiArmy`): the mouth it stages at while it gathers at the foot (NONE: it is not
## staging) and the plateau it has gathered for and climbs (NONE: none). Both NONE at a launch.
var wave_stage: int = NONE
var wave_climbed: int = NONE
## The tick the staged wave's first unit came within `AiAssembly.reach_tiles` of the foot (NONE:
## none yet, or not staging), from which the climb's timeout counts (`AiAssembly.released_at`).
var stage_arrived: int = NONE
## The wave's assembly (`AiAssembly`, AI2a): the point it is sent to first (tiles), the launch
## tick (NONE: not assembling) and the tick its first unit came within the reach of the point (NONE:
## none yet), from which the timeout counts.
var assembly_x: int = NONE
var assembly_y: int = NONE
var assembly_tick: int = NONE
var assembly_arrived: int = NONE
## The wave's press (`AiPress`, AI2a): the enemy value counted as killed since the launch, 1 once
## the press held off a pull-back of this wave, and the rows watched at the last ARMY think
## (`watch_tick`; NONE: none yet): the first `watch_count` entries of the lists below (id, type,
## point in milli-tiles and value), which keep their size and are reused.
var wave_killed_value: int = 0
var wave_held: int = 0
var watch_tick: int = NONE
var watch_count: int = 0
var watch_id: PackedInt32Array = PackedInt32Array()
var watch_type: PackedInt32Array = PackedInt32Array()
var watch_x: PackedInt32Array = PackedInt32Array()
var watch_y: PackedInt32Array = PackedInt32Array()
var watch_value: PackedInt32Array = PackedInt32Array()
## The building the wave's siege attacks (`AiSiege`, AI2b; NONE: none).
var siege_target: int = NONE
## The tick the siege last sent its close-out finish (`AiSiege`, M1; NONE: not for this target).
var siege_finish_tick: int = NONE
## Per ramp of `relief`, the tick the scout was last sent to its top (NONE: never), sized on first
## use (`AiIntel`).
var top_picked: PackedInt32Array = PackedInt32Array()
## Economy: where the placement spiral resumes (a slot index) and the staging point of the order it
## belongs to ((NONE, NONE): the plain spiral).
var spiral_resume: int = 0
var spiral_for_x: int = NONE
var spiral_for_y: int = NONE


## A memory with the caps of `def`, every field at its "none" value.
static func create(def: OpponentDef) -> AiMemory:
	var memory: AiMemory = AiMemory.new()
	memory.squads_max = def.squads_max
	memory.sectors_max = def.sectors_max
	memory.goal_keys_max = def.goal_keys_max
	memory.squad_role.resize(memory.squads_max)
	memory.squad_state.resize(memory.squads_max)
	memory.squad_goal_x.resize(memory.squads_max)
	memory.squad_goal_y.resize(memory.squads_max)
	memory.squad_launch_value.resize(memory.squads_max)
	memory.squad_role.fill(NONE)
	memory.squad_goal_x.fill(NONE)
	memory.squad_goal_y.fill(NONE)
	memory.squad_focus.resize(memory.squads_max)
	memory.squad_focus.fill(NONE)
	memory.sector_own.resize(memory.sectors_max)
	memory.sector_enemy.resize(memory.sectors_max)
	memory.scout_picked.resize(memory.sectors_max)
	memory.scout_picked.fill(NONE)
	memory.search_skipped.resize(memory.sectors_max)
	memory.search_done.resize(memory.sectors_max)
	memory.search_swept.resize(memory.sectors_max)
	return memory


## The move class of the type `type`: the type's own (P295; a wheeled unit keys WHEELED), else its
## tab's (vehicles tracked, the rest on foot) for a view with no class column.
static func class_of(view: PlayerView, type: int) -> int:
	if type >= 0 and type < view.type_move_class.size():
		var own: int = view.type_move_class[type]
		if own == FOOT or own == WHEELED or own == TRACKED:
			return own
	var tab: int = view.type_tab[type] if type >= 0 and type < view.type_tab.size() else -1
	return TRACKED if tab == PlayerView.Tab.VEHICLES else FOOT


## The partner of `tile` under the map's own symmetry (`PlayerView.map_symmetry`) on a map of `cols`
## x `rows` tiles: the point mirror for a half turn, (column, row) to (row, column) for a transpose
## (ADR 0055 section 8; a map that is not square has no transpose, so it keeps the point mirror).
## On the anti-diagonal, where the starts lie, the two agree.
static func mirror(
	tile: Vector2i, cols: int, rows: int, symmetry: int = MapRelief.SYM_HALF_TURN
) -> Vector2i:
	if symmetry == MapRelief.SYM_TRANSPOSE and cols == rows:
		return Vector2i(tile.y, tile.x)
	return Vector2i(cols - 1 - tile.x, rows - 1 - tile.y)


## Whether the map has relief the managers must read (`relief` built and active).
func relief_on() -> bool:
	return relief != null and relief.active


func has_staging() -> bool:
	return staging_x != NONE and staging_y != NONE


func has_base_estimate() -> bool:
	return base_x != NONE and base_y != NONE


## The number of live goal keys.
func goal_keys() -> int:
	return goal_x.size()


## Adds `owner`'s bit to the key (tile, move class), making the key when it is not live; a key two
## owners use keeps both bits. False when the key is new and the cap is reached.
func add_goal_key(x: int, y: int, move_class: int, owner: int) -> bool:
	for at: int in goal_x.size():
		if goal_x[at] == x and goal_y[at] == y and goal_class[at] == move_class:
			goal_owner[at] |= 1 << owner
			return true
	if goal_x.size() >= goal_keys_max:
		return false
	goal_x.append(x)
	goal_y.append(y)
	goal_class.append(move_class)
	goal_owner.append(1 << owner)
	return true


## Clears `owner`'s bit of the key at index `key` (0 to `goal_keys() - 1`) and removes the key,
## in every parallel array and keeping the later keys' order, only when no owner is left.
func release_goal_key(key: int, owner: int) -> void:
	if key < 0 or key >= goal_x.size():
		return
	goal_owner[key] &= ~(1 << owner)
	if goal_owner[key] != 0:
		return
	goal_x.remove_at(key)
	goal_y.remove_at(key)
	goal_class.remove_at(key)
	goal_owner.remove_at(key)


## How many live keys `owner` uses.
func goal_keys_of(owner: int) -> int:
	var found: int = 0
	for mask: int in goal_owner:
		if mask & (1 << owner) != 0:
			found += 1
	return found


## The keys that fit under the cap once the keys that only `owner` uses are released.
func goal_room(owner: int) -> int:
	var live: int = goal_x.size()
	for mask: int in goal_owner:
		if mask == 1 << owner:
			live -= 1
	return goal_keys_max - live


## The army's keys win a full cache: the scout's key gives way, then the repair building's, then
## the minelayer's, each only when its release makes room and only while the cache is still full
## (`AiArmy._hold`).
func yield_keys() -> void:
	for owner: int in [Owner.SCOUT, Owner.REPAIR, Owner.MINE]:
		if goal_x.size() < goal_keys_max:
			return
		if goal_room(owner) > 0:
			release_owner(owner)


## Clears `owner`'s bit of every key it uses (a key no one else uses goes).
func release_owner(owner: int) -> void:
	for at: int in range(goal_x.size() - 1, -1, -1):
		if goal_owner[at] & (1 << owner) != 0:
			release_goal_key(at, owner)


## The live keys, copied, for `goal_restore` (an order that cannot be sent in full puts them back).
func goal_snapshot() -> Array[PackedInt32Array]:
	return [goal_x.duplicate(), goal_y.duplicate(), goal_class.duplicate(), goal_owner.duplicate()]


func goal_restore(snapshot: Array[PackedInt32Array]) -> void:
	goal_x = snapshot[0]
	goal_y = snapshot[1]
	goal_class = snapshot[2]
	goal_owner = snapshot[3]


func clear_goal_keys() -> void:
	goal_x.clear()
	goal_y.clear()
	goal_class.clear()
	goal_owner.clear()


## Whether `count` more Commands fit in this think's budget.
func can_send(count: int = 1) -> bool:
	return commands_left >= count


## Takes `count` (not negative) Commands off the budget; an overspend leaves 0, never less.
func spent(count: int = 1) -> void:
	assert(count >= 0)
	commands_left = maxi(commands_left - count, 0)
