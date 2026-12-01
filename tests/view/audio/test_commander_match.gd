extends GdUnitTestSuite
## The commander voice end to end (plan 2026-11-30-commander-voice row CV10, ADR 0057 Amendment 1):
## a real headless match through MatchRunner, the real CommanderWatch and CommanderVoice, and
## the player's Commands through the real CommandQueue. Each base event of the local player is
## offered exactly once (E1 queued structure, unit and research; E2 structure ready; E3 placed; E4
## unit ready with its count; E6 low power; E8 building lost; E9 research done), and nothing is
## offered for the other player's same Commands, a restore (`submit_logged`, a muted bus, a new
## match serial) or the first snapshot of a match.
## What the suite builds by hand, and why: the skirmish scenario starts with a headquarters and two
## squads, so the test gives player 1 credits and the buildings the orders need (`add_building`,
## before the first tick, so they are part of the baseline); the loss is a hit point set to 0, which
## is what combat does (`Removal` then writes the DIED record); low power is the real EconomyPill,
## built headless and refreshed on each tick as its own frame does, over buildings added to push the
## use above the supply. The audio service is a stand-in whose Commander player plays nothing. The
## clock is fixed and the quiet start is 0, so every offer is observable at once; no wall time,
## no frame and no audio driver decides anything.

const Probe: GDScript = preload("res://tests/view/audio/support/commander_probe.gd")
const Audio: GDScript = preload("res://tests/view/audio/support/commander_audio.gd")
const E: GDScript = preload("res://game/view/audio/CommanderEventDef.gd")
const SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const SETTINGS: String = "res://data/audio_commander_settings.tres"
const SEED: int = 4242
const LOCAL: int = 1
const OTHER: int = 2
const CREDITS: int = 100000
const WAIT_CAP: int = 2000  ## Ticks any one wait may take (research is the longest, 1350).

var _runner: MatchRunner
var _voice: CommanderVoice
var _audio: Node
var _pill: EconomyPill


func before_test() -> void:
	CommandQueue.clear()


func after_test() -> void:
	CommandQueue.clear()
	if is_instance_valid(_pill):
		_pill.free()
	if is_instance_valid(_voice):
		_voice.free()
	if is_instance_valid(_audio):
		_audio.free()
	if is_instance_valid(_runner):
		_runner.free()
	_pill = null
	_voice = null
	_audio = null
	_runner = null


func _settings() -> CommanderVoiceSettings:
	var settings: CommanderVoiceSettings = (load(SETTINGS) as CommanderVoiceSettings).duplicate()
	settings.start_quiet_ms = 0
	return settings


## A started match of the skirmish at SEED, ticked once (the voice's baseline), with the voice
## listening to it. `listen` false leaves the voice off, to play a match nobody hears.
func _begin(listen: bool = true) -> void:
	_runner = MatchRunner.new()
	_runner.scenario = load(SCENARIO) as ScenarioDef
	_runner.match_seed = SEED
	_runner.start()
	_audio = Audio.new()
	if listen:
		_attach()


func _attach() -> void:
	_voice = Probe.new()
	_voice.settings = _settings()
	_voice.audio = _audio
	_voice.queue = CommandQueue
	_voice.runner = _runner
	_voice.local_player = LOCAL
	_voice.clock = func() -> int: return 100000
	add_child(_voice)


func _type(id: StringName) -> int:
	return _runner.world.type_ids.find(id)


## Player `player` gets credits and one building of each of `ids` at the tiles `at` (origin column
## and row), before the first tick, so they are part of the voice's baseline. Returns their ids.
func _give(player: int, ids: Array[StringName], at: Array[Vector2i]) -> Array[int]:
	var found: Array[int] = []
	_runner.world.credits[player] = CREDITS
	for index: int in ids.size():
		var made: int = _runner.world.add_building(
			player, _type(ids[index]), at[index].x, at[index].y
		)
		(
			assert_int(made)
			. override_failure_message("%s refused at %s" % [ids[index], at[index]])
			. is_greater(0)
		)
		found.append(made)
	return found


## Ticks until `done` is true (checked after each tick); fails the test at the cap.
func _until(what: String, done: Callable) -> void:
	for _i: int in WAIT_CAP:
		_runner.run_ticks(1)
		if done.call():
			return
	fail("never happened: %s (tick %d)" % [what, _runner.snapshot.tick])


