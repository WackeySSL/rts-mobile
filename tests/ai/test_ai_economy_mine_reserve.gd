extends GdUnitTestSuite
## The economy leaves the credits of the mines the layers are on their way to lay
## (`memory.mine_reserve`, written by `AiMines`): the sim pays a mine at the layer's arrival, so a
## QUEUE paid from those credits would be refused. They join `reserve_credits` for production.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const FactionRig: GDScript = preload("res://tests/ai/support/faction_rig.gd")

const MINE_PRICE: int = 60


func test_the_economy_leaves_the_price_of_the_lays_on_their_way() -> void:
	var world: World = FactionRig.start("fossil", "renew")
	Power.run(world)
	var plant: int = world.type_cost[world.type_ids.find(&"power_plant")]
	world.credits[1] = plant + MINE_PRICE - 1
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), Rig.level_of("normal"), 1)
	var memory: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	assert_array(_queued(economy, memory, world)).is_equal([&"power_plant"])
	memory.mine_reserve = MINE_PRICE
	assert_array(_queued(economy, memory, world)).is_empty()
	assert_int(memory.reserve_credits).is_equal(plant + MINE_PRICE)


func _queued(economy: AiEconomy, memory: AiMemory, world: World) -> Array[StringName]:
	memory.commands_left = 99
	var out: Array[Command] = []
	economy.run(
		PlayerView.of(world, 1), memory, DetRandom.create(1, DetRandom.STREAM_AI_BASE + 1), out
	)
	var found: Array[StringName] = []
	for command: Command in out:
		if command.type == Command.Type.QUEUE:
			found.append(world.type_ids[command.payload[0]])
	return found
