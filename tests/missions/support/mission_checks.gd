extends RefCounted
## The mission data test's rules (plan row P713, ADR 0056 sections 2, 3, 10 and 12): what
## `MissionRules.problems` cannot check without a World, a path search, the words table or the
## catalog. `problems` checks one mission and its scenario, `catalog_problems` the shipped catalog
## and every mission in it. Each returns one line per broken rule, empty when all hold. Not a suite.
##
## Per mission: `MissionRules.problems`; the words of the title, hook, briefing, every objective and
## every message present; one opponent (and level) per seat but the local one; every spawn and
## every SPAWN block with no jitter, on the map and on a cell its move class can stand on; every
## SPAWN arrival and every order's target tile on a ground cell; every area with a cell a ground
## unit reaches from the local player's first unit (a BFS over the loaded World's `move_cost`,
## TRACKED or FOOT); and per side the scripted units (spawns and SPAWN blocks, no buildings) at most
## `UNITS_PER_SIDE`, so production keeps room inside the 150-unit budget, the captives counted on
## the local player's side (passenger records count toward the unit cap); and (P713b) every
## site's muster tile a cell a foot unit can stand on, and every item a cell within its
## `pick_reach` a foot unit reaches, its `pick_reach` at least `HOUSE_REACH` on a house cell.
## Per catalog: `MissionCatalog.problem`, each mission's files where ADR 0056 section 2 puts them,
## and no two missions of a chapter with the same main goal kind (the kind of the first PRIMARY).

const UNITS_PER_SIDE: int = 110
## ADR 0056 section 7: an item on a house cell (blocked) is taken from beside the house.
const HOUSE_REACH: int = 1500
const HOUSE: String = "H"
const PARTS: Array[String] = ["title", "hook", "brief"]
const GROUND: Array[int] = [World.MoveClass.TRACKED, World.MoveClass.FOOT]


static func problems(
	mission: MissionDef, scenario: ScenarioDef, words: Dictionary[StringName, String]
) -> PackedStringArray:
	var out: PackedStringArray = MissionRules.problems(scenario)
	if scenario == null or scenario.mission == null:
		out.append("%s has no scenario with a mission" % mission.id)
		return out
	if not out.is_empty():
		return out  # The World below would load no mission.
	var rules: MissionRulesDef = scenario.mission
	for part: String in PARTS:
		_word(StringName(mission.text_key(part)), words, out)
	for objective: MissionObjectiveDef in rules.objectives:
		_word(objective.text_key, words, out)
		if words.has(objective.text_key):
			_numbers(objective, scenario, words[objective.text_key], out)
	for message: StringName in rules.messages:
		_word(message, words, out)
	var world: World = World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
	var seats: int = world.player_count - 1
	if mission.opponents.size() != seats or mission.opponent_levels.size() > seats:
		out.append("%d opponents for %d seats" % [mission.opponents.size(), seats])
	for at: int in mission.opponents.size():
		if mission.opponents[at] == null:
			out.append("opponent %d is null" % at)
	var units: PackedInt32Array = PackedInt32Array()
	units.resize(world.player_count + 1)
	for spawn: SpawnDef in scenario.spawns:
		_check_block(world, spawn, spawn.origin_tile, out)
		if not (spawn.unit is BuildingDef) and spawn.owner < units.size():
			units[spawn.owner] += spawn.count
	var owners: Dictionary[StringName, int] = {}
	for group: MissionGroupDef in rules.groups:
		owners[group.id] = group.owner
	for trigger: MissionTriggerDef in rules.triggers:
		for action: MissionActionDef in trigger.actions:
			_check_action(world, action, owners, units, out)
	for site: MissionCaptiveDef in rules.captives:
		var local: int = scenario.local_player
		units[local] += site.count if local < units.size() else 0
		var muster: Vector2i = site.muster_tile
		var at: Vector2i = muster * World.MILLI_PER_TILE + Vector2i.ONE * World.TILE_CENTRE
		if not _stands(world, at.x, at.y, World.MoveClass.FOOT):
			out.append("site %s musters on a cell a foot unit cannot stand on" % site.id)
	for player: int in range(1, units.size()):
		if units[player] > UNITS_PER_SIDE:
			out.append("player %d has %d scripted units" % [player, units[player]])
	_check_areas(world, scenario, rules, out)
	_check_buildings(scenario, out)
	return out


