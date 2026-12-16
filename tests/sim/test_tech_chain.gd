extends GdUnitTestSuite
## Row 245 (Michael, 2026-12-16): the start of each faction's tech chain is HQ, then the power
## plant, then the refinery, then the rest. The infantry halls open with the refinery, not with the
## power plant. Pinned per faction over the shipped roster (`data/factions/*.tres`) as the World
## loads it: the structures whose requirement is owned (or that need none) for a given set of owned
## buildings.

const CHAINS: Dictionary[String, Array] = {
	"fossil": ["headquarters", "power_plant", "refinery", "barracks"],
	"renew": ["renew_hq", "renew_power", "renew_refinery", "renew_barracks"],
}


func _world(faction: String) -> World:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.factions = [null, load("res://data/factions/%s.tres" % faction) as FactionDef]
	return World.from_scenario(scenario)


## The structure types of `world` that are open to a player who owns exactly `owned` (type ids):
## a STRUCTURES-tab type with a cost whose requirement is in `owned` or none.
func _open(world: World, owned: Array) -> Array[String]:
	var have: Array[int] = []
	for id: String in owned:
		have.append(world.type_ids.find(StringName(id)))
	var out: Array[String] = []
	for type: int in world.type_ids.size():
		if world.type_tab[type] != World.Tab.STRUCTURES or world.type_cost[type] <= 0:
			continue
		var need: int = world.type_requires[type]
		if need < 0 or have.has(need):
			out.append(String(world.type_ids[type]))
	out.sort()
	return out


func test_the_chain_opens_power_then_the_refinery_then_the_halls() -> void:
	for faction: String in CHAINS:
		var chain: Array = CHAINS[faction]
		var world: World = _world(faction)
		# Start: the HQ alone opens only the power plant.
		assert_array(_open(world, [chain[0]])).override_failure_message(faction).is_equal(
			[chain[1]]
		)
		# The power plant opens the refinery (and another power plant), not the hall.
		var after_power: Array[String] = _open(world, chain.slice(0, 2))
		var want: Array[String] = [String(chain[1]), String(chain[2])]
		want.sort()
		assert_array(after_power).override_failure_message(faction).is_equal(want)
		# The refinery opens the hall.
		assert_array(_open(world, chain)).override_failure_message(faction).contains([chain[3]])


func test_both_halls_require_their_factions_refinery() -> void:
	for faction: String in CHAINS:
		var chain: Array = CHAINS[faction]
		var hall: BuildingDef = load("res://data/units/%s.tres" % chain[3]) as BuildingDef
		assert_str(String(hall.requires.type_id)).is_equal(chain[2])
