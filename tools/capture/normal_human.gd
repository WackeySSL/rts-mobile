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
	var o: Dictionary = {"p": "card42", "human": "fossil", "seed": "2201", "ticks": "27000", "map": "kestrel_flats", "lvl": "normal", "ref2": "0", "tk": "0"}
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
	WorldLoad.set_income(world, 1, p[0])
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
	var def: OpponentDef = Rig.def_of(o.human).duplicate()
	if p[8] == 1:
		def.role_weights = PackedInt32Array([60, 20, 20, 0, 35, 30, 25, 10, 20, 25, 35, 20])
		def.queue_target = 4
	var foe_def: OpponentDef = Rig.def_of("renew" if o.human == "fossil" else "fossil").duplicate()
	if int(o.ref2) == 1:
		var orders: Array[AiBuildOrderDef] = foe_def.build_orders.duplicate()
		var order: AiBuildOrderDef = orders[1].duplicate()
		var steps: Array[StringName] = order.steps.duplicate()
		steps.insert(5, steps[1])
		order.steps = steps
		orders[1] = order
		foe_def.build_orders = orders
	var human: OpponentAi = OpponentAi.create(def, me, 1, DetRandom.create(seed, DetRandom.STREAM_AI_BASE + 1))
	var foe: OpponentAi = OpponentAi.create(foe_def, level, 2, DetRandom.create(seed, DetRandom.STREAM_AI_BASE + 2))
	foe.adapt_target = 1
	var cs: Array[AiController] = [human, foe]
	var loop: MatchLoop = Smoke.loop_of(world, seed, path)
	var r: Dictionary = {"arg": arg, "hit": 0, "wave1": 0, "peak": 0, "s": [], "me830": -1, "mehar": -1, "tdead": 0, "capped": 0, "dry": 0, "zero": 0, "second": 0}
	var tankers: int = 0
	var seen_why: PackedInt32Array = foe.production.why.duplicate()
	while world.tick < int(o.ticks) and world.match_end_tick == 0:
		if world.tick == int(o.tk) and world.tick > 0:
			for row: int in world.unit_count():
				if world.owner[row] == 2 and world.type_harvest[world.type_index[row]] > 0:
					world.hp[row] = 0
		var sent: Array[Command] = []
		AiDriver.think_all(world, cs, sent)
		loop.step(world, sent)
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
				r.zero = world.tick if r.zero == 0 else r.zero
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
		if world.tick == 7770:
			r.me830 = world.stat_built[1]
			r.mehar = world.stat_harvested[1]
			r.foebuilt = world.stat_built[2]
			r.foehar = world.stat_harvested[2]
	r.winner = world.winner if world.match_end_tick > 0 else 0
	r.tick = world.tick
	r.waves = foe.army.waves
	r.hwaves = human.army.waves
	for key: String in ["built", "lost_units", "lost_buildings", "harvested"]:
		var stat: PackedInt32Array = world.get("stat_" + key)
		r["me_" + key] = stat[1]
		r["foe_" + key] = stat[2]
	print("E " + JSON.stringify(r))