## The catalog's problem, then every mission's files, rules and words, then the main goal rule.
static func catalog_problems(catalog: MissionCatalog) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var problem: String = catalog.problem()
	if problem != "":
		out.append(problem)
	var words: Dictionary[StringName, String] = MissionText.resolved()
	for chapter: MissionChapterDef in catalog.chapters:
		var kinds: Array[int] = []
		for mission: MissionDef in chapter.missions:
			var want: String = "res://data/scenarios/mission_%s.tres" % mission.id
			if mission.scenario_path != want or not ResourceLoader.exists(want):
				out.append("%s: no scenario at %s" % [mission.id, want])
				continue
			var scenario: ScenarioDef = load(want) as ScenarioDef
			var map: String = "res://data/maps/mission_%s.tres" % mission.id
			if scenario.map == null or scenario.map.resource_path != map:
				out.append("%s: its map is not %s" % [mission.id, map])
			out.append_array(problems(mission, scenario, words))
			kinds.append(main_goal(scenario))
		out.append_array(main_goal_problems(chapter.number, kinds))
	return out


## The kind of the first PRIMARY objective, -1 when there is none.
static func main_goal(scenario: ScenarioDef) -> int:
	for objective: MissionObjectiveDef in scenario.mission.objectives:
		if objective.role == MissionObjectiveDef.Role.PRIMARY:
			return objective.kind
	return -1


## One line per main goal kind that two missions of chapter `number` share.
static func main_goal_problems(number: int, kinds: Array[int]) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for at: int in kinds.size():
		if kinds.find(kinds[at]) != at:
			out.append("chapter %d: two missions share main goal kind %d" % [number, kinds[at]])
	return out


## Each number written in digits in an objective's line ("Collect 1,500 credits", "Bring 3 of the
## 4 crew", "Get 2 of the 3 Tankers") is one of its targets in data: its count, its amount, its
## captive site's count, its group's size at the start, its time in whole minutes or its number of
## areas (a VISIT, P730), so the line and the data cannot drift (P714).
@warning_ignore("integer_division")
static func _numbers(
	objective: MissionObjectiveDef, scenario: ScenarioDef, line: String, out: PackedStringArray
) -> void:
	var rules: MissionRulesDef = scenario.mission
	var targets: Array[int] = [objective.count, objective.amount, objective.areas.size()]
	if objective.group != &"":
		var size: int = 0
		for spawn: SpawnDef in scenario.spawns:
			if spawn.group == objective.group:
				size += spawn.count
		targets.append(size)
	if objective.ticks > 0:
		targets.append(objective.ticks / (60 * Sim.TICK_RATE))
	for site: MissionCaptiveDef in rules.captives:
		if site.id == objective.site:
			targets.append(site.count)
	for found: RegExMatch in RegEx.create_from_string("\\d[\\d,]*").search_all(line):
		var number: int = int(found.get_string().replace(",", ""))
		if number not in targets:
			out.append("%s says %d, not a target of its objective" % [objective.text_key, number])


