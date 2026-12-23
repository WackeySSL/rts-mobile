extends GdUnitTestSuite
## The recovery from a raid (row 278, `AiRecover`, `AiDifficultyDef.raid_recovery`): a Skirmish
## Normal that lost its last harvester and cannot pay for a new one cancels queued items, then sells
## its radar and defences, and never a producer, a refinery or a power plant. The matches are a
## Normal computer (player 2) on Kestrel Flats against a player who does nothing.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")

const SEED: int = 3
const FLATS: Dictionary[String, String] = {
	"renew": "res://data/scenarios/skirmish_kestrel_flats.tres",
	"fossil": "res://data/scenarios/skirmish_kestrel_flats_mirrored.tres",
}
## What a side may take back: 3:40, 4:20 and 5:00, and two minutes to have a harvester again.
const RAIDS: Array[int] = [3300, 3900, 4500]
const WITHIN: int = 1800

var _world: World = null
var _memory: AiMemory = null


func _raids() -> Array:
	var cases: Array = []
	for side: String in ["renew", "fossil"]:
		for at: int in RAIDS:
			cases.append([side, at])
	return cases


## Every harvester dies at once: Normal has a new one within two minutes and still has everything
## that makes units or credits.
func test_normal_recovers_from_a_raid(side: String, at: int, _test_parameters := _raids()) -> void:
	var world: World = _start(side)
	var ai: OpponentAi = _opponent(side, 1, 1)
	var loop: MatchLoop = AiRig.loop_of(world, SEED)
	_play(world, loop, ai, at)
	assert_int(ai.recoverer.cancels + ai.recoverer.sales).is_equal(0)
	assert_int(_raid(world)).is_greater(0)
	var kept: int = _producers(world)
	var back: bool = false
	for _tick: int in WITHIN:
		_play(world, loop, ai, 1)
		back = back or _harvesters(world) > 0
		if back:
			break
	assert_bool(back).is_true()
	assert_int(_producers(world)).is_greater_equal(kept)
	assert_int(ai.commands_cut).is_equal(0)


## The raid at 3:40 without the rule, or with no human to adapt to: no harvester comes back, so the
## test above shows the rule and not the economy; and the two play the same match.
func test_without_the_rule_or_a_human_target_normal_stays_down() -> void:
	var hashes: Array[int] = []
	for case: Array in [[0, 0], [1, 0]]:
		var world: World = _start("renew")
		var ai: OpponentAi = _opponent("renew", case[0], case[1])
		var loop: MatchLoop = AiRig.loop_of(world, SEED)
		_play(world, loop, ai, RAIDS[0])
		_raid(world)
		_play(world, loop, ai, WITHIN)
		assert_int(_harvesters(world)).is_equal(0)
		assert_int(ai.recoverer.cancels + ai.recoverer.sales).is_equal(0)
		hashes.append(world.state_hash())
	assert_int(hashes[1]).is_equal(hashes[0])


## Nobody raids: the rule sends nothing in the first six minutes, and the match is the same with it
## off, tick for tick.
func test_without_a_raid_the_rule_changes_nothing() -> void:
	var hashes: Array[int] = []
	for rule: int in [0, 1]:
		var world: World = _start("fossil")
		var ai: OpponentAi = _opponent("fossil", rule, 1)
		_play(world, AiRig.loop_of(world, SEED), ai, 5400)
		assert_int(ai.recoverer.cancels + ai.recoverer.sales).is_equal(0)
		hashes.append(world.state_hash())
	assert_int(hashes[1]).is_equal(hashes[0])


## The same raid twice gives the same match.
func test_the_recovery_is_deterministic() -> void:
	var hashes: Array[int] = []
	for _run_no: int in 2:
		var world: World = _start("fossil")
		var ai: OpponentAi = _opponent("fossil", 1, 1)
		var loop: MatchLoop = AiRig.loop_of(world, SEED)
		_play(world, loop, ai, RAIDS[0])
		_raid(world)
		_play(world, loop, ai, 900)
		assert_int(ai.recoverer.cancels + ai.recoverer.sales).is_greater(0)
		hashes.append(world.state_hash())
	assert_int(hashes[1]).is_equal(hashes[0])


## Only Normal has the rule.
func test_only_normal_recovers() -> void:
	var on: Array[int] = []
	for level: String in ["easy", "normal", "hard"]:
		on.append(Rig.level_of(level).raid_recovery)
	assert_array(on).is_equal([0, 1, 0])


