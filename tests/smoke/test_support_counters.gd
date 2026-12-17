extends GdUnitTestSuite
## The support counters of the AI-vs-AI report (plan row ECO1a, ADR 0031 section 1): SmokeCount's
## `healed` (hp gained, by the repairer's type, from REPAIRED records) and `mine_kills` (kills
## credited to a mine layer's type from MINE_BLAST records), the kill order (a shot in the dying
## tick, a rupture, a blast, a splash, the last shooter), and the two summary columns. Crafted
## Worlds as in test_strike_counters.gd: the six rows of the Kestrel Flats scenario get new owners,
## types and places, each step is made by hand (the records the sim would write, then
## `after_step`), and nothing here runs a match except the one short hash check.

const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const SmokeCount: GDScript = preload("res://tests/smoke/smoke_count.gd")
const Summary: GDScript = preload("res://tests/smoke/balance_summary.gd")
const DUMMIES: Array[String] = ["dummy", "dummy"]
## Where the mine blast is, in milli-tiles, and a place far outside every radius used here.
const POINT: int = 10000
const FAR: int = 40000
## Rows, as `_put` gives them.
const LAYER: int = 0
const MEDIC: int = 1
const VICTIM: int = 2
const SHOOTER: int = 3
const OTHER: int = 4
const SPARE: int = 5

var _world: World
var _truck: int = -1
var _seeder: int = -1
var _medic: int = -1
var _rifle: int = -1
var _weapon: int = -1


func before_test() -> void:
	_world = Smoke.world_of(1, Smoke.FLATS)
	_truck = _world.type_ids.find(&"fossil_shot_truck")
	_seeder = _world.type_ids.find(&"renew_seeder")
	_medic = _world.type_ids.find(&"fossil_patchers")
	_rifle = _world.type_ids.find(&"rifle_squad")
	_weapon = _world.type_mine_weapon[_truck]
	assert_int(_world.unit_count()).is_equal(6)
	assert_int(_world.weapon_blast_milli[_weapon]).is_equal(1000)
	assert_bool(_world.type_mine_weapon[_seeder] != _weapon).is_true()
	_put(LAYER, 1, _truck, FAR, FAR)
	_put(MEDIC, 1, _medic, FAR, FAR)
	_put(VICTIM, 2, _rifle, POINT, POINT)
	_put(SHOOTER, 1, _rifle, FAR, FAR)
	_put(OTHER, 2, _rifle, FAR, FAR)
	_put(SPARE, 2, _rifle, FAR, FAR)


func test_the_new_keys_start_empty_and_are_in_the_player_counts() -> void:
	var counter: SmokeCount = SmokeCount.new(2)
	var counts: Dictionary = counter.player_counts(_world, 1)
	assert_dict(counts["healed"]).is_empty()
	assert_dict(counts["mine_kills"]).is_empty()
	assert_dict(counts["crushes"]).is_empty()


func test_a_medics_heals_sum_by_the_repairers_type() -> void:
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(_world)
	_step(
		counter,
		[
			_repaired(MEDIC, VICTIM, 30),
			_repaired(MEDIC, SHOOTER, 20),
			_repaired(LAYER, SHOOTER, 7),  # Any repairer row counts under its own type.
			_repaired(OTHER, SPARE, 11),  # Player 2's row: counted for player 2.
		]
	)
	_step(counter, [_repaired(MEDIC, SHOOTER, 5)])
	assert_dict(counter.healed[1]).is_equal({"fossil_patchers": 55, "fossil_shot_truck": 7})
	assert_dict(counter.healed[2]).is_equal({"rifle_squad": 11})
	var counts: Dictionary = counter.player_counts(_world, 1)
	assert_int(counts["healed"]["fossil_patchers"]).is_equal(55)
	assert_dict(counts["mine_kills"]).is_empty()


func test_a_repairer_that_is_not_a_known_row_is_skipped() -> void:
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(_world)
	_step(counter, [PackedInt32Array([World.Event.REPAIRED, 99999, 0, 0, 1, 1, 40, 0])])
	assert_dict(counter.healed[1]).is_empty()
	assert_dict(counter.healed[2]).is_empty()


