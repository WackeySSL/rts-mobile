extends Node
## TEMPORARY, claude/r278-measure only: a scripted player (seat 1) against a Skirmish level (seat 2), row 278.
## args, key=value joined by commas: p, human=fossil|renew, map=kestrel_flats|heron_fords, lvl, seed, ticks,
## tk=N (its harvesters die at tick N, a perfect raid; no other effect), ref2=1 (a second refinery right after the vehicle factory) and any int field of AiDifficultyDef.
const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const Impls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
## income, first attack tick, first strength, growth %, wave cap, wave jitter, retreat %, ratio %, infantry weights?,
## focus fire, refineries, harvesters each, factories. "strong" and "weak" are row 268's and 276's.
const PLAYERS: Dictionary = {
	"strong": [100, 12600, 8000, 10, 0, 900, 25, 350, 0, 1, 2, 2, 1],
	"weak": [35, 12600, 2500, 10, 0, 900, 25, 350, 0, 1, 2, 2, 1],
	"card": [100, 9000, 4000, 10, 5000, 150, 0, 0, 1, 0, 2, 2, 1],
	"card2": [100, 7200, 2500, 5, 3000, 150, 0, 0, 1, 0, 2, 2, 1],
	"peer": [100, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
	"home": [35, 1000000, 2500, 10, 0, 0, 25, 350, 0, 0, 1, 1, 1],
	"mid": [67, 12600, 5000, 10, 0, 900, 25, 350, 0, 1, 2, 2, 1],
	"rush": [100, 3000, 1200, 5, 0, 0, 0, 0, 1, 1, 2, 2, 1],
	"early4": [100, 3600, 600, 10, 0, 150, 0, 0, 1, 1, 2, 2, 1],
	"early5": [100, 4200, 1500, 10, 0, 150, 0, 0, 1, 1, 2, 2, 1],
	"early6": [100, 4800, 2500, 10, 0, 150, 0, 0, 1, 1, 2, 2, 1],
	"card33": [100, 5700, 4500, 10, 0, 300, 0, 0, 1, 1, 3, 3, 1],
	"card42": [100, 5700, 4500, 10, 0, 300, 0, 0, 1, 1, 4, 2, 1],
	"card43": [100, 5700, 4500, 10, 0, 300, 0, 0, 1, 1, 4, 3, 1],
}
const SAMPLES: Array[int] = [2700, 3600, 4500, 5400, 6300, 7200]


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_play(arg)
	get_tree().quit()


## One side's own state, for row 284: army value, credits, harvesters, refineries, producers of
## structures, infantry and vehicles, complete buildings, sites, refineries or harvesters queued, buildings lost.
func _state(world: World, player: int) -> Array[int]:
	var out: Array[int] = [SideStrength.of(world, player).army_value, world.credits[player], 0, 0, 0, 0, 0, 0, 0, 0, world.stat_lost_buildings[player]]
	for row: int in world.unit_count():
		if world.owner[row] != player or world.hp[row] <= 0:
			continue
		var type: int = world.type_index[row]
		if world.type_foot_w[type] <= 0:
			out[2] += 1 if world.type_harvest[type] > 0 else 0
			continue
		if world.build_left[row] != 0:
			out[8] += 1
			continue
		out[7] += 1
		out[3] += 1 if str(world.type_ids[type]).ends_with("refinery") else 0
		var tab: int = world.type_produces[type]
		if tab >= 0 and tab <= 2:
			out[4 + tab] += 1
	for tab: int in World.TABS:
		var at: int = player * World.TABS + tab
		for slot: int in world.queue_count[at]:
			var type: int = world.queue_type[at * world.queue_slots + slot]
			out[9] += 1 if world.type_harvest[type] > 0 or str(world.type_ids[type]).ends_with("refinery") else 0
	return out


func _order(def: OpponentDef, tier: int, change: Callable) -> void:
	var orders: Array[AiBuildOrderDef] = def.build_orders.duplicate()
	var order: AiBuildOrderDef = orders[tier].duplicate()
	order.steps = change.call(order.steps)
	orders[tier] = order
	def.build_orders = orders


## Every combat unit of player 1 within 12 tiles of a harvester of player 2 attacks the nearest one.
func _raid(world: World, sent: Array[Command]) -> void:
	var tankers: Array[int] = []
	for row: int in world.unit_count():
		if world.owner[row] == 2 and world.hp[row] > 0 and world.type_harvest[world.type_index[row]] > 0:
			tankers.append(row)
	var groups: Dictionary = {}
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if world.owner[row] != 1 or world.type_speed[type] <= 0 or world.type_weapon[type] < 0:
			continue
		var best: int = -1
		var near: int = 12000 * 12000
		for tanker: int in tankers:
			var dx: int = world.pos_x[tanker] - world.pos_x[row]
			var dy: int = world.pos_y[tanker] - world.pos_y[row]
			if dx * dx + dy * dy < near:
				near = dx * dx + dy * dy
				best = world.unit_id[tanker]
		if best >= 0:
			if not groups.has(best):
				groups[best] = PackedInt32Array()
			groups[best].append(world.unit_id[row])
	for target: int in groups:
		sent.append(Command.attack(1, groups[target], target))


## The stand-in for the AI rule "no harvester and no money for one": one step a call. Cancels queued
## items (whole refund) but never a refinery, a factory or a harvester, then sells the radar and defences.
func _sell(world: World, sent: Array[Command], need: int) -> int:
	var factory: bool = _census(world, 2).fac > 0
	if need == 1200 and not factory:
		return 0
	for tab: int in World.TABS:
		var at: int = 2 * World.TABS + tab
		for slot: int in range(world.queue_count[at] - 1, -1, -1):
			var type: int = world.queue_type[at * world.queue_slots + slot]
			var id: String = str(world.type_ids[type])
			if world.type_harvest[type] > 0 or id.ends_with("refinery"):
				return 0
			if not id.ends_with("factory"):
				sent.append(Command.cancel(2, tab, slot))
				return 1
	for pass_no: int in 2:
		for row: int in world.unit_count():
			var type: int = world.type_index[row]
			if world.owner[row] != 2 or world.hp[row] <= 0 or world.type_foot_w[type] <= 0 or world.build_left[row] != 0:
				continue
			var id: String = str(world.type_ids[type])
			if (pass_no == 0 and id.ends_with("radar")) or (pass_no == 1 and world.type_weapon[type] >= 0):
				sent.append(Command.sell(2, world.unit_id[row]))
				return 1
	return 0


func _census(world: World, player: int) -> Dictionary:
	var c: Dictionary = {"tank": 0, "ref": 0, "fac": 0, "bld": 0}
	for row: int in world.unit_count():
		if world.owner[row] != player or world.hp[row] <= 0:
			continue
		var type: int = world.type_index[row]
		if world.type_harvest[type] > 0:
			c.tank += 1
		if world.type_foot_w[type] > 0 and world.build_left[row] == 0:
			c.bld += 1
			var id: String = str(world.type_ids[type])
			c.ref += 1 if id.ends_with("refinery") else 0
			c.fac += 1 if id.ends_with("factory") else 0
	return c


func _play(arg: String) -> void:
	var o: Dictionary = {"p": "card42", "human": "fossil", "seed": "2201", "ticks": "27000", "map": "kestrel_flats", "lvl": "normal", "ref2": "0", "tk": "0", "lag": "1", "pert": "0", "sell": "0", "rk": "0", "ord": ""}
	for part: String in arg.split(","):
		o[part.get_slice("=", 0)] = part.get_slice("=", 1)
	var p: Array = PLAYERS[o.p]
	var path: String = "res://data/scenarios/skirmish_%s%s.tres" % [o.map, "" if o.human == "fossil" else "_mirrored"]
	var seed: int = int(o.seed)
	var world: World = Smoke.world_of(seed, path)
	var refused: String = str(Impls.use(world, Impls.Impl.NATIVE))
	if refused != "[]" and refused != "":
		push_error("no native sim: " + refused)
		return
	var level: AiDifficultyDef = Rig.level_of(o.lvl).duplicate()
	for key: String in o:
		if key in level:
			level.set(key, int(o[key]))
	WorldLoad.set_income(world, 1, level.income_percent if o.p == "peer" else p[0])
	WorldLoad.set_income(world, 2, level.income_percent)
	var me: AiDifficultyDef = Rig.level_of("easy").duplicate()
	me.adapt_army_percent = 0
	me.reaction_ticks = 30
	me.commands_per_think_max = 8
	me.wave_first_tick = p[1]
	me.wave_first_strength = p[2]
	me.wave_growth_percent = p[3]
	me.wave_max_value = p[4]
	me.wave_jitter_ticks = p[5]
	me.retreat_percent = p[6]
	me.retreat_ratio_percent = p[7]
	me.focus_fire = p[9]
	me.refineries_max = p[10]
	me.harvesters_per_refinery = p[11]
	me.factories_max = p[12]
	me.defences_max = 4
	if o.p == "home":  # The weak player of tests/ai/test_ai_weak_player.gd, who never attacks.
		me = Rig.level_of("easy").duplicate()
		me.adapt_army_percent = 0
		me.wave_first_tick = 1000000
		me.all_in_tick = 0
	if o.p == "peer":  # The same level on both sides, as in the gate: no scripted player.
		me = level.duplicate()
	var def: OpponentDef = Rig.def_of(o.human).duplicate()
	if p[8] == 1:
		def.role_weights = PackedInt32Array([60, 20, 20, 0, 35, 30, 25, 10, 20, 25, 35, 20])
		def.queue_target = 4
	if str(o.p) in ["card", "card2"]:  # Row 276's players and their mix.
		def.role_weights = PackedInt32Array([55, 30, 15, 0, 35, 30, 25, 10, 20, 25, 35, 20])
	if o.p == "rush":
		def.role_weights = PackedInt32Array([65, 30, 5, 0, 35, 30, 25, 10, 20, 25, 35, 20])
		_order(def, 0, func(steps: Array[StringName]) -> Array[StringName]: return steps.slice(0, 3))
		me.hold_order_only = 1
		me.defences_max = 2
	var foe_def: OpponentDef = Rig.def_of("renew" if o.human == "fossil" else "fossil").duplicate()
	if o.ord == "def":
		_order(foe_def, 1, func(t: Array[StringName]) -> Array[StringName]: return [t[0], t[1], t[2], t[6], t[3], t[4], t[5], t[7], t[8]] as Array[StringName])
	if o.ord == "short":
		_order(foe_def, 1, func(t: Array[StringName]) -> Array[StringName]: return [t[0], t[1], t[2], t[3], t[4], t[6]] as Array[StringName])
		level.hold_order_only = 1
	if int(o.ref2) == 1:
		_order(foe_def, 1, func(t: Array[StringName]) -> Array[StringName]: return [t[0], t[1], t[2], t[3], t[4], t[1], t[5], t[6], t[7], t[8]] as Array[StringName])
	var human: OpponentAi = OpponentAi.create(def, me, 1, DetRandom.create(seed, DetRandom.STREAM_AI_BASE + 1))
	var foe: OpponentAi = OpponentAi.create(foe_def, level, 2, DetRandom.create(seed, DetRandom.STREAM_AI_BASE + 2))
	foe.adapt_target = 0 if o.p == "peer" else 1
	var cs: Array[AiController] = [human, foe]
	var batch: AiBatch = AiBatch.new()
	for player: int in [1, 2]:  # pert=N: both sides start with N credits more, a change that favours nobody.
		world.credits[player] += int(o.pert)
	var loop: MatchLoop = Smoke.loop_of(world, seed, path)
	var r: Dictionary = {"arg": arg, "hit": 0, "wave1": 0, "peak": 0, "s": [], "w": [], "mw": [], "t": [], "q": [], "me830": -1, "mehar": -1, "tdead": 0, "capped": 0, "dry": 0, "zero": 0, "sold": 0, "bankzero": -1, "raidkills": 0, "second": 0, "crush_tank": [0, 0, 0], "crush_harv": [0, 0, 0], "crush_rocket": 0, "crush_log": []}
	var tankers: int = 0
	var seen_why: PackedInt32Array = foe.production.why.duplicate()
	while world.tick < int(o.ticks) and world.match_end_tick == 0:
		if world.tick == int(o.tk) and world.tick > 0:
			for row: int in world.unit_count():
				var refinery: bool = str(world.type_ids[world.type_index[row]]).ends_with("refinery")
				if world.owner[row] == 2 and (world.type_harvest[world.type_index[row]] > 0 or (int(o.rk) == 1 and refinery)):
					world.hp[row] = 0
		var sent: Array[Command] = []
		if o.lag == "1":  # As the game and the balance run play.
			AiDriver.lagged_tick(world, cs, sent, batch)
		else:
			AiDriver.think_all(world, cs, sent)
		if o.p == "rush" and world.tick % 15 == 0 and human.army.waves > 0:
			_raid(world, sent)
		if int(o.sell) == 1 and world.tick % 15 == 0 and tankers == 0 and r.tdead > 0:
			var need: int = 1200 if _census(world, 2).ref > 0 else 1400
			if world.credits[2] < need:
				r.sold += _sell(world, sent, need)
		loop.step(world, sent)
		for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
			if world.events[at] == World.Event.CRUSHED:
				var by: int = world.index_of(world.events[at + 6])
				var kind: String = "crush_harv" if by >= 0 and world.type_harvest[world.type_index[by]] > 0 else "crush_tank"
				r[kind][world.events[at + 7]] += 1
				r.crush_log.append([world.tick, world.events[at + 7], world.events[at + 6], str(world.type_ids[world.type_index[by]]) if by >= 0 else "dead", str(world.type_ids[world.events[at + 4]])])
				r.crush_rocket += int(str(world.type_ids[world.events[at + 4]]).ends_with("rocket") or str(world.type_ids[world.events[at + 4]]).begins_with("rocket"))
		if foe.army.waves > r.w.size() and r.w.size() < 4:
			r.w.append([world.tick, foe.memory.squad_launch_value[AiArmy.WAVE]])
		if human.army.waves > r.mw.size() and r.mw.size() < 4:
			r.mw.append([world.tick, human.memory.squad_launch_value[AiArmy.WAVE]])
		if world.tick % 150 == 0 and o.has("q"):
			r.q.append(_state(world, 1) + _state(world, 2))
		if world.tick % 900 == 0:
			var one: Dictionary = _census(world, 1)
			var two: Dictionary = _census(world, 2)
			r.t.append([SideStrength.of(world, 1).army_value, SideStrength.of(world, 2).army_value, one.tank, two.tank, one.ref, two.ref, one.bld, two.bld, world.stat_harvested[1], world.stat_harvested[2], world.stat_lost_units[1], world.stat_lost_units[2], world.credits[1], world.credits[2], world.stat_built[1], world.stat_built[2]])
		if r.wave1 == 0 and foe.army.waves > 0:
			r.wave1 = world.tick
		if r.hit == 0 and human.army.waves > 0 and foe.memory.threat_first_tick != AiMemory.NONE:
			r.hit = world.tick
		if world.tick % 15 == 0:
			var c: Dictionary = _census(world, 2)
			r.tdead += maxi(tankers - int(c.tank), 0)
			tankers = c.tank
			if tankers == 0 and r.tdead > 0:
				r.dry += 15
				if r.zero == 0:
					r.zero = world.tick
					r.bankzero = world.credits[2]
			if r.capped == 0 and foe.production.why[2] + foe.production.why[9] > 0:
				r.capped = world.tick
			if r.second == 0 and c.ref >= 2:
				r.second = world.tick
			if world.tick % 150 == 0:
				r.peak = maxi(r.peak, SideStrength.of(world, 2).army_value)
			if world.tick in SAMPLES:
				var now: PackedInt32Array = foe.production.why.duplicate()
				var diff: Array[int] = []
				for at: int in now.size():
					diff.append(now[at] - seen_why[at])
				seen_why = now
				var m: Dictionary = _census(world, 1)
				var mine: SideStrength = SideStrength.of(world, 1)
				r.s.append([
					SideStrength.of(world, 2).army_value, foe.production.adapt_cap, world.credits[2], c.tank, c.ref, c.fac, c.bld,
					world.stat_built[2], world.stat_harvested[2], mine.army_value, m.tank, m.ref, world.stat_built[1], world.stat_harvested[1], diff,
				])
		if world.tick == 5400:
			r.home6 = _census(world, 1).bld
		if world.tick == 13500:
			r.army15 = SideStrength.of(world, 1).army_value
			r.home15 = _census(world, 1).bld
			r.foe15 = SideStrength.of(world, 2).army_value
		if world.tick == 7770:
			r.me830 = world.stat_built[1]
			r.mehar = world.stat_harvested[1]
			r.foebuilt = world.stat_built[2]
			r.foehar = world.stat_harvested[2]
	r.sold += foe.recoverer.cancels + foe.recoverer.sales
	r.winner = world.winner if world.match_end_tick > 0 else 0
	r.tick = world.tick
	r.waves = foe.army.waves
	r.hwaves = human.army.waves
	for key: String in ["built", "lost_units", "lost_buildings", "harvested"]:
		var stat: PackedInt32Array = world.get("stat_" + key)
		r["me_" + key] = stat[1]
		r["foe_" + key] = stat[2]
	print("E " + JSON.stringify(r))