## A side that never had a harvester does nothing; once it had one and lost it, it sells the radar
## before the turret, one a run, and stops when the credits cover a harvester.
func test_it_sells_the_radar_then_the_defences_and_only_what_it_needs() -> void:
	var recover: AiRecover = _base(
		["refinery", "vehicle_factory", "defence_turret", "fossil_radar"]
	)
	var price: int = _world.type_cost[AiRig.type_of(_world, "harvester")]
	_world.credits[1] = price - 600  # The radar pays 400, the turret 300.
	assert_int(_run(recover).size()).is_equal(0)
	_lose_a_harvester(recover)
	var first: Array[Command] = _run(recover)
	assert_int(first.size()).is_equal(1)
	assert_int(first[0].type).is_equal(Command.Type.SELL)
	assert_int(first[0].target_id).is_equal(_id("fossil_radar"))
	_apply(first)
	var second: Array[Command] = _run(recover)
	assert_int(second.size()).is_equal(1)
	assert_int(second[0].target_id).is_equal(_id("defence_turret"))
	_apply(second)
	assert_int(_world.credits[1]).is_greater_equal(price)
	assert_int(_run(recover).size()).is_equal(0)


## A queued item goes before a building; a queued harvester means there is nothing to do.
func test_a_queued_item_is_cancelled_before_a_sale() -> void:
	var recover: AiRecover = _base(["refinery", "barracks", "vehicle_factory", "fossil_radar"])
	_lose_a_harvester(recover)
	_world.credits[1] = _world.type_cost[AiRig.type_of(_world, "harvester")] - 100
	_queue(World.Tab.INFANTRY, "rocket_squad")
	var sent: Array[Command] = _run(recover)
	assert_int(sent.size()).is_equal(1)
	assert_int(sent[0].type).is_equal(Command.Type.CANCEL)
	assert_array(Array(sent[0].payload)).is_equal([World.Tab.INFANTRY, 0])
	_queue(World.Tab.VEHICLES, "harvester")
	assert_int(_run(recover).size()).is_equal(0)


## Nothing is sent when everything together would not reach the price (the defences stay), nor for
## what the side needs: a queued factory, the producers, the refinery and the power plant.
func test_it_keeps_what_it_needs_and_what_would_not_be_enough() -> void:
	var recover: AiRecover = _base(["refinery", "barracks", "vehicle_factory", "power_plant"])
	_lose_a_harvester(recover)
	_world.credits[1] = _world.type_cost[AiRig.type_of(_world, "harvester")] - 1
	_queue(World.Tab.STRUCTURES, "vehicle_factory")
	assert_int(_run(recover).size()).is_equal(0)
	recover = _base(["refinery", "vehicle_factory", "fossil_radar", "defence_turret"])
	_lose_a_harvester(recover)
	_world.credits[1] = 0
	assert_int(_run(recover).size()).is_equal(0)


## With the refinery gone too, the price is a refinery's, which brings a harvester.
func test_with_no_refinery_it_raises_a_refinerys_price() -> void:
	var recover: AiRecover = _base(["vehicle_factory", "fossil_radar"])
	_lose_a_harvester(recover)
	var price: int = _world.type_cost[AiRig.type_of(_world, "refinery")]
	_world.credits[1] = price - 1
	assert_int(_run(recover).size()).is_equal(1)
	_world.credits[1] = price
	assert_int(_run(recover).size()).is_equal(0)


## Without the producer of what it needs it keeps everything: the factory for a harvester, the
## Headquarters for a refinery.
func test_without_the_producer_it_sells_nothing() -> void:
	var recover: AiRecover = _base(["refinery", "fossil_radar", "defence_turret"])
	_lose_a_harvester(recover)
	_world.credits[1] = 1100
	assert_int(_run(recover).size()).is_equal(0)
	recover = _base(["vehicle_factory", "fossil_radar", "defence_turret"])
	_lose_a_harvester(recover)
	_lose("headquarters")
	_world.credits[1] = 1300
	assert_int(_run(recover).size()).is_equal(0)
	assert_bool(recover.active).is_false()


## With the Headquarters gone the radar stays (the HQ vehicle requires it): a turret goes instead.
func test_with_no_headquarters_it_keeps_the_radar() -> void:
	var recover: AiRecover = _base(
		["refinery", "vehicle_factory", "fossil_radar", "defence_turret"]
	)
	_lose_a_harvester(recover)
	_lose("headquarters")
	_world.credits[1] = 1100
	var sent: Array[Command] = _run(recover)
	assert_int(sent.size()).is_equal(1)
	assert_int(sent[0].target_id).is_equal(_id("defence_turret"))


## A queued power plant stays (a refinery needs one).
func test_a_queued_power_plant_is_not_cancelled() -> void:
	var recover: AiRecover = _base(["vehicle_factory"])
	_lose_a_harvester(recover)
	_world.credits[1] = _world.type_cost[AiRig.type_of(_world, "refinery")] - 100
	_queue(World.Tab.STRUCTURES, "power_plant")
	assert_int(_run(recover).size()).is_equal(0)