## A CRUSHED record and the DIED after it in the same step (ADR 0070 section 5): the kill goes to
## the crusher's player and type, in `kills` and `crushes`, even over a shot in that tick and an
## older shooter; a DIED with no CRUSHED is no crush.
func test_a_crush_death_is_credited_to_the_crushers_type() -> void:
	var counter: SmokeCount = SmokeCount.new(2)
	_put(LAYER, 1, _world.type_ids.find(&"harvester"), POINT, POINT)
	counter.start(_world)
	_step(counter, [_shot(SHOOTER, VICTIM)])
	_step(counter, [_shot(SHOOTER, VICTIM), _crushed(VICTIM, LAYER), _died(VICTIM, POINT, POINT)])
	assert_dict(counter.kills[1]).is_equal({"harvester": 1})
	assert_dict(counter.crushes[1]).is_equal({"harvester": 1})
	assert_dict(counter.kills_by_layer[1]).is_equal({"ground": 1})
	assert_dict(counter.lost[2]).is_equal({"rifle_squad": 1})
	assert_dict(counter.crushes[2]).is_empty()
	assert_dict(counter.player_counts(_world, 1)["crushes"]).is_equal({"harvester": 1})
	_step(counter, [_shot(SHOOTER, OTHER), _died(OTHER, FAR, FAR)])
	assert_dict(counter.kills[1]).is_equal({"harvester": 1, "rifle_squad": 1})
	assert_dict(counter.crushes[1]).is_equal({"harvester": 1})


func test_a_mine_death_is_credited_to_the_layers_type() -> void:
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(_world)
	_step(counter, [_blast(1, POINT, POINT), _died(VICTIM, POINT + 600, POINT)])
	assert_dict(counter.kills[1]).is_equal({"fossil_shot_truck": 1})
	assert_dict(counter.mine_kills[1]).is_equal({"fossil_shot_truck": 1})
	assert_dict(counter.kills_by_layer[1]).is_equal({"ground": 1})
	assert_dict(counter.lost[2]).is_equal({"rifle_squad": 1})
	assert_dict(counter.mine_kills[2]).is_empty()


func test_the_blast_reach_is_the_weapons_radius_and_other_players_rows() -> void:
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(_world)
	# On the radius counts, one milli past it does not; a row of the mine's owner is not credited.
	_step(counter, [_blast(1, POINT, POINT), _died(VICTIM, POINT + 1000, POINT)])
	assert_int(counter.mine_kills[1].get("fossil_shot_truck", 0)).is_equal(1)
	_put(VICTIM, 2, _rifle, POINT, POINT + 1001)
	_step(counter, [_blast(1, POINT, POINT), _died(OTHER, POINT, POINT + 1001)])
	assert_int(counter.mine_kills[1]["fossil_shot_truck"]).is_equal(1)
	assert_dict(counter.kills[1]).is_equal({"fossil_shot_truck": 1})
	_step(counter, [_blast(1, POINT, POINT), _died(SHOOTER, POINT, POINT)])
	assert_int(counter.mine_kills[1]["fossil_shot_truck"]).is_equal(1)
	assert_dict(counter.mine_kills[2]).is_empty()


func test_a_renew_mine_is_credited_to_its_own_layer() -> void:
	_put(LAYER, 2, _seeder, FAR, FAR)
	_put(VICTIM, 1, _rifle, POINT, POINT)
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(_world)
	_step(counter, [_blast(2, POINT, POINT), _died(VICTIM, POINT + 1500, POINT, 1)])
	assert_dict(counter.mine_kills[2]).is_equal({"renew_seeder": 1})
	assert_dict(counter.kills[2]).is_equal({"renew_seeder": 1})


func test_a_blast_beats_the_last_shooter_and_a_shot_in_the_dying_tick_beats_a_blast() -> void:
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(_world)
	# Player 1's rifle shot the row earlier; the mine's blast in the dying tick takes the credit.
	_world.tick = 5
	_step(counter, [_shot(SHOOTER, VICTIM)])
	_step(counter, [_blast(1, POINT, POINT), _died(VICTIM, POINT, POINT)])
	assert_dict(counter.kills[1]).is_equal({"fossil_shot_truck": 1})
	assert_dict(counter.mine_kills[1]).is_equal({"fossil_shot_truck": 1})
	# A shot of the dying tick wins over the same blast: the rifle gets it, no mine kill.
	_put(OTHER, 2, _rifle, POINT, POINT)
	_step(counter, [_blast(1, POINT, POINT), _shot(SHOOTER, OTHER), _died(OTHER, POINT, POINT)])
	assert_dict(counter.kills[1]).is_equal({"fossil_shot_truck": 1, "rifle_squad": 1})
	assert_dict(counter.mine_kills[1]).is_equal({"fossil_shot_truck": 1})
	# Without a blast in reach the last shooter still gets an earlier shot, as before.
	_step(counter, [_shot(SHOOTER, SPARE)])
	_step(counter, [_blast(1, FAR, FAR), _died(SPARE, POINT, POINT)])
	assert_int(counter.kills[1]["rifle_squad"]).is_equal(2)
	assert_int(counter.mine_kills[1]["fossil_shot_truck"]).is_equal(1)


