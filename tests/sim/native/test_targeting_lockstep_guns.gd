extends GdUnitTestSuite
## The TARGETING kernel against its GDScript twin where guns come before other buildings (row 270;
## ADR 0013 section 4), compared like test_targeting_lockstep.gd (targeting_lockstep_rig.gd): the
## twin and the kernel end in the same full state, and the tally probe holds the twin to the rule
## worked out another way. The cases of the rule itself are in tests/sim/test_guns_first.gd.
## - 400 seeded states of LayerWorlds' roster, where three of the eight types count as buildings (a
##   footprint of 1: the gun, the flak and the unarmed scout), one phase each.
## - 32 seeded towns of the frozen units and buildings, 90 ticks under random waves.
## The floors are measured on the twin and set at about two thirds of the figure.

const Rig: GDScript = preload("res://tests/sim/support/targeting_lockstep_rig.gd")
const Orders: GDScript = preload("res://tests/sim/support/targeting_orders.gd")
const Layers: GDScript = preload("res://tests/sim/support/layer_worlds.gd")
const BuildingWorlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const TargetingWorlds: GDScript = preload("res://tests/sim/support/targeting_worlds.gd")
const STATES: int = 400
const TOWNS: int = 32
const TOWN_TICKS: int = 90
## The 400 states, measured: 1,088 picks the rule changed, 91 of them from a held building.
const FLOOR_GUNS: int = 725
const FLOOR_SWAPS: int = 60
## The 32 towns, measured: 62 and 8.
const FLOOR_TOWN_GUNS: int = 41
const FLOOR_TOWN_SWAPS: int = 5


func test_states_where_some_types_are_buildings_match_after_one_phase() -> void:
	var total: Dictionary[StringName, int] = Rig.empty_tally()
	for salt: int in STATES:
		var rig: RefCounted = Rig.new().setup(_state.bind(salt), Rig.ONLY)
		assert_array(rig.problems).is_empty()
		assert_str(rig.once()).override_failure_message("state %d" % salt).is_empty()
		Rig.add_to(total, rig.tally())
	assert_int(total[&"guns"]).is_greater(FLOOR_GUNS)
	assert_int(total[&"gun_swaps"]).is_greater(FLOOR_SWAPS)


func test_towns_match_under_random_waves() -> void:
	var total: Dictionary[StringName, int] = Rig.empty_tally()
	for salt: int in TOWNS:
		var mask: int = Rig.WITH_PORTED if salt % 2 == 1 else Rig.ONLY
		var rig: RefCounted = Rig.new().setup(_town.bind(salt), mask)
		assert_array(rig.problems).is_empty()
		var found: String = rig.run(TOWN_TICKS, Orders.random_waves.bind(salt, 4))
		assert_str(found).override_failure_message("town %d" % salt).is_empty()
		Rig.add_to(total, rig.tally())
	assert_int(total[&"guns"]).is_greater(FLOOR_TOWN_GUNS)
	assert_int(total[&"gun_swaps"]).is_greater(FLOOR_TOWN_SWAPS)


## A field drawn together to half its size, every row due.
@warning_ignore("integer_division")
static func _state(salt: int) -> World:
	var world: World = Layers.field(3000 + salt)
	world.prepare()
	world.retarget_period_ticks = 1
	for type: int in [Layers.GUN, Layers.FLAK, Layers.SCOUT]:
		world.type_foot_w[type] = 1
		world.type_armour[type] = World.Armour.LIGHT  # The same percent, as real buildings have.
	for row: int in world.unit_count():
		world.pos_x[row] = 6000 + world.pos_x[row] / 2
		world.pos_y[row] = 4000 + world.pos_y[row] / 2
	return world


## Two sides of six buildings and fourteen units each on a 28 x 20 map, mixed so that harmless
## buildings and guns are in reach together, with real sight.
static func _town(salt: int) -> World:
	var rng: DetRandom = DetRandom.create(salt, 43)
	var world: World = BuildingWorlds.open(28, 20)
	for player: int in [1, 2]:
		for at: int in 6:
			var id: String = "defence_turret" if at % 3 == 0 else "power_plant"
			var col: int = 2 + at * 4 + (player - 1) * 2
			var line: int = 7 + (player - 1) * 3 + rng.next_int(2)
			world.add_building(player, BuildingWorlds.type_of(world, id), col, line)
	for unit: int in 28:
		var id: String = ["light_tank", "rocket_squad", "rifle_squad"][rng.next_int(3)]
		var type: int = BuildingWorlds.type_of(world, id)
		var y: int = 3000 + rng.next_int(3000) + (unit % 2) * 11000
		world.add_unit(1 + unit % 2, type, 1000 + rng.next_int(26000), y)
	world.fog.visible.fill(0)
	TargetingWorlds.stamp_fog(world)
	return world
