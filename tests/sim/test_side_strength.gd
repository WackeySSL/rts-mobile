extends GdUnitTestSuite
## SideStrength (ADR 0069 section 2, plan row ADAPT2): one player's army value, armed-building value
## and harvesters, read from the World at its tick, fog or not, and nothing written back. The World
## is tests/ai's rig (two players: a Headquarters and two rifle squads each).

const Rig: GDScript = preload("res://tests/ai/support/ai_rig.gd")


## Player 1's totals: its two rifle squads, one at half its hit points; a tank; two harvesters; a
## complete turret (a site and a power plant, which has no weapon, add nothing); a dead harvester
## and every row of player 2 are not counted.
func test_the_totals_are_the_players_live_units_and_armed_buildings() -> void:
	var world: World = Rig.start()
	var rifle: int = Rig.type_of(world, "rifle_squad")
	var tank: int = Rig.type_of(world, "light_tank")
	var turret: int = Rig.type_of(world, "defence_turret")
	var squads: Array[int] = []
	for row: int in world.unit_count():
		if world.owner[row] == 1 and world.type_index[row] == rifle:
			squads.append(row)
	assert_int(squads.size()).is_equal(2)
	world.hp[squads[0]] = world.type_max_hp[rifle] / 2
	Rig.add_unit_of(world, 1, "light_tank", 12500, 12500)
	Rig.add_unit_of(world, 1, "harvester", 13500, 12500)
	Rig.add_unit_of(world, 1, "harvester", 14500, 12500)
	var dead: int = Rig.add_unit_of(world, 1, "harvester", 15500, 12500)
	world.hp[world.index_of(dead)] = 0
	Rig.give(world, 1, "defence_turret", 16, 4)
	Rig.give(world, 1, "power_plant", 20, 4)
	assert_int(world.type_cost[Rig.type_of(world, "power_plant")]).is_greater(0)
	var site: int = Buildings.add(world, 1, turret, 18, 4, false)
	world.build_left[world.index_of(site)] = 100
	Rig.add_unit_of(world, 2, "light_tank", 30500, 30500)
	var hash_before: int = world.state_hash()
	var strength: SideStrength = SideStrength.of(world, 1)
	assert_int(world.state_hash()).is_equal(hash_before)
	assert_int(strength.player).is_equal(1)
	assert_int(strength.tick).is_equal(world.tick)
	var half: int = (
		world.type_cost[rifle] * (world.type_max_hp[rifle] / 2) / world.type_max_hp[rifle]
	)
	assert_int(strength.army_value).is_equal(world.type_cost[rifle] + half + world.type_cost[tank])
	assert_int(strength.defence_value).is_equal(world.type_cost[turret])
	assert_int(strength.harvesters).is_equal(2)
	var other: SideStrength = SideStrength.of(world, 2)
	assert_int(other.army_value).is_equal(2 * world.type_cost[rifle] + world.type_cost[tank])
	assert_int(other.harvesters).is_equal(0)


## Fog does not change the read (it is a cap-only read, ADR 0069 section 2): the same totals whether
## player 2 has explored player 1's base or not.
func test_fog_does_not_change_the_read() -> void:
	var world: World = Rig.start()
	var dark: SideStrength = SideStrength.of(world, 1)
	Rig.explore_all(world)
	var lit: SideStrength = SideStrength.of(world, 1)
	assert_int(lit.army_value).is_equal(dark.army_value)
	assert_int(lit.defence_value).is_equal(dark.defence_value)
	assert_int(lit.harvesters).is_equal(dark.harvesters)
	assert_int(dark.army_value).is_greater(0)


## A player with no rows, or one outside the match, reads all zeros.
func test_an_empty_player_reads_zero() -> void:
	var world: World = Rig.start()
	for player: int in [0, 3]:
		var strength: SideStrength = SideStrength.of(world, player)
		assert_int(strength.army_value + strength.defence_value + strength.harvesters).is_equal(0)
