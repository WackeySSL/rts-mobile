extends Node
## args: key=value: human=fossil|renew income seed levels: army= def= wave= (overrides of Easy), out one line
const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const Impls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_play(arg)
	get_tree().quit()
func _play(arg: String) -> void:
	var o: Dictionary = {"human": "fossil", "income": "100", "seed": "3", "army": "70", "def": "50", "wave": "5000", "ticks": "27000", "ref": "2", "fac": "1", "go": "9000", "size": "6000"}
	for part: String in arg.split(","):
		o[part.get_slice("=", 0)] = part.get_slice("=", 1)
	var path: String = "res://data/scenarios/skirmish_kestrel_flats%s.tres" % ("" if o.human == "fossil" else "_mirrored")
	var seed: int = int(o.seed)
	var world: World = Smoke.world_of(seed, path)
	var refused: String = str(Impls.use(world, Impls.Impl.NATIVE))
	if refused != "[]" and refused != "":
		push_error("no native sim: " + refused)
		return
	WorldLoad.set_income(world, 1, int(o.income))
	var me: AiDifficultyDef = Rig.level_of("easy").duplicate()
	me.adapt_army_percent = 0
	me.reaction_ticks = 30
	me.commands_per_think_max = 8
	me.refineries_max = int(o.ref)
	me.harvesters_per_refinery = 2
	me.factories_max = int(o.fac)
	me.defences_max = 4
	me.focus_fire = 1
	me.wave_first_tick = int(o.go)
	me.wave_jitter_ticks = 900
	me.wave_first_strength = int(o.size)
	me.wave_max_value = 0
	me.retreat_percent = 25
	me.retreat_ratio_percent = 350
	var human: OpponentAi = OpponentAi.create(Rig.def_of(o.human), me, 1, DetRandom.create(seed, DetRandom.STREAM_AI_BASE + 1))
	var easy: AiDifficultyDef = Rig.level_of("easy").duplicate()
	easy.adapt_army_percent = int(o.army)
	easy.adapt_defence_percent = int(o.def)
	easy.wave_max_value = int(o.wave)
	var foe: OpponentAi = OpponentAi.create(Rig.def_of("renew" if o.human == "fossil" else "fossil"), easy, 2, DetRandom.create(seed, DetRandom.STREAM_AI_BASE + 2))
	foe.adapt_target = 1
	var cs: Array[AiController] = [human, foe]
	var loop: MatchLoop = AiRig.loop_of(world, seed)
	var at: Array[String] = []
	var waves: Array[String] = []
	var last: int = 0
	while world.tick < int(o.ticks) and world.match_end_tick == 0:
		var sent: Array[Command] = []
		AiDriver.think_all(world, cs, sent)
		loop.step(world, sent)
		var now: int = foe.army.waves
		if now != last:
			waves.append("%d:%d" % [world.tick, foe.memory.squad_launch_value[AiArmy.WAVE]])
			last = now
		if [5400, 10800, 13500].has(world.tick):
			var a: SideStrength = SideStrength.of(world, 1)
			at.append("%d me %d+%d easy %d cap %d" % [world.tick, a.army_value, a.defence_value, SideStrength.of(world, 2).army_value, foe.production.adapt_cap])
	print("E %s | winner %d tick %d | built %s lost %s bld %s harv %s | %s | waves %s" % [arg, world.winner, world.tick, world.stat_built, world.stat_lost_units, world.stat_lost_buildings, world.stat_harvested, "; ".join(at), " ".join(waves)])