## The economy, while the side recovers: a refinery before everything else (no power plant, no
## anti-air), and with the vehicle queue full it keeps a harvester's price and buys nothing.
func test_the_economy_buys_the_way_back_first() -> void:
	_base(["power_plant", "vehicle_factory"])
	_world.credits[1] = 1500
	_memory.seen_air_peak = 4
	assert_array(_wishes(true)).is_equal([&"refinery"])
	assert_bool(_wishes(false).has(&"refinery")).is_false()
	_base(["power_plant", "refinery", "vehicle_factory"])
	_world.credits[1] = 1300
	for slot: int in 2:
		_queue(World.Tab.VEHICLES, "light_tank", slot)
	assert_array(_wishes(true)).is_empty()
	assert_int(_memory.reserve_credits).is_equal(1200)


func _start(side: String) -> World:
	return Smoke.world_of(SEED, FLATS[side])


func _opponent(side: String, rule: int, target: int) -> OpponentAi:
	var level: AiDifficultyDef = Rig.level_of("normal").duplicate() as AiDifficultyDef
	level.raid_recovery = rule
	var stream: DetRandom = DetRandom.create(SEED, DetRandom.STREAM_AI_BASE + 2)
	var ai: OpponentAi = OpponentAi.create(Rig.def_of(side), level, 2, stream)
	ai.adapt_target = target
	return ai


func _play(world: World, loop: MatchLoop, ai: OpponentAi, ticks: int) -> void:
	var controllers: Array[AiController] = [ai]
	for _step: int in ticks:
		var sent: Array[Command] = []
		AiDriver.think_all(world, controllers, sent)
		loop.step(world, sent)


## Kills every harvester of player 2; returns how many.
func _raid(world: World) -> int:
	var dead: int = 0
	for row: int in world.unit_count():
		if world.owner[row] == 2 and world.type_harvest[world.type_index[row]] > 0:
			world.hp[row] = 0
			dead += 1
	return dead


func _harvesters(world: World) -> int:
	var found: int = 0
	for row: int in world.unit_count():
		if world.owner[row] == 2 and world.hp[row] > 0:
			found += 1 if world.type_harvest[world.type_index[row]] > 0 else 0
	return found


## The buildings of player 2 that make something, its refineries among them.
func _producers(world: World) -> int:
	var found: int = 0
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if world.owner[row] == 2 and world.type_foot_w[type] > 0:
			var refinery: bool = str(world.type_ids[type]).ends_with("refinery")
			found += 1 if refinery or world.type_produces[type] >= 0 else 0
	return found


## Player 1 (Ironward) with only the Headquarters and `ids`, and its recovery.
func _base(ids: Array[String]) -> AiRecover:
	_world = Smoke.world_of(SEED, FLATS["renew"])
	for row: int in _world.unit_count():
		if _world.owner[row] == 1 and _world.type_foot_w[_world.type_index[row]] <= 0:
			_world.hp[row] = 0
	AiRig.step(_world, AiRig.loop_of(_world))
	for at: int in ids.size():
		AiRig.give(_world, 1, ids[at], 4 + 4 * at, 20)
	_memory = AiMemory.create(Rig.def_of("fossil"))
	return AiRecover.create(Rig.def_of("fossil"), Rig.level_of("normal"), 1)


func _lose_a_harvester(recover: AiRecover) -> void:
	AiRig.add_unit_of(_world, 1, "harvester", 5500, 19500)
	assert_int(_run(recover).size()).is_equal(0)
	_lose("harvester")


func _run(recover: AiRecover) -> Array[Command]:
	var out: Array[Command] = []
	_memory.commands_left = 8
	recover.run(PlayerView.of(_world, 1), _memory, out)
	return out


## The types a Normal economy queues in one think on the World of `_base`.
func _wishes(recovering: bool) -> Array[StringName]:
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), Rig.level_of("normal"), 1)
	economy.recovering = recovering
	var out: Array[Command] = []
	_memory.commands_left = 8
	economy.run(PlayerView.of(_world, 1), _memory, DetRandom.create(1, 1), out)
	var found: Array[StringName] = []
	for command: Command in out:
		if command.type == Command.Type.QUEUE:
			found.append(_world.type_ids[command.payload[0]])
	return found


func _lose(id: String) -> void:
	AiRig.kill(_world, AiRig.loop_of(_world), AiRig.row_of(_world, 1, id))


func _apply(commands: Array[Command]) -> void:
	AiRig.step(_world, AiRig.loop_of(_world), commands)


func _id(type: String) -> int:
	return _world.unit_id[AiRig.row_of(_world, 1, type)]


func _queue(tab: int, id: String, slot: int = 0) -> void:
	var queue: int = World.TABS + tab
	_world.queue_type[queue * _world.queue_slots + slot] = AiRig.type_of(_world, id)
	_world.queue_count[queue] = slot + 1
