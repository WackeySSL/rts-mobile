extends GdUnitTestSuite
## The economy's spend priority (review row AI2d, `AiDifficultyDef.rebuild_army_percent` and
## `hold_order_only`), on hand-built Worlds read through `PlayerView`: a lost support building waits
## for the army under a threat, and only a step of the order keeps its price from production.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const FactionRig: GDScript = preload("res://tests/ai/support/faction_rig.gd")

const RICH: int = 100000


## Only Hard turns the spend priority on; the defaults and the frozen copies keep it off, so Easy,
## Normal and the frozen arena play as before.
func test_only_hard_ships_the_spend_priority() -> void:
	var levels: Array[String] = ["easy", "normal", "hard"]
	var rebuild: Array = levels.map(
		func(l: String) -> int: return Rig.level_of(l).rebuild_army_percent
	)
	var hold: Array = levels.map(func(l: String) -> int: return Rig.level_of(l).hold_order_only)
	assert_array(rebuild).is_equal([0, 0, 100])
	assert_array(hold).is_equal([0, 0, 1])
	assert_int(AiDifficultyDef.new().rebuild_army_percent).is_equal(0)
	assert_int(AiDifficultyDef.new().hold_order_only).is_equal(0)
	for level: String in levels:
		var path: String = "res://data/dev/arena/ai_4b/difficulty/%s.tres" % level
		var frozen: AiDifficultyDef = load(path)
		assert_array([frozen.rebuild_army_percent, frozen.hold_order_only]).is_equal([0, 0])


## AI2d rule (a): with `rebuild_army_percent`, a lost radar or turret is not wanted again while a
## threat stands and the army is worth less than that percent of it; a lost producer or refinery
## is. With the army strong enough, or at the shipped Normal (0), the radar is wanted again.
func test_a_lost_support_building_waits_for_the_army_under_a_threat() -> void:
	var level: AiDifficultyDef = Rig.level_of("normal").duplicate() as AiDifficultyDef
	level.rebuild_army_percent = 100
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), level, 1)
	var memory: AiMemory = _memory("fossil")
	_run(economy, memory, _base(4))  # Every step owned: the most of each type is known.
	memory.threat_value = 5000
	memory.army_value = 1000
	var world: World = _base(4, ["fossil_radar"])
	assert_array(_queued_ids(_run(economy, memory, world), world)).is_empty()
	world = _base(4, ["barracks"])
	assert_array(_queued_ids(_run(economy, memory, world), world)).is_equal(["barracks"])
	world = _base(4, ["refinery"])
	assert_array(_queued_ids(_run(economy, memory, world), world)).contains(["refinery"])
	memory.army_value = 5000
	world = _base(4, ["fossil_radar"])
	assert_array(_queued_ids(_run(economy, memory, world), world)).is_equal(["fossil_radar"])
	memory.army_value = 1000
	memory.threat_value = 0
	assert_array(_queued_ids(_run(economy, memory, world), world)).is_equal(["fossil_radar"])
	memory.threat_value = 5000
	world = _base(4, ["fossil_radar"])
	var shipped: Array[Command] = _run(_economy("fossil", "normal"), memory, world)
	assert_array(_queued_ids(shipped, world)).is_equal(["fossil_radar"])


## AI2d rule (b): with `hold_order_only`, a loop extra the credits cannot pay (a third turret) keeps
## nothing back from production; a step of the order still keeps its price, as at the shipped
## Normal, where the extra keeps its price too.
func test_only_a_step_of_the_order_keeps_its_price_with_hold_order_only() -> void:
	var level: AiDifficultyDef = Rig.level_of("normal").duplicate() as AiDifficultyDef
	level.defences_max = 3
	var world: World = _base(4)
	world.credits[1] = 100
	var memory: AiMemory = _memory("fossil")
	assert_array(_run(AiEconomy.create(Rig.def_of("fossil"), level, 1), memory, world)).is_empty()
	assert_int(memory.reserve_credits).is_equal(_cost(world, "defence_turret"))
	level.hold_order_only = 1
	assert_array(_run(AiEconomy.create(Rig.def_of("fossil"), level, 1), memory, world)).is_empty()
	assert_int(memory.reserve_credits).is_equal(0)
	world = _base(4, ["fossil_radar"])
	world.credits[1] = 100
	assert_array(_run(AiEconomy.create(Rig.def_of("fossil"), level, 1), memory, world)).is_empty()
	assert_int(memory.reserve_credits).is_equal(_cost(world, "fossil_radar"))


## The fossil-against-renew start with the power totals the first tick would give.
func _start() -> World:
	var world: World = FactionRig.start("fossil", "renew")
	Power.run(world)
	return world


## A fossil World whose player 1 owns every building of the Normal order, an extra refinery, and
## `tankers` tankers, minus one of each type in `lacking`, with 100,000 credits.
func _base(tankers: int = 4, lacking: Array = []) -> World:
	var world: World = _start()
	AiRig.explore_all(world)
	world.credits[1] = RICH
	var spots: Array = [
		["power_plant", 10, 2],
		["power_plant", 13, 2],
		["power_plant", 16, 2],
		["refinery", 10, 10],
		["barracks", 2, 2],
		["vehicle_factory", 2, 12],
		["fossil_radar", 22, 2],
		["defence_turret", 22, 8],
		["defence_turret", 22, 12],
		["fossil_strike", 22, 20],
		["refinery", 30, 2],
	]
	var skipped: Array[String] = []
	for row: Array in spots:
		var id: String = row[0]
		if lacking.has(id) and not skipped.has(id):
			skipped.append(id)
			continue
		# The first of a repeated type is the one that stays missing; a lost plant leaves two.
		AiRig.give(world, 1, id, row[1], row[2])
	for at: int in tankers:
		AiRig.add_unit_of(world, 1, "harvester", 12000 + at * 600, 14000)
	Power.run(world)
	return world


func _economy(faction: String, level: String) -> AiEconomy:
	return AiEconomy.create(Rig.def_of(faction), Rig.level_of(level), 1)


func _memory(faction: String) -> AiMemory:
	return AiMemory.create(Rig.def_of(faction))


## One economy run on a fresh view of `world` for player 1; the memory's budget is 99 Commands
## unless `open` is false (the caller set it).
func _run(economy: AiEconomy, memory: AiMemory, world: World, open: bool = true) -> Array[Command]:
	if open:
		memory.commands_left = 99
	var out: Array[Command] = []
	economy.run(
		PlayerView.of(world, 1), memory, DetRandom.create(1, DetRandom.STREAM_AI_BASE + 1), out
	)
	return out


## The type ids of the QUEUE commands in `sent`, in order.
func _queued_ids(sent: Array[Command], world: World) -> Array[String]:
	var found: Array[String] = []
	for command: Command in sent:
		if command.type == Command.Type.QUEUE:
			found.append(String(world.type_ids[command.payload[0]]))
	return found


## The price of the type `id` in `world`.
func _cost(world: World, id: String) -> int:
	return world.type_cost[AiRig.type_of(world, id)]
