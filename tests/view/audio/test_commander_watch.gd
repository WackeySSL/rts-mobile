extends GdUnitTestSuite
## CommanderWatch (plan 2026-11-30-commander-voice, row CV4) on fake snapshots: the local player's
## events E2, E3, E4, E8 and E9 offer, the enemy's never; DIED flags other than 0 are silent; the
## first snapshot of a serial (a restore) is a baseline only; upgrade bits offer on a rising edge;
## the free harvester of a refinery placed in the same tick is not "unit ready"; and a tick makes no
## object. Player 0 is local, player 1 the enemy.

const ME: int = 0
const ENEMY: int = 1
const SLOTS: int = 4
const YARD: int = 0  # A building with no free unit.
const REFINERY: int = 1  # A building whose free unit is HARVESTER.
const HARVESTER: int = 2
const TANK: int = 3
const LAB: int = 4  # A building.
const BUILD_TICKS: int = 10

var _watch: CommanderWatch
var _tick: int = 0


func before_test() -> void:
	_watch = CommanderWatch.new()
	_tick = 0
	assert_bool(_watch.read(_snap(), ME)).is_false()  # The baseline.


## A two-player snapshot of serial `serial` at the next tick, with one row of each player.
func _snap(serial: int = 1) -> MatchSnapshot:
	_tick += 1
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.match_serial = serial
	snap.tick = _tick
	snap.type_ids = [&"yard", &"refinery", &"harvester", &"tank", &"lab"]
	snap.type_armour = PackedInt32Array([3, 3, 1, 2, 3])
	assert_int(World.Armour.BUILDING).is_equal(3)
	snap.type_free_unit = PackedInt32Array([-1, HARVESTER, -1, -1, -1])
	snap.type_build_ticks = PackedInt32Array([BUILD_TICKS, BUILD_TICKS, 5, 5, 8])
	snap.type_faction = PackedInt32Array([0, 0, 0, 0, 0])
	snap.faction_ids = [&"fossil"]
	snap.unit_id = PackedInt32Array([10, 20])
	snap.owner = PackedInt32Array([ME, ENEMY])
	snap.type_index = PackedInt32Array([YARD, YARD])
	snap.credits = PackedInt32Array([0, 0])
	snap.queue_count = PackedInt32Array()
	snap.queue_count.resize(2 * World.TABS)
	snap.queue_progress = PackedInt32Array()
	snap.queue_progress.resize(2 * World.TABS)
	snap.queue_type = PackedInt32Array()
	snap.queue_type.resize(2 * World.TABS * SLOTS)
	snap.upgrades = PackedInt32Array([0, 0])
	return snap


## `[kind, id, x, y, type, owner, flag, 0]`.
func _event(kind: int, type: int, owner_id: int, flag: int = 0) -> PackedInt32Array:
	var record: PackedInt32Array = PackedInt32Array([kind, 99, 1500, 1500, type, owner_id, 0, 0])
	record[Removal.DIED_FLAG_AT] = flag
	return record


func _with(events: Array[PackedInt32Array]) -> MatchSnapshot:
	var snap: MatchSnapshot = _snap()
	for record: PackedInt32Array in events:
		snap.events.append_array(record)
	return snap


## `player`'s Structures queue holds `type` with `progress` of its goal's ticks done.
func _queued(snap: MatchSnapshot, player: int, type: int, ticks_done: int) -> MatchSnapshot:
	var queue: int = player * World.TABS + World.Tab.STRUCTURES
	snap.queue_count[queue] = 1
	snap.queue_type[queue * SLOTS] = type
	snap.queue_progress[queue] = ticks_done * Production.PROGRESS_PER_TICK
	return snap


func _count(kind: CommanderWatch.Kind) -> int:
	return _watch.counts[kind]


func test_the_ids_are_commander_event_defs_in_kind_order() -> void:
	(
		assert_array(CommanderWatch.IDS)
		. is_equal(
			[
				CommanderEventDef.STRUCTURE_READY,
				CommanderEventDef.STRUCTURE_PLACED,
				CommanderEventDef.UNIT_READY,
				CommanderEventDef.BUILDING_LOST,
				CommanderEventDef.RESEARCH_DONE,
			]
		)
	)
	for id: StringName in CommanderWatch.IDS:
		assert_bool(CommanderEventDef.IDS.has(id)).override_failure_message(id).is_true()


