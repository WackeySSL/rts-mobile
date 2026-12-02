extends GdUnitTestSuite
## A MOVE step that names its type orders every own mobile row of that type, armed or not (plan row
## P714: a mission's bot walks freed captives home); an empty type and every other action keep the
## combat-only rule, so no lesson script's orders change. On the Night Crew scenario, player 1 with
## two Rig Hands squads, a Flarejack and one Pump Crew row added by hand.

const SCENARIO: String = "res://data/scenarios/mission_c1m2.tres"
const LESSON_SCRIPTS: Array[String] = [
	"res://data/tutorial/basics_enemy.tres",
	"res://data/tutorial/air_enemy.tres",
	"res://data/tutorial/strikes_enemy.tres",
	"res://data/tutorial/support_enemy.tres",
]


func test_a_named_move_orders_an_unarmed_type_and_an_armed_one() -> void:
	var world: World = _world()
	var crew: int = _ids(world, &"ironward_crew")[0]
	var sent: Array[Command] = _think(world, TutorialStepDef.Action.MOVE, &"ironward_crew")
	assert_int(sent.size()).is_equal(1)
	assert_array(Array(sent[0].unit_ids)).is_equal([crew])
	sent = _think(world, TutorialStepDef.Action.MOVE, &"light_tank")
	assert_array(Array(sent[0].unit_ids)).is_equal(Array(_ids(world, &"light_tank")))


func test_an_empty_type_and_an_attack_move_keep_the_combat_rule() -> void:
	var world: World = _world()
	var crew: int = _ids(world, &"ironward_crew")[0]
	var sent: Array[Command] = _think(world, TutorialStepDef.Action.MOVE, &"")
	assert_int(sent.size()).is_equal(1)
	assert_int(sent[0].unit_ids.size()).is_equal(3)  # Two squads and the Flarejack.
	assert_bool(crew in Array(sent[0].unit_ids)).is_false()
	var attack: Array[Command] = _think(world, TutorialStepDef.Action.ATTACK_MOVE, &"ironward_crew")
	assert_array(attack).is_empty()  # Nothing armed of that type: the step waits.


## The lesson scripts' MOVE steps name armed types or none, so the new rule never applies to them.
func test_no_lesson_script_moves_an_unarmed_type() -> void:
	var armed: Dictionary[StringName, bool] = {}
	for path: String in ["res://data/factions/fossil.tres", "res://data/factions/renew.tres"]:
		for unit: UnitDef in (load(path) as FactionDef).roster:
			armed[unit.type_id] = unit.weapon != null and unit.harvest_capacity == 0
	for path: String in LESSON_SCRIPTS:
		for step: TutorialStepDef in (load(path) as TutorialScriptDef).steps:
			if step.action != TutorialStepDef.Action.MOVE or step.action_type == &"":
				continue
			(
				assert_bool(armed.get(step.action_type, false))
				. override_failure_message("%s %s" % [path, step.id])
				. is_true()
			)


func _world() -> World:
	var world: World = World.from_scenario(
		load(SCENARIO) as ScenarioDef, DetRandom.create(1, DetRandom.STREAM_SIM)
	)
	world.add_unit(1, world.type_ids.find(&"ironward_crew"), 8000, 36000)
	return world


func _ids(world: World, type_id: StringName) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	var type: int = world.type_ids.find(type_id)
	for row: int in world.unit_count():
		if world.owner[row] == 1 and world.type_index[row] == type:
			found.append(world.unit_id[row])
	found.sort()
	return found


func _think(world: World, action: int, type_id: StringName) -> Array[Command]:
	var def: TutorialScriptDef = TutorialScriptDef.new()
	var step: TutorialStepDef = TutorialStepDef.new()
	step.id = &"go"
	step.trigger = TutorialStepDef.Trigger.TICK
	step.action = action
	step.action_type = type_id
	step.target = TutorialStepDef.Target.TILE
	step.target_tile = Vector2i(5, 37)
	def.steps = [step]
	var ai: TutorialAi = TutorialAi.create(
		def, 1, DetRandom.create(1, DetRandom.STREAM_AI_BASE + 1)
	)
	var sent: Array[Command] = []
	ai.think(PlayerView.of(world, 1), sent)
	return sent
