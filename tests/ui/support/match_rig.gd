extends RefCounted
## The main scene on a Skirmish, for the suites of the result screen, the pause menu and the
## two routes (plan P90). Not a suite. A suite that builds the scene through it calls
## `MenuRig.begin()` and `MenuRig.end()` itself (tests/project/test_menu_rig_scan.gd).

const DERRICK: String = DevRoutes.SKIRMISH_DERRICK
const LUMEN: String = DevRoutes.SKIRMISH_LUMEN
## The dummy of the side the player does not play.
const DUMMY_OF: Dictionary[String, String] = {
	DevRoutes.SKIRMISH_DERRICK: DevRoutes.DUMMY_RENEW,
	DevRoutes.SKIRMISH_LUMEN: DevRoutes.DUMMY_FOSSIL,
}


## A main scene of `suite` on `scenario_path` against that route's dummy, in the tree for two
## frames, with `local_player` as the player (a copy of the scenario when it is another than the
## scenario's). `before_add` (when valid) gets the scene before it enters the tree. The way
## `DevRoutes.open_main_with` makes it, without the scene change.
static func open(
	suite: GdUnitTestSuite,
	scenario_path: String = DERRICK,
	local_player: int = 1,
	before_add: Callable = Callable()
) -> Node:
	var main: Node = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = main.get_node("MatchRunner")
	var scenario: ScenarioDef = load(scenario_path)
	if scenario.local_player != local_player:
		scenario = scenario.duplicate()
		scenario.local_player = local_player
	runner.scenario = scenario
	var opponents: Array[AiDef] = [load(DUMMY_OF[scenario_path]) as AiDef]
	runner.opponents = opponents
	if before_add.is_valid():
		before_add.call(main)
	suite.add_child(main)
	await suite.await_idle_frame()
	await suite.await_idle_frame()
	return main


## Gives player `player` a complete Signal Mast and a power plant, each on the first tile round its
## Headquarters that `PlayerView.placement` accepts, and (with `publish`) plays a tick so the
## snapshot shows it: then its radar works (ADR 0062: a real skirmish starts without a radar
## building, and the full map opens only while it works; P842). For suites that open the full map
## on a real skirmish.
static func give_radar(main: Node, player: int = 1, publish: bool = true) -> void:
	var runner: MatchRunner = main.get_node("MatchRunner") as MatchRunner
	var world: World = runner.world
	var hq: Vector2i = Vector2i(-1, -1)
	for row: int in world.unit_id.size():
		if world.owner[row] == player and world.type_produces[world.type_index[row]] >= 0:
			hq = world.footprint_origin(row)
			break
	for id: StringName in [&"power_plant", &"fossil_radar"]:
		var type: int = world.type_ids.find(id)
		var view: PlayerView = PlayerView.of(world, player)
		var placed: bool = false
		for ring: int in range(2, 12):
			for dy: int in range(-ring, ring + 1):
				for dx: int in range(-ring, ring + 1):
					var at: Vector2i = hq + Vector2i(dx, dy)
					if not placed and view.placement(type, at.x, at.y) == Placement.Reason.OK:
						world.add_building(player, type, at.x, at.y)
						placed = true
		assert(placed, "no tile for %s" % id)
	if publish:
		runner.run_ticks(1)


## `main`'s own units, as ids: every row of player `player` that is not a building.
static func units_of(main: Node, player: int) -> PackedInt32Array:
	var snap: MatchSnapshot = (main.get_node("MatchRunner") as MatchRunner).snapshot
	var ids: PackedInt32Array = PackedInt32Array()
	for row: int in snap.unit_count():
		if snap.owner[row] == player and not WorldSort.is_building(snap, snap.type_index[row]):
			ids.append(snap.unit_id[row])
	return ids


## Ends the match the way the players do: each of `surrenderers` sends SURRENDER through the queue,
## and one tick plays. Winner: the one left, or 0 when both go at once.
static func end(main: Node, surrenderers: Array) -> void:
	for player: int in surrenderers:
		CommandQueue.submit(Command.surrender(player))
	(main.get_node("MatchRunner") as MatchRunner).run_ticks(1)