func test_own_spawns_offer_placed_and_unit_ready_and_the_enemys_do_not() -> void:
	var own: Array[PackedInt32Array] = [
		_event(World.Event.SPAWNED, YARD, ME),
		_event(World.Event.SPAWNED, TANK, ME),
		_event(World.Event.SPAWNED, TANK, ME),
	]
	assert_bool(_watch.read(_with(own), ME)).is_true()
	assert_int(_count(CommanderWatch.Kind.STRUCTURE_PLACED)).is_equal(1)
	assert_int(_count(CommanderWatch.Kind.UNIT_READY)).is_equal(2)
	var enemy: Array[PackedInt32Array] = [
		_event(World.Event.SPAWNED, YARD, ENEMY),
		_event(World.Event.SPAWNED, TANK, ENEMY),
		_event(World.Event.DIED, LAB, ENEMY),
	]
	assert_bool(_watch.read(_with(enemy), ME)).is_false()
	assert_array(Array(_watch.counts)).is_equal([0, 0, 0, 0, 0])


## A claimed vehicle coming back for the player (P724c, CLAIMED) offers no unit ready; a SPAWNED of
## the same type does.
func test_a_claim_offers_no_unit_ready() -> void:
	assert_bool(_watch.read(_with([_event(World.Event.CLAIMED, TANK, ME)]), ME)).is_false()
	assert_int(_count(CommanderWatch.Kind.UNIT_READY)).is_equal(0)
	assert_bool(_watch.read(_with([_event(World.Event.SPAWNED, TANK, ME)]), ME)).is_true()
	assert_int(_count(CommanderWatch.Kind.UNIT_READY)).is_equal(1)


func test_an_own_building_lost_offers_only_with_flag_0() -> void:
	assert_bool(_watch.read(_with([_event(World.Event.DIED, LAB, ME)]), ME)).is_true()
	assert_int(_count(CommanderWatch.Kind.BUILDING_LOST)).is_equal(1)
	for flag: int in [
		Removal.FLAG_CANCELLED, Removal.FLAG_BOARDED, Removal.FLAG_SOLD, Removal.FLAG_DEPLOYED
	]:
		var died: PackedInt32Array = _event(World.Event.DIED, LAB, ME, flag)
		assert_bool(_watch.read(_with([died]), ME)).override_failure_message(str(flag)).is_false()
	# An own unit's death is not a building lost (the "unit lost" event is later, not v1).
	assert_bool(_watch.read(_with([_event(World.Event.DIED, TANK, ME)]), ME)).is_false()


func test_the_free_harvester_of_a_refinery_placed_in_the_same_tick_is_not_unit_ready() -> void:
	var placed: Array[PackedInt32Array] = [
		_event(World.Event.SPAWNED, REFINERY, ME),
		_event(World.Event.SPAWNED, HARVESTER, ME),
	]
	assert_bool(_watch.read(_with(placed), ME)).is_true()
	assert_int(_count(CommanderWatch.Kind.STRUCTURE_PLACED)).is_equal(1)
	assert_int(_count(CommanderWatch.Kind.UNIT_READY)).is_equal(0)
	# The order inside the tick does not matter, and a second harvester (from a factory) counts.
	var both: Array[PackedInt32Array] = [
		_event(World.Event.SPAWNED, HARVESTER, ME),
		_event(World.Event.SPAWNED, REFINERY, ME),
		_event(World.Event.SPAWNED, HARVESTER, ME),
	]
	_watch.read(_with(both), ME)
	assert_int(_count(CommanderWatch.Kind.UNIT_READY)).is_equal(1)
	# A harvester in a later tick than its refinery is production's.
	_watch.read(_with([_event(World.Event.SPAWNED, REFINERY, ME)]), ME)
	_watch.read(_with([_event(World.Event.SPAWNED, HARVESTER, ME)]), ME)
	assert_int(_count(CommanderWatch.Kind.UNIT_READY)).is_equal(1)
	# An enemy refinery owes the local player nothing.
	var mixed: Array[PackedInt32Array] = [
		_event(World.Event.SPAWNED, REFINERY, ENEMY),
		_event(World.Event.SPAWNED, HARVESTER, ME),
	]
	_watch.read(_with(mixed), ME)
	assert_int(_count(CommanderWatch.Kind.UNIT_READY)).is_equal(1)


func test_structure_ready_offers_on_the_rising_edge_only() -> void:
	assert_bool(_watch.read(_queued(_snap(), ME, YARD, BUILD_TICKS - 1), ME)).is_false()
	assert_bool(_watch.read(_queued(_snap(), ME, YARD, BUILD_TICKS), ME)).is_true()
	assert_int(_count(CommanderWatch.Kind.STRUCTURE_READY)).is_equal(1)
	assert_bool(_watch.read(_queued(_snap(), ME, YARD, BUILD_TICKS), ME)).is_false()
	assert_bool(_watch.read(_snap(), ME)).is_false()  # Placed: the queue is empty.
	assert_bool(_watch.read(_queued(_snap(), ME, LAB, 8), ME)).is_true()
	# The enemy's finished structure is not the local player's.
	assert_bool(_watch.read(_queued(_snap(), ENEMY, YARD, BUILD_TICKS), ME)).is_false()


