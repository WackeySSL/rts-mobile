extends GdUnitTestSuite
## The demo scripts' orders and cards (plan row V1, ADR 0058 section 6), headless with no render:
## each order's problems, the Command it builds from a world (types and cells, never ids), the
## player that submits the orders of a tick just before it, and the cards a tick shows.

const SCENARIO: String = "res://data/scenarios/skirmish_curlew_crags.tres"
const AI_FOSSIL: String = "res://data/ai/opponent_fossil.tres"
const AI_RENEW: String = "res://data/ai/opponent_renew.tres"
const LEVEL: String = "res://data/ai/difficulty/hard.tres"
const Director: GDScript = preload("res://tools/capture/capture_director.gd")


func after_test() -> void:
	CommandQueue.clear()


func test_each_broken_order_is_a_problem() -> void:
	var cases: Dictionary[String, Callable] = {
		"before tick 1": func(o: DemoCommand) -> void: o.tick = 0,
		"names player 3": func(o: DemoCommand) -> void: o.player = 3,
		"has kind dance": func(o: DemoCommand) -> void: o.kind = &"dance",
		"needs a building_type": func(o: DemoCommand) -> void: o.kind = DemoCommand.KIND_SELL,
	}
	for expected: String in cases:
		var order: DemoCommand = _order(10, DemoCommand.KIND_ATTACK_MOVE, Vector2i(20, 20))
		cases[expected].call(order)
		var found: String = " | ".join(order.problems())
		assert_str(found).override_failure_message(expected + ": " + found).contains(expected)
	assert_array(Array(_order(10, &"move", Vector2i(1, 1)).problems())).is_empty()


func test_the_script_checks_its_orders_and_cards() -> void:
	var demo: DemoScript = _demo()
	demo.commands = [_order(300, &"move", Vector2i(5, 5)), _order(200, &"move", Vector2i(5, 5))]
	assert_str(" | ".join(demo.problems())).contains("out of order")
	demo.commands = [_order(300, &"move", Vector2i(80, 5))]
	assert_str(" | ".join(demo.problems())).contains("aims off the map")
	demo.commands = []
	demo.cards = [_card(90, 30)]
	assert_str(" | ".join(demo.problems())).contains("no ticks inside")
	demo.cards = [_card(0, 30)]
	demo.cards[0].title = ""
	demo.cards[0].line = ""
	assert_str(" | ".join(demo.problems())).contains("no text")


func test_an_attack_move_takes_the_players_mobile_units_of_the_type() -> void:
	var world: World = _world()
	var all: Command = _order(1, DemoCommand.KIND_ATTACK_MOVE, Vector2i(30, 31)).build(world)
	assert_int(all.type).is_equal(Command.Type.ATTACK_MOVE)
	assert_int(all.player_id).is_equal(1)
	assert_int(all.target_x).is_equal(30500)
	assert_int(all.target_y).is_equal(31500)
	var mobile: PackedInt32Array = PackedInt32Array()
	for row: int in world.unit_id.size():
		if world.owner[row] == 1 and world.type_foot_w[world.type_index[row]] == 0:
			mobile.append(world.unit_id[row])
	assert_array(Array(all.unit_ids)).contains_exactly_in_any_order(Array(mobile))
	var typed: DemoCommand = _order(1, DemoCommand.KIND_MOVE, Vector2i(3, 3))
	typed.unit_type = world.type_ids[world.type_index[_row_of(world, mobile[0])]]
	var some: Command = typed.build(world)
	assert_int(some.type).is_equal(Command.Type.MOVE)
	assert_int(some.unit_ids.size()).is_greater(0)
	typed.unit_type = &"no_such_unit"
	assert_object(typed.build(world)).is_null()


func test_a_sell_takes_the_players_building_of_the_type() -> void:
	var world: World = _world()
	var row: int = -1
	for r: int in world.unit_id.size():
		if world.owner[r] == 2 and world.type_foot_w[world.type_index[r]] > 0:
			row = r
			break
	assert_int(row).is_greater(-1)
	var order: DemoCommand = _order(1, DemoCommand.KIND_SELL, Vector2i.ZERO)
	order.player = 2
	order.building_type = world.type_ids[world.type_index[row]]
	var sell: Command = order.build(world)
	assert_int(sell.type).is_equal(Command.Type.SELL)
	assert_int(sell.target_id).is_equal(world.unit_id[row])
	order.player = 1  # Player 1 has no building of player 2's faction.
	assert_object(order.build(world)).is_null()


func test_the_player_submits_each_order_on_the_tick_before_its_own() -> void:
	var demo: DemoScript = _demo()
	demo.commands = [
		_order(1, DemoCommand.KIND_ATTACK_MOVE, Vector2i(30, 30)),
		_order(5, DemoCommand.KIND_ATTACK_MOVE, Vector2i(30, 30)),
	]
	var main: Node = Director.build_match(demo)
	add_child(main)
	var runner: MatchRunner = main.get_node("MatchRunner") as MatchRunner
	runner.paused = true
	CommandQueue.clear()
	var player: DemoPlayer = DemoPlayer.new()
	player.attach(demo, runner)
	assert_int(CommandQueue.pending()).is_equal(1)  # Tick 1's order, before the first tick.
	runner.run_ticks(3)
	assert_int(player.sent).is_equal(1)
	runner.run_ticks(1)  # Tick 4 is published: tick 5's order is queued for the next tick.
	assert_int(player.sent).is_equal(2)
	assert_int(CommandQueue.pending()).is_equal(1)
	runner.run_ticks(1)
	assert_int(CommandQueue.pending()).is_equal(0)
	assert_int(player.skipped).is_equal(0)
	main.queue_free()
	await get_tree().process_frame


func test_a_tick_shows_the_cards_that_cover_it() -> void:
	var demo: DemoScript = _demo()
	var first: DemoCard = _card(0, 30)
	var second: DemoCard = _card(20, 60)
	demo.cards = [first, second]
	assert_array(demo.cards_at(0)).contains_exactly([first])
	assert_array(demo.cards_at(25)).contains_exactly([first, second])
	assert_array(demo.cards_at(30)).contains_exactly([second])
	assert_array(demo.cards_at(60)).is_empty()


func _world() -> World:
	return World.from_scenario(
		load(SCENARIO) as ScenarioDef, DetRng.create(7, DetRandom.STREAM_SIM)
	)


func _row_of(world: World, id: int) -> int:
	return Array(world.unit_id).find(id)


func _demo() -> DemoScript:
	var demo: DemoScript = DemoScript.new()
	demo.scenario = load(SCENARIO) as ScenarioDef
	demo.seats = [load(AI_FOSSIL), load(AI_RENEW)]
	demo.level = load(LEVEL) as AiDifficultyDef
	demo.end_tick = 600
	var key: CameraKey = CameraKey.new()
	key.cell = Vector2i(10, 10)
	demo.camera_keys = [key]
	return demo


func _order(tick: int, kind: StringName, cell: Vector2i) -> DemoCommand:
	var order: DemoCommand = DemoCommand.new()
	order.tick = tick
	order.kind = kind
	order.cell = cell
	return order


func _card(from_tick: int, to_tick: int) -> DemoCard:
	var card: DemoCard = DemoCard.new()
	card.from_tick = from_tick
	card.to_tick = to_tick
	card.title = "TITLE"
	card.line = "A line."
	return card