## Every building the scenario places (a SPAWN never places one: MissionRules) stands where a
## player could build it: each footprint cell on the map, on `buildable` terrain and on no ore, all
## its cells on one level and none on a ramp, and no two footprints overlap (P716).
static func _check_buildings(scenario: ScenarioDef, out: PackedStringArray) -> void:
	var map: MapDef = scenario.map
	if map == null:
		return
	var terrain: Dictionary[String, TerrainDef] = {}
	for def: TerrainDef in map.terrain.terrains:
		terrain[def.symbol] = def
	var size: Vector2i = map.size_tiles()
	var taken: Dictionary[Vector2i, String] = {}
	for spawn: SpawnDef in scenario.spawns:
		var building: BuildingDef = spawn.unit as BuildingDef
		if building == null:
			continue
		var label: String = "%s at %s" % [building.type_id, spawn.origin_tile]
		if spawn.count != 1:
			out.append("%s: a building block of %d" % [label, spawn.count])
		var levels: Dictionary[String, bool] = {}
		for dy: int in building.footprint.y:
			for dx: int in building.footprint.x:
				var cell: Vector2i = spawn.origin_tile + Vector2i(dx, dy)
				if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
					out.append("%s: cell %s is off the map" % [label, cell])
					continue
				var def: TerrainDef = terrain.get(map.rows[cell.y][cell.x])
				if def == null or not def.buildable or def.id == &"ore":
					out.append("%s: cell %s is not buildable ground" % [label, cell])
				var level: String = (
					map.heights[cell.y][cell.x] if cell.y < map.heights.size() else "0"
				)
				levels[level] = true
				if level == "r":
					out.append("%s: cell %s is on a ramp" % [label, cell])
				if taken.has(cell):
					out.append("%s: cell %s is under %s too" % [label, cell, taken[cell]])
				taken[cell] = label
		if levels.size() > 1:
			out.append("%s: its footprint spans two levels" % label)


static func _word(
	key: StringName, words: Dictionary[StringName, String], out: PackedStringArray
) -> void:
	if not words.has(key) or words[key] == "":
		out.append("no words for %s" % key)
		return
	var left: RegExMatch = RegEx.create_from_string("\\{[a-z][a-z0-9_]*\\}").search(words[key])
	if left != null:  # A `{type_id}` no faction or mission type names.
		out.append("%s names %s, no unit's type id" % [key, left.get_string()])


## A block of `spawn.count` units from `origin`, `spawn.columns` per line at `spacing`, as WorldLoad
## places it: no jitter, every unit on the map on a cell of its move class.
@warning_ignore("integer_division")
static func _check_block(
	world: World, spawn: SpawnDef, origin: Vector2i, out: PackedStringArray
) -> void:
	if spawn.jitter != 0:
		out.append("a spawn of %s has jitter" % spawn.unit.type_id)
	if spawn.unit is BuildingDef:
		return
	var type: int = world.type_ids.find(spawn.unit.type_id)
	var columns: int = maxi(spawn.columns, 1)
	for slot: int in spawn.count:
		var x: int = (
			origin.x * World.MILLI_PER_TILE + World.TILE_CENTRE + slot % columns * spawn.spacing
		)
		var y: int = (
			origin.y * World.MILLI_PER_TILE + World.TILE_CENTRE + slot / columns * spawn.spacing
		)
		if not _stands(world, x, y, world.type_move_class[type]):
			out.append(
				"a %s of a spawn stands off the map or on a blocked cell" % spawn.unit.type_id
			)
			return


static func _check_action(
	world: World,
	action: MissionActionDef,
	owners: Dictionary[StringName, int],
	units: PackedInt32Array,
	out: PackedStringArray
) -> void:
	if action.kind == MissionActionDef.Kind.SPAWN:
		for block: SpawnDef in action.spawns:
			_check_block(world, block, action.tile, out)
			var owner: int = owners.get(action.group, 0)
			if owner < units.size():
				units[owner] += block.count
	if action.kind == MissionActionDef.Kind.SPAWN or action.kind == MissionActionDef.Kind.ORDER:
		for tile: Vector2i in [action.tile, action.target_tile]:
			var x: int = tile.x * World.MILLI_PER_TILE + World.TILE_CENTRE
			var y: int = tile.y * World.MILLI_PER_TILE + World.TILE_CENTRE
			if not (_stands(world, x, y, GROUND[0]) or _stands(world, x, y, GROUND[1])):
				out.append("an action's tile %s is no ground cell" % tile)


