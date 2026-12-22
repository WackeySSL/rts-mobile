extends Node
## TEMPORARY, claude/r276-measure only: a scripted player (seat 1) against Skirmish Easy (seat 2), row 276.
## args, key=value joined by commas: p=card|strong|weak human=fossil|renew seed; Easy: inc army wave floor bank gap
const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const Impls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
## income of the player, first attack tick, first strength, growth %, wave cap, wave jitter, retreat %, ratio %,
## infantry weights?, focus fire, refineries, harvesters each, factories
const PLAYERS: Dictionary = {
	"strong": [100, 12600, 8000, 10, 0, 900, 25, 350, 0, 1, 2, 2, 1],
	"card": [100, 9000, 4000, 10, 5000, 150, 0, 0, 1, 0, 2, 2, 1],
	"card2": [100, 7200, 2500, 5, 3000, 150, 0, 0, 1, 0, 2, 2, 1],
	"weak": [35, 12600, 2500, 10, 0, 900, 25, 350, 0, 1, 2, 2, 1],
}


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_play(arg)
	get_tree().quit()


func _play(arg: String) -> void:
	var o: Dictionary = {"p": "card", "human": "fossil", "seed": "2001", "ticks": "27000"}
	for part: String in arg.split(","):
		o[part.get_slice("=", 0)] = part.get_slice("=", 1)
	var p: Array = PLAYERS[o.p]
	var path: String = "res://data/scenarios/skirmish_kestrel_flats%s.tres" % ("" if o.human == "fossil" else "_mirrored")
	var seed: int = int(o.seed)
	var world: World = Smoke.world_of(seed, path)
	var refused: String = str(Impls.use(world, Impls.Impl.NATIVE))
	if refused != "[]" and refused != "":
		push_error("no native sim: " + refused)
		return
	var easy: AiDifficultyDef = Rig.level_of("easy").duplicate()
	easy.income_percent = int(o.get("inc", easy.income_percent))
	easy.adapt_army_percent = int(o.get("army", easy.adapt_army_percent))
	easy.wave_max_value = int(o.get("wave", easy.wave_max_value))
	easy.tanker_reserve = int(o.get("res", easy.tanker_reserve))
	var kills: PackedStringArray = str(o.get("kill", "")).split("/", false)
	WorldLoad.set_income(world, 1, p[0])
	WorldLoad.set_income(world, 2, easy.income_percent)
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
		def.role_weights = PackedInt32Array([55, 30, 15, 0, 35, 30, 25, 10, 20, 25, 35, 20])
		def.queue_target = 4
	var human: OpponentAi = OpponentAi.create(def, me, 1, DetRandom.create(seed, DetRandom.STREAM_AI_BASE + 1))
	var foe: OpponentAi = OpponentAi.create(Rig.def_of("renew" if o.human == "fossil" else "fossil"), easy, 2, DetRandom.create(seed, DetRandom.STREAM_AI_BASE + 2))
	foe.adapt_target = 1
	foe.production.army_gap = int(o.get("gap", 0))
	var cs: Array[AiController] = [human, foe]
	var loop: MatchLoop = AiRig.loop_of(world, seed)
	var r: Dictionary = {"arg": arg, "bank12": -1, "army12": -1, "bld12": -1, "built12": -1, "hit": 0, "bankhit": -1, "builthit": -1, "bankend": 0, "wave1": 0, "peak": 0, "full": 0, "deaths": 0, "back": 0, "dry": 0, "stuck": 0}
	var had: bool = false
	var gone: int = 0
	while world.tick < int(o.ticks) and world.match_end_tick == 0:
		var tankers: int = 0
		var strike: bool = not kills.is_empty() and world.tick >= int(kills[0])
		for row: int in world.unit_count():
			if world.owner[row] == 2 and world.type_harvest[world.type_index[row]] > 0:
				tankers += 1
				if strike:
					world.hp[row] = 0
		if strike and tankers > 0:
			kills.remove_at(0)
		if had and tankers == 0:
			r.deaths += 1
			gone = world.tick
		elif not had and tankers > 0 and r.deaths > 0:
			r.back += 1
		had = tankers > 0
		if not had and r.deaths > 0:
			r.dry += 1
		var sent: Array[Command] = []
		AiDriver.think_all(world, cs, sent)
		loop.step(world, sent)
		if r.wave1 == 0 and foe.army.waves > 0:
			r.wave1 = world.tick
		if r.hit == 0 and human.army.waves > 0 and foe.memory.threat_first_tick != AiMemory.NONE:
			r.hit = world.tick
			r.bankhit = world.credits[2]
			r.builthit = world.stat_built[2]
		if world.tick % 150 == 0:
			r.peak = maxi(r.peak, SideStrength.of(world, 2).army_value)
		if r.full == 0 and world.tick % 15 == 0:
			var sites: int = 0
			for row: int in world.unit_count():
				if world.owner[row] == 2 and world.type_foot_w[world.type_index[row]] > 0:
					sites += 1
			if sites >= 7:
				r.full = world.tick
		if world.tick == 10800:
			r.bank12 = world.credits[2]
			r.army12 = SideStrength.of(world, 2).army_value
			r.built12 = world.stat_built[2]
			r.bld12 = 0
			for row: int in world.unit_count():
				if world.owner[row] == 2 and world.type_foot_w[world.type_index[row]] > 0:
					r.bld12 += 1
	r.winner = world.winner if world.match_end_tick > 0 else 0
	r.tick = world.tick
	r.stuck = world.tick - gone if not had and r.deaths > 0 else 0
	r.bankend = world.credits[2]
	r.waves = foe.army.waves
	r.hwaves = human.army.waves
	for key: String in ["built", "lost_units", "lost_buildings", "harvested"]:
		var stat: PackedInt32Array = world.get("stat_" + key)
		r["me_" + key] = stat[1]
		r["easy_" + key] = stat[2]
	print("E " + JSON.stringify(r))