func test_a_rupture_beats_a_blast() -> void:
	var striker: int = _world.type_ids.find(&"fossil_strike")
	_put(MEDIC, 1, striker, FAR, FAR)
	var radius: int = _world.type_strike_radius[striker]
	assert_int(radius).is_greater(1000)
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(_world)
	var landing: int = _world.tick + 2
	_step(
		counter,
		[
			PackedInt32Array(
				[
					World.Event.STRIKE,
					_world.unit_id[MEDIC],
					POINT,
					POINT,
					Strike.Kind.RUPTURE,
					1,
					landing,
					0
				]
			)
		]
	)
	assert_int(_world.tick).is_equal(landing - 1)
	_step(counter, [_blast(1, POINT, POINT), _died(VICTIM, POINT, POINT)])
	assert_dict(counter.kills[1]).is_equal({"fossil_strike": 1})
	assert_dict(counter.mine_kills[1]).is_empty()


func test_a_weapon_shared_by_two_types_credits_no_blast() -> void:
	_world.type_mine_weapon[_seeder] = _weapon
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(_world)
	_step(counter, [_blast(1, POINT, POINT), _died(VICTIM, POINT, POINT)])
	assert_dict(counter.kills[1]).is_empty()
	assert_dict(counter.mine_kills[1]).is_empty()


func test_the_state_hash_is_the_same_with_and_without_the_counters() -> void:
	# Crafted records through the counter leave the World as it was.
	var before: String = World.hash_hex(_world.state_hash())
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(_world)
	_step(counter, [_repaired(MEDIC, VICTIM, 30), _blast(1, POINT, POINT)])
	_step(counter, [_died(VICTIM, POINT, POINT)])
	_world.tick -= 2
	assert_str(World.hash_hex(_world.state_hash())).is_equal(before)
	# A short match played with the counter ends on the hash of one played without it.
	var path: String = Smoke.scenario_path("cross", 1)
	var counted: World = Smoke.world_of(1, path)
	Smoke.attach_impl(counted)
	var seen: SmokeCount = SmokeCount.new(2)
	Smoke.run(
		counted, Smoke.loop_of(counted, 1, path), Smoke.controllers_of(1, path, DUMMIES), 45, seen
	)
	var bare: World = Smoke.world_of(1, path)
	Smoke.attach_impl(bare)
	Smoke.run(bare, Smoke.loop_of(bare, 1, path), Smoke.controllers_of(1, path, DUMMIES), 45)
	assert_str(World.hash_hex(counted.state_hash())).is_equal(World.hash_hex(bare.state_hash()))


func test_the_summary_has_healed_per_1000_credits_and_mine_kills_columns() -> void:
	var report: Dictionary = _report([_record(true)])
	var types: Dictionary = Summary.summarize(report, _roster(), false)["types"]
	var medic: Dictionary = types["fossil_patchers"]
	# 500 hp over 1000 credits: 500.00 per 1 000 credits, in hundredths.
	assert_int(medic["healed_per_1000_credits_x100"]).is_equal(50000)
	assert_int(medic["mine_kills"]).is_equal(0)
	assert_int(types["fossil_shot_truck"]["mine_kills"]).is_equal(3)
	assert_int(types["fossil_shot_truck"]["healed_per_1000_credits_x100"]).is_equal(0)
	assert_int(types["renew_seeder"]["mine_kills"]).is_equal(0)
	var reports: Array[Dictionary] = [report]
	var names: Array[String] = ["a.json"]
	var merged: Dictionary = Summary.build(reports, names, false)["report"]
	var text: String = Summary.markdown(merged)
	assert_str(text).contains("| Healed per 1 000 credits | Mine kills |")
	assert_str(text).contains("| fossil | fossil_patchers | 2 | ")
	assert_str(text).contains(" | 500.00 | 0 |\n| fossil | fossil_shot_truck | 1 | ")
	assert_str(text).contains(" | 0.00 | 3 |\n")