## Whether (x, y) milli-tiles is on the map and passable for `move_class`.
static func _stands(world: World, x: int, y: int, move_class: int) -> bool:
	if x < 0 or y < 0 or x >= world.map_w or y >= world.map_h:
		return false
	return world.is_passable(world.cell_of(x, y), move_class)


## Every area has a cell reached by TRACKED or FOOT from the local player's first unit.
static func _check_areas(
	world: World, scenario: ScenarioDef, rules: MissionRulesDef, out: PackedStringArray
) -> void:
	var home: int = -1
	for row: int in world.unit_count():
		var unit: bool = world.type_foot_w[world.type_index[row]] == 0
		if unit and world.owner[row] == scenario.local_player:
			home = world.cell_of(world.pos_x[row], world.pos_y[row])
			break
	if home < 0:
		if not rules.areas.is_empty():
			out.append("the local player has no unit to reach the areas from")
		return
	var reached: Array[PackedByteArray] = []
	for move_class: int in GROUND:
		reached.append(reach(world, home, move_class))
	for area: MissionAreaDef in rules.areas:
		var found: bool = false
		for y: int in range(area.origin_tile.y, area.origin_tile.y + area.size_tiles.y):
			for x: int in range(area.origin_tile.x, area.origin_tile.x + area.size_tiles.x):
				var cell: int = y * world.map_cols + x
				found = found or reached[0][cell] == 1 or reached[1][cell] == 1
		if not found:
			out.append("area %s cannot be reached by a ground unit" % area.id)
	for item: MissionItemDef in rules.items:
		_check_item(world, scenario, item, reached[1], out)


## An item is taken from a cell within its `pick_reach` (from its cell's centre) that a foot unit
## reaches, and from beside the house when it lies on a house cell.
@warning_ignore("integer_division")
static func _check_item(
	world: World,
	scenario: ScenarioDef,
	item: MissionItemDef,
	foot: PackedByteArray,
	out: PackedStringArray
) -> void:
	var centre: Vector2i = item.cell * World.MILLI_PER_TILE + Vector2i.ONE * World.TILE_CENTRE
	var span: int = item.pick_reach / World.MILLI_PER_TILE + 1
	var near: bool = false
	for y: int in range(maxi(item.cell.y - span, 0), mini(item.cell.y + span + 1, world.map_rows)):
		for x: int in range(
			maxi(item.cell.x - span, 0), mini(item.cell.x + span + 1, world.map_cols)
		):
			var at: Vector2i = (
				Vector2i(x, y) * World.MILLI_PER_TILE + Vector2i.ONE * World.TILE_CENTRE
			)
			var reach_ok: bool = (at - centre).length_squared() <= item.pick_reach * item.pick_reach
			near = near or (reach_ok and foot[y * world.map_cols + x] == 1)
	if not near:
		out.append("item %s cannot be picked up by a foot unit" % item.id)
	var map: MapDef = scenario.map
	var on_house: bool = map != null and map.rows[item.cell.y][item.cell.x] == HOUSE
	if on_house and item.pick_reach < HOUSE_REACH:
		out.append("item %s lies in a house with a pick_reach under 1,500" % item.id)


## The cells `move_class` reaches from `home` over the World's passability (8 neighbours).
static func reach(world: World, home: int, move_class: int) -> PackedByteArray:
	var cols: int = world.map_cols
	var cells: int = cols * world.map_rows
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(cells)
	if not world.is_passable(home, move_class):
		return seen
	var queue: PackedInt32Array = PackedInt32Array([home])
	seen[home] = 1
	var at: int = 0
	while at < queue.size():
		var cell: int = queue[at]
		at += 1
		for dy: int in [-1, 0, 1]:
			for dx: int in [-1, 0, 1]:
				var x: int = cell % cols + dx
				var y: int = cell / cols + dy
				if x < 0 or y < 0 or x >= cols or y >= world.map_rows:
					continue
				var next: int = y * cols + x
				if seen[next] == 0 and world.is_passable(next, move_class):
					seen[next] = 1
					queue.append(next)
	return seen
