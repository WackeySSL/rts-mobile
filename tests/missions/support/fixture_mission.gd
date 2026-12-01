extends RefCounted
## The crafted fixture mission of the P713 suites (ADR 0056 section 12; docs/MISSION_AUTHORING.md),
## built in code so it never enters the catalog. 16 x 16 open grass; player 1 (local, no base) has
## four light tanks in group `strike` at (2, 2); player 2 (a script with no steps: it stands) has
## two rifle squads in group `camp` at (12, 12). PRIMARY: destroy `camp`. FAIL: keep at least one of
## `strike`; FAIL: a TIME_LIMIT of `LIMIT_TICKS`. Its bot sends every combat unit to the camp at
## once, which wins well inside the limit; with no orders the limit runs out and the mission is
## lost. Not a suite.

const RULES: String = "res://data/rules.tres"
const TANK: String = "res://data/units/light_tank.tres"
const RIFLE: String = "res://data/units/rifle_squad.tres"
const LIMIT_TICKS: int = 450
const CAMP: Vector2i = Vector2i(12, 12)


static func scenario() -> ScenarioDef:
	var made: ScenarioDef = ScenarioDef.new()
	made.map_size_tiles = Vector2i(16, 16)
	made.rules = load(RULES) as RulesDef
	made.player_count = 2
	made.local_player = 1
	made.spawns = [spawn(1, TANK, 4, Vector2i(2, 2), &"strike"), spawn(2, RIFLE, 2, CAMP, &"camp")]
	var rules: MissionRulesDef = MissionRulesDef.new()
	rules.check_period_ticks = 5
	rules.areas = [area(&"camp_yard", Vector2i(11, 11), Vector2i(4, 4))]
	rules.groups = [group(&"strike", 1), group(&"camp", 2)]
	var kill: MissionObjectiveDef = objective(&"kill", MissionObjectiveDef.Kind.DESTROY_GROUP)
	kill.group = &"camp"
	var keep: MissionObjectiveDef = objective(&"keep", MissionObjectiveDef.Kind.KEEP_GROUP)
	keep.role = MissionObjectiveDef.Role.FAIL
	keep.group = &"strike"
	keep.count = 1
	var limit: MissionObjectiveDef = objective(&"limit", MissionObjectiveDef.Kind.TIME_LIMIT)
	limit.role = MissionObjectiveDef.Role.FAIL
	limit.ticks = LIMIT_TICKS
	rules.objectives = [kill, keep, limit]
	rules.messages = [&"mission.fixture.message.go"]
	made.mission = rules
	return made


static func mission() -> MissionDef:
	var made: MissionDef = MissionDef.new()
	made.id = &"fixture"
	made.side = &"fossil"
	made.match_seed = 3
	var camp: TutorialScriptDef = TutorialScriptDef.new()
	camp.id = &"fixture_camp"
	made.opponents = [camp]
	return made


## The bot: one step at tick 0, every combat unit ATTACK_MOVE to the camp's tile.
static func bot() -> TutorialScriptDef:
	var made: TutorialScriptDef = TutorialScriptDef.new()
	made.id = &"fixture_bot"
	made.think_period = 5
	made.think_tick = 0
	var go: TutorialStepDef = TutorialStepDef.new()
	go.id = &"go"
	go.trigger = TutorialStepDef.Trigger.TICK
	go.action = TutorialStepDef.Action.ATTACK_MOVE
	go.target = TutorialStepDef.Target.TILE
	go.target_tile = CAMP
	made.steps = [go]
	return made


## The words the fixture names (the catalog's missions read data/missions/text_en.tres).
static func words() -> Dictionary[StringName, String]:
	var table: Dictionary[StringName, String] = {}
	for key: String in [
		"mission.fixture.title",
		"mission.fixture.hook",
		"mission.fixture.brief",
		"mission.fixture.kill",
		"mission.fixture.keep",
		"mission.fixture.limit",
		"mission.fixture.message.go",
	]:
		table[StringName(key)] = key
	return table


static func spawn(owner: int, path: String, count: int, tile: Vector2i, id: StringName) -> SpawnDef:
	var block: SpawnDef = SpawnDef.new()
	block.owner = owner
	block.unit = load(path) as UnitDef
	block.count = count
	block.origin_tile = tile
	block.columns = 2
	block.group = id
	return block


static func area(id: StringName, origin: Vector2i, size: Vector2i) -> MissionAreaDef:
	var def: MissionAreaDef = MissionAreaDef.new()
	def.id = id
	def.origin_tile = origin
	def.size_tiles = size
	return def


static func group(id: StringName, owner: int) -> MissionGroupDef:
	var def: MissionGroupDef = MissionGroupDef.new()
	def.id = id
	def.owner = owner
	return def


static func objective(id: StringName, kind: MissionObjectiveDef.Kind) -> MissionObjectiveDef:
	var def: MissionObjectiveDef = MissionObjectiveDef.new()
	def.id = id
	def.kind = kind
	def.text_key = StringName("mission.fixture.%s" % id)
	return def