func test_an_older_report_without_the_keys_counts_zero() -> void:
	var report: Dictionary = _report([_record(false)])
	var types: Dictionary = Summary.summarize(report, _roster(), false)["types"]
	for type_id: String in types:
		assert_int(types[type_id]["healed_per_1000_credits_x100"]).is_equal(0)
		assert_int(types[type_id]["mine_kills"]).is_equal(0)
	# A schema 1 report is still refused by the loader, so only keys, never a schema, are added.
	assert_int(Smoke.SCHEMA).is_equal(2)


## The credit order when a splash (ECO1s2, ADR 0064 section 7) shares the dying tick with a rupture
## or a mine blast: a rupture, then a blast, then a splash. The counter reads the records through
## the same `after_step` the live path uses, so the cases below also hold with the splash IMPACT
## written before or after the MINE_BLAST. (The sim side needs no such case: damage only subtracts
## from hp, and `Sim.step` runs PROJECTILES (`Combat.advance_projectiles`, the splash) and then the
## rupture's landing (`Strike.run`, inside FIRE) in fixed phases, each over rows in ascending order;
## test_combat_splash's `test_the_same_match_twice_gives_the_same_hashes_with_splash_on` and
## `test_the_gdscript_and_native_runs_end_on_the_same_hash` prove the runs agree.)
func test_a_rupture_beats_a_splash_in_its_landing_tick() -> void:
	var striker: int = _world.type_ids.find(&"fossil_strike")
	_put(MEDIC, 1, striker, FAR, FAR)
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(_world)
	var landing: int = _world.tick + 2
	var strike: PackedInt32Array = PackedInt32Array(
		[
			World.Event.STRIKE,
			_world.unit_id[MEDIC],
			POINT,
			POINT,
			Strike.Kind.RUPTURE,
			1,
			landing,
			0
		]
	)
	_step(counter, [strike])
	_step(counter, [_splash(1, POINT, POINT), _died(VICTIM, POINT, POINT)])
	assert_dict(counter.kills[1]).is_equal({"fossil_strike": 1})
	# The same splash with no rupture in reach credits the gun: the splash rule is live here.
	_put(OTHER, 2, _rifle, FAR, FAR)
	_step(counter, [_splash(1, FAR, FAR), _died(OTHER, FAR, FAR)])
	assert_dict(counter.kills[1]).is_equal({"fossil_strike": 1, String(_gun_type()): 1})


func test_a_mine_blast_beats_a_splash_whichever_record_comes_first() -> void:
	for splash_first: bool in [false, true]:
		before_test()
		var counter: SmokeCount = SmokeCount.new(2)
		counter.start(_world)
		var records: Array[PackedInt32Array] = [_blast(1, POINT, POINT), _splash(1, POINT, POINT)]
		if splash_first:
			records.reverse()
		records.append(_died(VICTIM, POINT, POINT))
		_step(counter, records)
		var label: String = "splash first" if splash_first else "blast first"
		assert_dict(counter.kills[1]).override_failure_message(label).is_equal(
			{"fossil_shot_truck": 1}
		)
		assert_dict(counter.mine_kills[1]).override_failure_message(label).is_equal(
			{"fossil_shot_truck": 1}
		)


# --- helpers ---------------------------------------------------------------------------------


func _roster() -> Dictionary[String, Array]:
	var factions: Array[String] = ["fossil", "renew"]
	return Summary.rosters_of(factions)


func _put(row: int, owner: int, type: int, x: int, y: int) -> void:
	_world.owner[row] = owner
	_world.type_index[row] = type
	_world.pos_x[row] = x
	_world.pos_y[row] = y
	_world.hp[row] = 100
	_world.build_left[row] = 0
	_world.offline_until[row] = 0


## One step by hand: the records, then the tick moves on by one and the counter reads them.
func _step(counter: SmokeCount, records: Array[PackedInt32Array]) -> void:
	var events: PackedInt32Array = PackedInt32Array()
	for entry: PackedInt32Array in records:
		events.append_array(entry)
	_world.events = events
	_world.tick += 1
	counter.after_step(_world)


