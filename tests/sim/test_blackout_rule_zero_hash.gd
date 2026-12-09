extends GdUnitTestSuite
## The vision cut at rule 0 is bit for bit what main did before P573 (plan row P573, ADR 0047
## section 6): a match in which a Dusk Array blacks a building out, run on the rig of
## strike_worlds.gd with the rule left at its default 0, ends on the state hash that the commit
## before the cut (47d3f7c5) gave for the same match, in the GDScript twin and in the FOG kernel.
## The rule at 1 gives another one, so the comparison is not blind to what the cut writes
## (`fog_cell` of the cut rows). The match: the array of player 1 fires at the point of the rig
## with a shed of player 2 on it and a tank of player 1 two tiles off, then 60 more ticks.
## A re-pin of MAIN_HASH (a change that moves the rig's match on purpose) means recomputing the
## hash on the parent commit of that change, never on the change itself.

const Strikes: GDScript = preload("res://tests/sim/support/strike_worlds.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
## The state hash of the match at the end, taken on 47d3f7c5 (before P573). Re-taken for P681 (named
## exception 27, STATE_FORMAT 8: `height` joined the map digest and the standard terrain set grew by
## two terrains) on the commit before P573 plus that change: it was 2b3574a3487db245 before.
## Re-taken for P791 (exceptions 10 and 32, STATE_FORMAT 9: the two drive-out row columns joined
## the hash, all 0 here) the same way: it was 3a6175ca1465d21d before. Re-taken for P701 (exceptions
## 10 and 29, STATE_FORMAT 10: the section `mission`; every other section is as before,
## test_mission_no_drift): it was fa6edfb0fb2500bc before. Re-taken for P852
## (exceptions 10 and 34, STATE_FORMAT 11: the row column `deploy_cell`, all 0, and the deploy type
## tables joined): it was 8c236974303b463c before, and the same rig on main 018eae4e still gives it.
## Re-taken for P697f (STATE_FORMAT 12: the row columns `field_best`, `field_stall` and
## `field_near` joined the hash): it was 3e9e7652bb3db60e before, which the rig still gives on
## `origin/main` at 942d6ed85; each section's content without its tag is equal there in both
## implementations, only the three new columns differ.
## Re-taken for row 125 (STATE_FORMAT 13: the row column `stagger` and the player array `spawned`
## joined the hash): it was 113e91b7c167a2cb before. With the line-check readers on the id again (a
## temporary switch) the match gives the same hash, in both implementations, so the move is the
## state format alone.
const MAIN_HASH: String = "c0db3078a4d4ed18"
const TICKS: int = 61


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## The match with the rule set to `rule` (-1: left alone, which is the only thing main can do).
func _match(impl: int, rule: int) -> World:
	var world: World = Strikes.world(false)
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.FOG)).is_empty()
	Strikes.run_to(world, Strikes.fire_tick(world, Strikes.ARRAY))
	world.add_building(2, Strikes.type_of(world, "shed"), 15, 10)
	Strikes.add(world, 1, "tank", 17500, 10500)
	Strikes.stamp(world)
	if rule >= 0:
		world.set(&"blackout_sight_cut", rule)
	Strikes.step(world, [Strikes.fire(Strikes.ARRAY)])
	for _step: int in TICKS - 1:
		Strikes.step(world)
	return world


func test_a_match_with_a_blackout_at_rule_zero_has_the_hash_of_main(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _match(impl, -1)
	assert_int(world.offline_until[world.index_of(6)]).is_greater(0)  # The shed was blacked out.
	assert_str(World.hash_hex(world.state_hash())).is_equal(MAIN_HASH)


func test_the_rule_at_one_gives_another_hash_on_the_same_match(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _match(impl, 1)
	assert_int(world.fog_cell[world.index_of(6)]).is_equal(-1)
	assert_str(World.hash_hex(world.state_hash())).is_not_equal(MAIN_HASH)
