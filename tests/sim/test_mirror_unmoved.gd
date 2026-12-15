extends GdUnitTestSuite
## P825 (ADR 0061 section 2, as amended 2026-12-01; plan 2026-12-01-separate-fields, "Harvest and
## yield"): mirror matches are untouched by whole fields. The seed-42 trajectory of each shipped
## mirror scenario, every mobile row but the harvesters of both players sent to the map centre at
## tick 0 (the harvesters work their fields), and played for 900 ticks, ends on the state hash it
## gave on `main` before P825. The pins were taken on `origin/main` at ef30cd64d with this file
## alone (the run on this tree gives the same four hashes).

## Re-taken for P697f (STATE_FORMAT 12, a layout re-pin): the row sections "field_best",
## "field_stall" and "field_near" joined the hash and every later section is fed under an index
## three higher. Each
## section's content hashed without its tag is equal to `origin/main`'s at 942d6ed85 after the 900
## ticks on all four maps; only the three new columns differ. Before: 3761639883923837411,
## 8394807321502105371, 3510035112849468906, -3366028778219846336.
## Re-taken for row 99 (FlowCache serves every working field an equal share of the slice; ADR 0008
## section 3's note): Heron Fords renew moved (6396323866777948913 before); the other three did not.
## FlowCache is the only rule in the diff.
## Re-taken for row 125 (neutral line-check stagger; STATE_FORMAT 13, line-check phase): the row
## column "stagger" and the player array "spawned" joined the hash and the line checks of every unit
## moved to `(tick + stagger) % period`, so all four moved. With the readers on the id again (a
## temporary switch) the four hashes are -7249646391381707800, 7569952884304689389,
## 237621770657108760 and -4303242717345192170, which differ from the ones below: the runs moved.
## Before: -6563198393201562020, -5340506452915374988, -4177142749026109532, 8256751848213021544.
## Re-taken for row 132 (retarget phase: the scan turn is `(tick + stagger) % period`, not the id):
## the Kestrel Flats pair and Curlew Crags moved; Heron Fords did not. With the scan on the id again
## (a temporary switch) the hashes are the ones above this note. Before: 2171975177263492274,
## -1792307905139580236, 4230932538160256221 (Heron Fords unchanged, -768654070236800232).
## Re-taken for P846 (the satellite upgrades): the type tables grew by one research type per
## faction. On all four scenarios only the "mission" section of the hash moved (it is sized by
## the type count); every other section (`WorldHash.hash_parts`) equals the one before.
## Re-taken for P266 (the transports and the drone squads, appended to both rosters): the type
## tables grew by two types per faction (28 to 30). On all four scenarios only the "mission"
## section moved, as for P846; every other section equals the one before. Before:
## -7365660365136449931, -1847938595636148404, -6455490846048573216, -5732190655001733660.
## Before: 8702994353448575258,
## -7970970925829924188, -674343118199740451, -768654070236800232.
const SEED: int = 42
const TICKS: int = 900
const BEFORE: Dictionary[String, int] = {
	"res://data/scenarios/skirmish_kestrel_flats_fossil_mirror.tres": -6710488406138603362,
	"res://data/scenarios/skirmish_kestrel_flats_renew_mirror.tres": 8299422948211280597,
	"res://data/scenarios/skirmish_curlew_crags_fossil_mirror.tres": 8435348894229130641,
	"res://data/scenarios/skirmish_heron_fords_renew_mirror.tres": 5983099650465040328,
}


func test_every_mirror_scenario_ends_on_its_hash_from_before_whole_fields() -> void:
	for path: String in BEFORE:
		var world: World = _play(path)
		assert_int(world.state_hash()).override_failure_message(path).is_equal(BEFORE[path])


@warning_ignore("integer_division")
func _play(path: String) -> World:
	var scenario: ScenarioDef = load(path) as ScenarioDef
	var world: World = World.from_scenario(scenario, DetRandom.create(SEED, DetRandom.STREAM_SIM))
	var loop: MatchLoop = MatchLoop.create(scenario, path, SEED, world)
	var queued: Array[Command] = []
	for player: int in [1, 2]:
		var ids: PackedInt32Array = PackedInt32Array()
		for row: int in world.unit_id.size():
			var type: int = world.type_index[row]
			if (
				world.owner[row] == player
				and world.type_speed[type] > 0
				and world.type_harvest[type] == 0
			):
				ids.append(world.unit_id[row])
		if not ids.is_empty():
			queued.append(Command.move(player, ids, world.map_w / 2, world.map_h / 2))
	for _tick: int in TICKS:
		loop.step(world, queued)
		queued = []
	return world