## The `offered` or `accepted` record of the voice, `[id, count]` entries.
func _record(name: StringName) -> Array:
	return _voice.get(name)


func _times(id: StringName, record: StringName = &"offered") -> int:
	return _record(record).filter(func(entry: Array) -> bool: return entry[0] == id).size()


func _counts(id: StringName) -> Array:
	return (
		_record(&"offered")
		. filter(func(entry: Array) -> bool: return entry[0] == id)
		. map(func(entry: Array) -> int: return entry[1])
	)


## The pill, as the game's frame drives it: over the runner, refreshed on every tick.
func _make_pill() -> void:
	_pill = EconomyPill.new()
	_pill.runner = _runner
	add_child(_pill)
	_voice.economy_pill = _pill
	_voice.call(&"_link", true)  # The node's exports are set after `_enter_tree`.
	_runner.ticked.connect(func(_tick: int) -> void: _pill.refresh())


## Sends `command` as player input would: through `CommandQueue.submit`, and into `log` with the
## tick it is queued at (the Restorer's log is stamped the same way).
func _send(command: Command, log: Array = []) -> void:
	log.append([_runner.snapshot.tick, command])
	CommandQueue.submit(command)


## `player` orders a structure and places it, orders a unit, orders research, each waited for.
## `at` is the tile of the new structure. `log` gets every command with its tick.
func _orders(
	player: int,
	plant: StringName,
	trooper: StringName,
	upgrade: StringName,
	at: Vector2i,
	log: Array = []
) -> void:
	var world: World = _runner.world
	_send(Command.queue(player, _type(plant)), log)
	_until(
		"structure ready",
		func() -> bool: return CommanderWatch.ready_structure(_runner.snapshot, player) >= 0
	)
	var rows: int = world.unit_id.size()
	_send(Command.place(player, at.x * 1000 + 500, at.y * 1000 + 500), log)
	_until("structure placed", func() -> bool: return world.unit_id.size() > rows)
	rows = world.unit_id.size()
	_send(Command.queue(player, _type(trooper)), log)
	_until("unit ready", func() -> bool: return world.unit_id.size() > rows)
	_send(Command.queue(player, _type(upgrade)), log)
	_until("research done", func() -> bool: return world.upgrades[player] != 0)


## The fossil side: a plant, a barracks, an engineering centre and a turret to lose.
func _give_local() -> Array[int]:
	return _give(
		LOCAL,
		[&"power_plant", &"barracks", &"fossil_engineering", &"defence_turret"],
		[Vector2i(12, 3), Vector2i(12, 8), Vector2i(16, 3), Vector2i(16, 10)]
	)


func test_each_base_event_is_offered_once_in_a_real_match() -> void:
	_begin()
	var made: Array[int] = _give_local()
	_runner.run_ticks(1)  # The first snapshot of the match: the baseline.
	assert_array(_record(&"offered")).is_empty()
	_make_pill()
	_orders(LOCAL, &"power_plant", &"rifle_squad", &"plated_hull", Vector2i(20, 6))
	assert_int(_times(E.QUEUED_STRUCTURE)).is_equal(1)
	assert_int(_times(E.QUEUED_UNIT)).is_equal(1)
	assert_int(_times(E.QUEUED_RESEARCH)).is_equal(1)
	assert_int(_times(E.STRUCTURE_READY)).is_equal(1)
	assert_int(_times(E.STRUCTURE_PLACED)).is_equal(1)
	assert_array(_counts(E.UNIT_READY)).is_equal([1])
	assert_int(_times(E.RESEARCH_DONE)).is_equal(1)
	assert_int(_times(E.BUILDING_LOST)).is_equal(0)
	assert_int(_times(E.LOW_POWER)).is_equal(0)
	# The turret dies in combat: a DIED record with flag 0.
	var world: World = _runner.world
	world.hp[world.unit_id.find(made[3])] = 0
	_runner.run_ticks(3)
	assert_int(_times(E.BUILDING_LOST)).is_equal(1)
	# Selling both plants (a sale is not a loss) leaves the power short: the pill says so.
	var plants: Array[int] = []
	for row: int in world.unit_id.size():
		if world.owner[row] == LOCAL and world.type_index[row] == _type(&"power_plant"):
			plants.append(world.unit_id[row])
	assert_int(plants.size()).is_equal(2)
	for plant: int in plants:
		_send(Command.sell(LOCAL, plant))
	_until("low power", func() -> bool: return _pill.is_low())
	_runner.run_ticks(10)
	assert_int(_times(E.LOW_POWER)).is_equal(1)
	assert_int(_times(E.BUILDING_LOST)).is_equal(1)
	# Each event once, nothing else, and the queue took every offer (the quiet start is 0).
	var ids: Array[StringName] = []
	for entry: Array in _record(&"offered"):
		ids.append(entry[0])
	ids.sort()
	var expected: Array[StringName] = [
		E.QUEUED_STRUCTURE,
		E.QUEUED_UNIT,
		E.QUEUED_RESEARCH,
		E.STRUCTURE_READY,
		E.STRUCTURE_PLACED,
		E.UNIT_READY,
		E.RESEARCH_DONE,
		E.BUILDING_LOST,
		E.LOW_POWER,
	]
	expected.sort()
	assert_array(ids).is_equal(expected)
	assert_array(_record(&"accepted")).is_equal(_record(&"offered"))