func _repaired(by: int, target: int, gained: int) -> PackedInt32Array:
	return PackedInt32Array(
		[
			World.Event.REPAIRED,
			_world.unit_id[by],
			_world.pos_x[target],
			_world.pos_y[target],
			_world.unit_id[target],
			_world.owner[target],
			gained,
			0
		]
	)


## `[MINE_BLAST, mine id, x, y, weapon, owner, 0, 0]` of a mine of `owner` whose layer type has the
## weapon of its faction.
func _blast(owner: int, x: int, y: int) -> PackedInt32Array:
	var weapon: int = _world.type_mine_weapon[_truck if owner == 1 else _seeder]
	return PackedInt32Array([World.Event.MINE_BLAST, 1, x, y, weapon, owner, 0, 0])


## A CRUSHED record of `victim` by `crusher` (ADR 0070 section 5).
func _crushed(victim: int, crusher: int) -> PackedInt32Array:
	return PackedInt32Array(
		[
			World.Event.CRUSHED,
			_world.unit_id[victim],
			_world.pos_x[victim],
			_world.pos_y[victim],
			_world.type_index[victim],
			_world.owner[victim],
			_world.unit_id[crusher],
			_world.owner[crusher]
		]
	)


func _shot(by: int, target: int) -> PackedInt32Array:
	return PackedInt32Array(
		[World.Event.SHOT, _world.unit_id[by], 0, 0, _world.unit_id[target], 0, 0, 0]
	)


## A DIED record of `row` at (x, y), with the row's type and `owner` (default the row's).
func _died(row: int, x: int, y: int, owner: int = -1) -> PackedInt32Array:
	return PackedInt32Array(
		[
			World.Event.DIED,
			_world.unit_id[row],
			x,
			y,
			_world.type_index[row],
			_world.owner[row] if owner < 0 else owner,
			0,
			0
		]
	)


## One two-player match record with the support maps (`with_keys`) or without (an older report).
func _record(with_keys: bool) -> Dictionary:
	var players: Array[Dictionary] = []
	for index: int in 2:
		var fossil: bool = index == 0
		var player: Dictionary = {
			"player": index + 1,
			"faction": "fossil" if fossil else "renew",
			"seat": "top" if fossil else "bottom",
			"ai": "opponent_fossil" if fossil else "opponent_renew",
			"level": "normal",
			"commands": 0,
			"produced": {"fossil_patchers": 2, "fossil_shot_truck": 1} if fossil else {},
			"free": {},
			"lost": {},
			"kills": {"fossil_shot_truck": 3} if fossil else {},
			"spent": {"fossil_patchers": 1000, "fossil_shot_truck": 500} if fossil else {},
			"structures": {},
		}
		if with_keys:
			player["healed"] = {"fossil_patchers": 500} if fossil else {}
			player["mine_kills"] = {"fossil_shot_truck": 3} if fossil else {}
		players.append(player)
	return {
		"seed": 1001,
		"scenario": "res://data/scenarios/skirmish_kestrel_flats.tres",
		"ticks": 8000,
		"end": "timeout",
		"winner": 0,
		"match_end_tick": 0,
		"state_hash": "%016x" % 7920,
		"dropped_commands": 0,
		"spawn_refused": 0,
		"flow_full_ticks": 0,
		"players": players,
	}


func _report(matches: Array[Dictionary]) -> Dictionary:
	return {
		"schema": 2,
		"status": "ok",
		"commit": "abc123",
		"impl": "native",
		"ticks_per_match": 8000,
		"seed_start": 1001,
		"matches_requested": matches.size(),
		"levels": ["normal", "normal"],
		"scenarios": "cross",
		"matches": matches.duplicate(true),
	}


## The id of the type that fires the shipped artillery gun (the one type a splash credits).
func _gun_type() -> StringName:
	var gun: int = _world.type_ids.find(&"artillery")
	assert_int(gun).is_greater_equal(0)
	return _world.type_ids[gun]


## A splash `[IMPACT, shell, x, y, 0, weapon, owner, radius 1000]` of the artillery gun.
func _splash(owner: int, x: int, y: int) -> PackedInt32Array:
	var weapon: int = _world.type_weapon[_world.type_ids.find(&"artillery")]
	return PackedInt32Array([World.Event.IMPACT, 2, x, y, 0, weapon, owner, 1000])
