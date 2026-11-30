extends RefCounted
## A small mission scenario for the P701 suites (ADR 0056): 16 x 16 open grass, player 1 with a
## barracks and two rifle squads in group `force`, player 2 with three light tanks in group
## `guards` (AI_KEEP) and a power plant in group `target`, the heavy tank in the roster; two areas,
## five objectives, two triggers (a TICK trigger with a SPAWN of two artillery into `guards`, a
## MESSAGE, a SET_FLAG and an ALLOW; an OBJECTIVE trigger after it), two messages and one forbidden
## type. Not a test suite.

const RULES: String = "res://data/rules.tres"
const RIFLE: String = "res://data/units/rifle_squad.tres"
const TANK: String = "res://data/units/light_tank.tres"
const HEAVY: String = "res://data/units/heavy_tank.tres"
const ARTILLERY: String = "res://data/units/artillery.tres"
const BARRACKS: String = "res://data/units/barracks.tres"
const POWER: String = "res://data/units/power_plant.tres"


static func scenario() -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(16, 16)
	scenario.rules = load(RULES) as RulesDef
	scenario.player_count = 2
	scenario.spawns = [
		spawn(1, BARRACKS, 1, Vector2i(1, 1), &""),
		spawn(1, RIFLE, 2, Vector2i(2, 5), &"force"),
		spawn(2, TANK, 3, Vector2i(10, 10), &"guards"),
		spawn(2, POWER, 1, Vector2i(13, 13), &"target"),
	]
	scenario.roster = [load(HEAVY) as UnitDef]
	scenario.mission = mission()
	return scenario


static func mission() -> MissionRulesDef:
	var rules: MissionRulesDef = MissionRulesDef.new()
	rules.check_period_ticks = 3
	rules.areas = [area(&"yard", Vector2i(9, 9), Vector2i(3, 2)), area(&"home", Vector2i(0, 0))]
	rules.groups = [
		group(&"force", 1, 0),
		group(&"guards", 2, MissionGroupDef.Flag.AI_KEEP),
		group(&"target", 2, 0),
	]
	var kill: MissionObjectiveDef = objective(&"kill", MissionObjectiveDef.Kind.DESTROY_GROUP)
	kill.group = &"target"
	var hold: MissionObjectiveDef = objective(&"hold", MissionObjectiveDef.Kind.HOLD_AREA)
	hold.area = &"yard"
	hold.ticks = 90
	hold.consecutive = true
	hold.starts_hidden = true
	var keep: MissionObjectiveDef = objective(&"keep", MissionObjectiveDef.Kind.KEEP_GROUP)
	keep.role = MissionObjectiveDef.Role.FAIL
	keep.group = &"force"
	keep.count = 1
	var visit: MissionObjectiveDef = objective(&"visit", MissionObjectiveDef.Kind.VISIT)
	visit.role = MissionObjectiveDef.Role.BONUS
	visit.areas = [&"home", &"yard"]
	visit.unit_type = &"rifle_squad"
	var collect: MissionObjectiveDef = objective(&"collect", MissionObjectiveDef.Kind.DESTROY_ALL)
	collect.owner = 2
	collect.buildings_only = true
	collect.area = &"yard"
	rules.objectives = [kill, hold, keep, visit, collect]
	var wave: MissionTriggerDef = MissionTriggerDef.new()
	wave.id = &"wave"
	wave.tick = 30
	var spawn_action: MissionActionDef = MissionActionDef.new()
	spawn_action.kind = MissionActionDef.Kind.SPAWN
	spawn_action.group = &"guards"
	spawn_action.tile = Vector2i(15, 0)
	spawn_action.target_tile = Vector2i(8, 8)
	spawn_action.order = World.Order.ATTACK_MOVE
	spawn_action.spawns = [spawn(0, ARTILLERY, 2, Vector2i.ZERO, &"")]
	spawn_action.spawns[0].columns = 2
	var message: MissionActionDef = MissionActionDef.new()
	message.index = 1
	var flag: MissionActionDef = MissionActionDef.new()
	flag.kind = MissionActionDef.Kind.SET_FLAG
	flag.index = 3
	flag.value = 1
	var allow: MissionActionDef = MissionActionDef.new()
	allow.kind = MissionActionDef.Kind.ALLOW
	allow.player = 1
	allow.unit_type = &"heavy_tank"
	allow.value = 1
	wave.actions = [spawn_action, message, flag, allow]
	var reveal: MissionTriggerDef = MissionTriggerDef.new()
	reveal.id = &"reveal"
	reveal.condition = MissionTriggerDef.Condition.OBJECTIVE
	reveal.objective = &"kill"
	reveal.after = &"wave"
	reveal.delay_ticks = 15
	reveal.repeat = 45
	reveal.max_fires = 2
	var show: MissionActionDef = MissionActionDef.new()
	show.kind = MissionActionDef.Kind.OBJECTIVE
	show.objective = &"hold"
	reveal.actions = [show]
	rules.triggers = [wave, reveal]
	rules.messages = [&"mission.test.start", &"mission.test.wave"]
	rules.forbidden_players = PackedInt32Array([1])
	rules.forbidden_types = [&"heavy_tank"]
	return rules


static func spawn(owner: int, path: String, count: int, tile: Vector2i, id: StringName) -> SpawnDef:
	var block: SpawnDef = SpawnDef.new()
	block.owner = owner
	block.unit = load(path) as UnitDef
	block.count = count
	block.origin_tile = tile
	block.columns = 3
	block.group = id
	return block


static func area(id: StringName, origin: Vector2i, size: Vector2i = Vector2i.ONE) -> MissionAreaDef:
	var def: MissionAreaDef = MissionAreaDef.new()
	def.id = id
	def.origin_tile = origin
	def.size_tiles = size
	return def


static func group(id: StringName, owner: int, flags: int) -> MissionGroupDef:
	var def: MissionGroupDef = MissionGroupDef.new()
	def.id = id
	def.owner = owner
	def.flags = flags
	return def


static func objective(id: StringName, kind: MissionObjectiveDef.Kind) -> MissionObjectiveDef:
	var def: MissionObjectiveDef = MissionObjectiveDef.new()
	def.id = id
	def.kind = kind
	def.text_key = StringName("mission.test.%s" % id)
	return def