func test_ready_structure_is_the_build_buttons_rule() -> void:
	assert_int(CommanderWatch.ready_structure(_queued(_snap(), ME, LAB, 7), ME)).is_equal(-1)
	assert_int(CommanderWatch.ready_structure(_queued(_snap(), ME, LAB, 8), ME)).is_equal(LAB)
	assert_int(CommanderWatch.ready_structure(_queued(_snap(), ME, LAB, 9), ME)).is_equal(LAB)
	assert_int(CommanderWatch.ready_structure(_queued(_snap(), ME, LAB, 8), -1)).is_equal(-1)
	assert_int(CommanderWatch.ready_structure(_snap(), ME)).is_equal(-1)
	assert_int(CommanderWatch.ready_structure(MatchSnapshot.new(), ME)).is_equal(-1)


func test_research_done_counts_the_rising_upgrade_bits() -> void:
	var snap: MatchSnapshot = _snap()
	snap.upgrades[ME] = 0b101
	assert_bool(_watch.read(snap, ME)).is_true()
	assert_int(_count(CommanderWatch.Kind.RESEARCH_DONE)).is_equal(2)
	snap = _snap()
	snap.upgrades[ME] = 0b101
	assert_bool(_watch.read(snap, ME)).is_false()  # Held bits are not new.
	snap = _snap()
	snap.upgrades[ME] = 0b110  # Bit 0 fell, bit 1 rose.
	_watch.read(snap, ME)
	assert_int(_count(CommanderWatch.Kind.RESEARCH_DONE)).is_equal(1)
	snap = _snap()
	snap.upgrades[ME] = 0b110
	snap.upgrades[ENEMY] = 0b1111
	assert_bool(_watch.read(snap, ME)).is_false()


func test_a_new_serial_is_a_silent_baseline_and_a_snapshot_read_twice_offers_once() -> void:
	var restored: MatchSnapshot = _with([_event(World.Event.SPAWNED, TANK, ME)])
	restored.match_serial = 2
	restored.upgrades[ME] = 0b11
	_queued(restored, ME, YARD, BUILD_TICKS)
	assert_bool(_watch.read(restored, ME)).is_false()
	assert_array(Array(_watch.counts)).is_equal([0, 0, 0, 0, 0])
	# The restored state is the baseline: no edge on the next tick either.
	var next: MatchSnapshot = _queued(_snap(2), ME, YARD, BUILD_TICKS)
	next.upgrades[ME] = 0b11
	assert_bool(_watch.read(next, ME)).is_false()
	var spawn: MatchSnapshot = _with([_event(World.Event.SPAWNED, TANK, ME)])
	spawn.match_serial = 2
	assert_bool(_watch.read(spawn, ME)).is_true()
	assert_bool(_watch.read(spawn, ME)).is_false()


func test_a_spectator_offers_nothing() -> void:
	assert_bool(_watch.read(_with([_event(World.Event.SPAWNED, TANK, ME)]), -1)).is_false()
	assert_bool(_watch.read(null, ME)).is_false()


func test_the_faction_is_the_local_players() -> void:
	assert_str(_watch.faction).is_equal("fossil")
	var snap: MatchSnapshot = _snap()
	snap.owner = PackedInt32Array([ENEMY, ENEMY])
	assert_str(CommanderWatch.faction_of(snap, ME)).is_equal("")
	snap.type_faction = PackedInt32Array([-1, -1, -1, -1, -1])
	assert_str(CommanderWatch.faction_of(snap, ENEMY)).is_equal("")


func test_a_tick_makes_no_object() -> void:
	var events: Array[PackedInt32Array] = [
		_event(World.Event.SPAWNED, REFINERY, ME),
		_event(World.Event.SPAWNED, HARVESTER, ME),
		_event(World.Event.SPAWNED, TANK, ME),
		_event(World.Event.DIED, LAB, ME),
		_event(World.Event.SPAWNED, TANK, ENEMY),
	]
	var snaps: Array[MatchSnapshot] = []
	for index: int in 203:
		var snap: MatchSnapshot = _queued(_with(events), ME, YARD, index % 2 * BUILD_TICKS)
		snap.upgrades[ME] = index % 4
		snaps.append(snap)
	for warm: int in 3:
		_watch.read(snaps[warm], ME)
	var before: int = roundi(Performance.get_monitor(Performance.OBJECT_COUNT))
	var offers: int = 0
	for index: int in range(3, snaps.size()):
		offers += int(_watch.read(snaps[index], ME))
	assert_int(roundi(Performance.get_monitor(Performance.OBJECT_COUNT))).is_equal(before)
	assert_int(offers).is_equal(200)
