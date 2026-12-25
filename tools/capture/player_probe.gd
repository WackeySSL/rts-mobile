extends Node
## TEMPORARY, claude/r262-measure only: a scripted player (seat 1, row 268's) against a Skirmish level on the maps Skirmish plays.
## args joined by commas: p, human=fossil|renew, map=gen-<landscape>-<size>, lvl, seed, ticks, v=<variant as in side_probe.gd>.
const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
## income, first attack tick, first strength, growth %, wave cap, wave jitter, retreat %, ratio %, infantry weights?,
## focus fire, refineries, harvesters each, factories.
const PLAYERS: Dictionary = {
	"strong": [100, 12600, 8000, 10, 0, 900, 25, 350, 0, 1, 2, 2, 1],
	"weak": [35, 12600, 2500, 10, 0, 900, 25, 350, 0, 1, 2, 2, 1],
	"home": [35, 1000000, 2500, 10, 0, 0, 25, 350, 0, 0, 1, 1, 1],
	"mid": [67, 12600, 5000, 10, 0, 900, 25, 350, 0, 1, 2, 2, 1],
	"rush": [100, 3000, 1200, 5, 0, 0, 0, 0, 1, 1, 2, 2, 1],
}
var _held: Array[Resource] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_play(arg)
	get_tree().quit()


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


func _change(variant: String, level: String) -> void:
	if variant == "base":
		return
	for part: String in variant.split("+"):
		var key: String = part.get_slice(":", 0)
		var value: String = part.get_slice(":", 1)
		if key.begins_with("order/"):
			var tier: String = {"easy": "weak", "normal": "standard", "hard": "strong"}[level]
			var order: AiBuildOrderDef = load(
				"res://data/ai/build_orders/%s_%s.tres" % [key.substr(6), tier]
			)
			var steps: Array[StringName] = []
			for step: String in value.split(";"):
				steps.append(StringName(step))
			order.steps = steps
			_held.append(order)
			continue
		var path: String = "res://data/units/%s.tres" % key.get_slice(".", 0)
		var field: String = key.get_slice(".", 1)
		if key.begins_with("w/"):
			path = "res://data/weapons/%s.tres" % key.substr(2).get_slice(".", 0)
		elif key.begins_with("ai/"):
			path = "res://data/ai/difficulty/%s.tres" % level
			field = key.substr(3)
		var def: Resource = load(path)
		assert(def != null and field in def, "no " + key)
		if def == null or not field in def:
			push_error("SCRIPT ERROR no such setting " + key)
			get_tree().quit(1)
			return
		def.set(field, int(value))
		_held.append(def)
	print("changed ", variant)


func _play(arg: String) -> void:
	var o: Dictionary = {"p": "mid", "human": "fossil", "seed": "3101", "ticks": "27000", "map": "gen-kestrel-56", "lvl": "normal", "v": "base"}
	for part: String in arg.split(","):
		o[part.get_slice("=", 0)] = part.get_slice("=", 1)
	_change(o.v, o.lvl)
	var p: Array = PLAYERS[o.p]
	var seed: int = int(o.seed)
	var setup: Dictionary = Smoke.start(
		seed,
		"derrick" if o.human == "fossil" else "lumen",
		[o.lvl, o.lvl] as Array[String],
		"kestrel",
		String(o.map).get_slice("-", 1),
		int(String(o.map).get_slice("-", 2))
	)
	if setup.is_empty():
		print("E " + JSON.stringify({"arg": arg, "refused": 1}))
		return
	var world: World = setup.world
	assert(setup.seats[0].faction == o.human)
	var level: AiDifficultyDef = Rig.level_of(o.lvl).duplicate()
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
	if o.p == "home":  # The weak player of tests/ai/test_ai_weak_player.gd, who never attacks.
		me = Rig.level_of("easy").duplicate()
		me.adapt_army_percent = 0
		me.wave_first_tick = 1000000
		me.all_in_tick = 0
	var def: OpponentDef = Rig.def_of(o.human).duplicate()
	if p[8] == 1:
		def.role_weights = PackedInt32Array([60, 20, 20, 0, 35, 30, 25, 10, 20, 25, 35, 20])
		def.queue_target = 4
	if o.p == "rush":
		def.role_weights = PackedInt32Array([65, 30, 5, 0, 35, 30, 25, 10, 20, 25, 35, 20])
		_order(def, 0, func(steps: Array[StringName]) -> Array[StringName]: return steps.slice(0, 3))
		me.hold_order_only = 1
		me.defences_max = 2
	var foe_def: OpponentDef = Rig.def_of("renew" if o.human == "fossil" else "fossil")
	var human: OpponentAi = OpponentAi.create(def, me, 1, DetRandom.create(seed, DetRandom.STREAM_AI_BASE + 1))
	var foe: OpponentAi = OpponentAi.create(foe_def, level, 2, DetRandom.create(seed, DetRandom.STREAM_AI_BASE + 2))
	foe.adapt_target = 1
	var cs: Array[AiController] = [human, foe]
	var batch: AiBatch = AiBatch.new()
	var loop: MatchLoop = setup.loop
	var r: Dictionary = {
		"arg": arg, "impl": Smoke.impl_name(), "defs": world.defs_hash(), "crushers": Array(world.type_crush_damage).max(),
		"seat1": setup.seats[0].faction, "t": []
	}
	while world.tick < int(o.ticks) and world.match_end_tick == 0:
		var sent: Array[Command] = []
		AiDriver.lagged_tick(world, cs, sent, batch)
		if o.p == "rush" and world.tick % 15 == 0 and human.army.waves > 0:
			_raid(world, sent)
		loop.step(world, sent)
		if world.tick % 900 == 0:
			r.t.append([SideStrength.of(world, 1).army_value, SideStrength.of(world, 2).army_value, world.stat_harvested[1], world.stat_harvested[2]])
	r.winner = world.winner if world.match_end_tick > 0 else 0
	r.tick = world.tick
	r.hash = world.state_hash()
	print("E " + JSON.stringify(r))
