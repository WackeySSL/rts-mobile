extends GdUnitTestSuite
## The standoff facts of `smoke_standoff.gd` (report only, row 206): their keys and window on a
## short match, and the wave launch and end bookkeeping on a hand-fed memory.

const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const Standoff: GDScript = preload("res://tests/smoke/smoke_standoff.gd")

const KEYS: Array[String] = [
	"army",
	"army_units",
	"at_cap",
	"credits",
	"front_still",
	"low_power",
	"queues_blocked",
	"queues_building",
	"queues_idle",
	"spawn_refused",
	"wave_samples",
	"waves",
]


func test_a_short_match_reports_the_window_for_each_ai() -> void:
	var levels: Array[String] = ["normal", "normal"]
	var record: Dictionary = Smoke.play(1, 900, "cross", levels)
	for player: Dictionary in record["players"]:
		var facts: Dictionary = player["closeout"]["standoff"]
		var keys: Array = facts.keys()
		keys.sort()
		assert_array(keys).is_equal(KEYS)
		# 900 ticks sampled every 150 from tick 0: ticks 150 to 900 (the run steps to 900).
		assert_int(facts["army"].size()).is_between(5, 7)
		assert_int(facts["credits"].size()).is_equal(facts["army"].size())
		var flags: int = facts["queues_idle"] + facts["queues_building"]
		assert_int(flags).is_less_equal(2 * facts["army"].size())
		assert_int(facts["front_still"]).is_less_equal(facts["wave_samples"])


## The window keeps the last WINDOW_TICKS / SAMPLE_TICKS samples only.
func test_the_window_drops_the_oldest_samples() -> void:
	var levels: Array[String] = ["normal", "normal"]
	var setup: Dictionary = Smoke.start(1, "cross", levels)
	var controllers: Array[AiController] = setup["controllers"]
	var world: World = setup["world"]
	var standoff: RefCounted = Standoff.new(controllers, PackedInt32Array([1, 2]))
	var memory: AiMemory = (controllers[0] as OpponentAi).memory
	memory.squad_role.resize(AiArmy.WAVE + 1)
	memory.squad_state.resize(AiArmy.WAVE + 1)
	for step: int in 30:
		world.tick = step * Standoff.SAMPLE_TICKS
		standoff.each_tick(world)
	var facts: Dictionary = standoff.facts(world, 0)
	assert_int(facts["army"].size()).is_equal(Standoff.WINDOW_TICKS / Standoff.SAMPLE_TICKS)


## A rise of the wave count opens a wave; a role of NONE closes it as a disband, RETREAT as a
## retreat; one still out at the end reads "field".
func test_waves_open_and_close_on_the_memory() -> void:
	var levels: Array[String] = ["normal", "normal"]
	var setup: Dictionary = Smoke.start(1, "cross", levels)
	var controllers: Array[AiController] = setup["controllers"]
	var world: World = setup["world"]
	var standoff: RefCounted = Standoff.new(controllers, PackedInt32Array([1, 2]))
	var memory: AiMemory = (controllers[0] as OpponentAi).memory
	memory.squad_role.resize(AiArmy.WAVE + 1)
	memory.squad_state.resize(AiArmy.WAVE + 1)
	memory.squad_launch_value.resize(AiArmy.WAVE + 1)
	memory.squad_launch_value[AiArmy.WAVE] = 4000
	_step(world, standoff, 10)
	memory.wave_count = 1
	memory.squad_role[AiArmy.WAVE] = 1
	memory.squad_state[AiArmy.WAVE] = AiMemory.SquadState.WAVE
	_step(world, standoff, 20)
	memory.squad_role[AiArmy.WAVE] = AiMemory.NONE
	_step(world, standoff, 30)
	memory.wave_count = 2
	memory.squad_role[AiArmy.WAVE] = 1
	_step(world, standoff, 40)
	memory.squad_state[AiArmy.WAVE] = AiMemory.SquadState.RETREAT
	_step(world, standoff, 50)
	memory.wave_count = 3
	memory.squad_state[AiArmy.WAVE] = AiMemory.SquadState.WAVE
	_step(world, standoff, 60)
	var waves: Array = standoff.facts(world, 0)["waves"]
	assert_int(waves.size()).is_equal(3)
	assert_array([waves[0]["launch"], waves[0]["end_tick"], waves[0]["end"]]).is_equal(
		[20, 30, "disband"]
	)
	assert_int(waves[0]["value"]).is_equal(4000)
	assert_array([waves[1]["end_tick"], waves[1]["end"]]).is_equal([50, "retreat"])
	assert_str(waves[2]["end"]).is_equal("field")
	assert_dict(standoff.facts(world, 5)).is_empty()


func _step(world: World, standoff: RefCounted, tick: int) -> void:
	world.tick = tick
	standoff.each_tick(world)