func test_the_other_players_same_orders_offer_nothing() -> void:
	_begin()
	var made: Array[int] = _give(
		OTHER,
		[&"renew_power", &"renew_barracks", &"renew_engineering", &"renew_defence"],
		[Vector2i(48, 48), Vector2i(44, 52), Vector2i(48, 58), Vector2i(40, 56)]
	)
	_give_local()  # Both sides have a base; only the local one speaks.
	_runner.run_ticks(1)
	_orders(OTHER, &"renew_power", &"renew_rifle", &"glaze_hull", Vector2i(44, 46))
	var world: World = _runner.world
	world.hp[world.unit_id.find(made[3])] = 0
	_runner.run_ticks(3)
	assert_int(world.unit_id.find(made[3])).is_equal(-1)  # The loss did happen.
	assert_array(_record(&"offered")).is_empty()


func test_a_restore_offers_nothing() -> void:
	# The match as played: the structure orders, logged with their ticks.
	_begin(false)
	_give_local()
	_runner.run_ticks(1)
	var log: Array = []
	_orders(LOCAL, &"power_plant", &"rifle_squad", &"plated_hull", Vector2i(20, 6), log)
	var played_rows: int = _runner.world.unit_id.size()
	var played_tick: int = _runner.snapshot.tick
	_runner.free()
	_audio.free()
	CommandQueue.clear()
	# The restore: the same seed, the logged commands through `submit_logged` (no `submitted`), the
	# Commander bus muted as the Restorer's `restoring` reason mutes it.
	_begin()
	_audio.set(&"muted", true)
	_give_local()
	_runner.run_ticks(1)
	var at: int = 0
	while _runner.snapshot.tick < played_tick:
		while at < log.size() and log[at][0] <= _runner.snapshot.tick:
			CommandQueue.submit_logged(log[at][1])
			at += 1
		_runner.run_ticks(1)
	assert_int(_runner.world.unit_id.size()).is_equal(played_rows)  # It replayed the match.
	assert_int(_times(E.QUEUED_STRUCTURE)).is_equal(0)  # `submit_logged` emits no `submitted`.
	assert_int(_times(E.QUEUED_UNIT)).is_equal(0)
	assert_int(_times(E.QUEUED_RESEARCH)).is_equal(0)
	assert_array(_record(&"accepted")).is_empty()
	# Handed over: the bus plays again and nothing from the restore comes late.
	_audio.set(&"muted", false)
	_runner.run_ticks(20)
	assert_array(_record(&"accepted")).is_empty()


func test_a_new_match_serial_is_a_baseline_and_offers_nothing() -> void:
	_begin()
	_give_local()
	_runner.run_ticks(1)
	assert_array(_record(&"offered")).is_empty()
	# The same runner starts again (a restart or the hand-over of a restored match): its first
	# snapshot holds buildings of the player's, SPAWNED in tick 1, and none is an event.
	_runner.start()
	_give_local()
	_runner.run_ticks(1)
	assert_array(_record(&"offered")).is_empty()
	_runner.run_ticks(5)
	assert_array(_record(&"offered")).is_empty()
