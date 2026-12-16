extends GdUnitTestSuite
## The FOG kernel against its GDScript twin on a map with relief (plan row P682, ADR 0055 section 4,
## ADR 0013 section 4): the sight rule, a viewer on low ground that does not fly stamps no HIGH or
## CLIFF cell, in `FogGrid.stamp` and in core/fog.cpp. Two Worlds are built by one function
## (fog_worlds.gd `relief`: the seed-42 arena cut into plateaus with ramps, one type a flier), the
## first stepped with the GDScript phases and the second with the C++ kernel, and after every tick
## the state hash and the full state are compared (fog_lockstep_rig.gd), as the walk of the
## FogTallyProbe holds the twin to the rule from World.height alone.
## 900 ticks with FOG alone in C++, 900 under random waves with every phase the library has,
## 900 on changed rules (every rule int +3 and the cadence moved, so a value written as a C++
## literal fails; `sight_up_tiles` is then 3, so it runs the reach up a cliff:
## `seen_up`), and 900 under random walkers that jump rows across the heights, to the edges
## and off the map, and kill and add units. `hidden` counts the cells a viewer was refused: a run
## that never reached the rule fails.
##
## Floors are about two thirds of the figures measured on this PR's head (beside each set).

const Rig: GDScript = preload("res://tests/sim/support/fog_lockstep_rig.gd")
const Orders: GDScript = preload("res://tests/sim/support/fog_orders.gd")
const Worlds: GDScript = preload("res://tests/sim/support/fog_worlds.gd")
const TICKS: int = 900
## The plain run with FOG alone in C++ (measured: 2,959 restamps, 751,800 covered, 109,317 hidden
## cells, 3,010 flips on, 2,041 off), the random waves (5,233, 1,342,210, 205,477, 3,702, 2,500),
## the changed rules (2,488, 647,032, 111,657, 1,902, 1,379) and the walkers (12,820, 2,401,523,
## 258,684, 314,827 flips on).
## Row 241a: the changed rules carry `sight_up_tiles` 3 (data 0 + 3), so that run also takes the
## reach up a cliff (2,606, 657,068, 80,730 hidden, 2,509, 1,935, and 11,972 `seen_up`).
## Row 99 (FlowCache serves every working field an equal share): the plain run measures 1,818
## flips on and 1,362 off now, so those two floors are 1,200 and 900.
const ARENA_FLOORS: Dictionary[StringName, int] = {
	&"restamps": 1900, &"covered": 500000, &"hidden": 70000, &"flips_on": 1200, &"flips_off": 900
}
const WAVES_FLOORS: Dictionary[StringName, int] = {
	&"restamps": 3400, &"covered": 890000, &"hidden": 135000, &"flips_on": 2400, &"flips_off": 1650
}
const CHANGED_FLOORS: Dictionary[StringName, int] = {
	&"restamps": 1700,
	&"covered": 430000,
	&"hidden": 54000,
	&"flips_on": 1650,
	&"flips_off": 1250,
	&"seen_up": 8000
}
const WALKERS_FLOORS: Dictionary[StringName, int] = {
	&"restamps": 8500, &"covered": 1600000, &"hidden": 170000, &"flips_on": 210000
}


func test_900_relief_ticks_match_after_every_tick() -> void:
	var rig: RefCounted = Rig.new().setup(Worlds.relief)
	assert_array(rig.problems).is_empty()
	assert_int(rig.worlds[1].fog.raised).is_greater(0)
	assert_str(rig.run(TICKS, Orders.arena)).is_empty()
	assert_array(rig.loops[1].replay.checkpoint_hashes).is_equal(
		rig.loops[0].replay.checkpoint_hashes
	)
	assert_int(rig.loops[1].last_hash).is_equal(rig.loops[0].last_hash)
	_assert_reached(rig.tally(), ARENA_FLOORS, "relief arena")


func test_900_ticks_of_random_waves_with_every_phase_in_c_plus_plus_match() -> void:
	var rig: RefCounted = Rig.new().setup(Worlds.relief, Rig.ALL)
	assert_array(rig.problems).is_empty()
	assert_str(rig.run(TICKS, Orders.random_waves.bind(7))).is_empty()
	assert_int(rig.loops[1].last_hash).is_equal(rig.loops[0].last_hash)
	_assert_reached(rig.tally(), WAVES_FLOORS, "relief waves")


## Every rule int of the data +3 and the fog cadence on 4: the players take their turns on ticks 0,
## 4, 8 and 1, 5, 9, so a rule or a cadence written in C++ fails.
func test_the_same_run_on_changed_rules_matches() -> void:
	var rules: RulesDef = (
		(load("res://data/dev/arena/rules.tres") as RulesDef).duplicate() as RulesDef
	)
	for info: Dictionary in rules.get_property_list():
		if (int(info["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and info["type"] == TYPE_INT:
			rules.set(info["name"], int(rules.get(info["name"])) + 3)
	rules.fog_period_ticks = 4
	var rig: RefCounted = Rig.new().setup(Worlds.relief.bind(rules), Rig.ONLY)
	assert_array(rig.problems).is_empty()
	assert_int(rig.worlds[1].fog_period_ticks).is_equal(4)
	assert_str(rig.run(TICKS, Orders.arena)).is_empty()
	_assert_reached(rig.tally(), CHANGED_FLOORS, "relief on changed rules")


## The rows jump across the heights, to the corners and edges and off the map, stack, die and are
## replaced, so a viewer's stamp and its unstamp meet every height pair, with full dirty blocks.
func test_900_ticks_of_random_walkers_across_the_heights_match() -> void:
	var rig: RefCounted = Rig.new().setup(Worlds.relief, Rig.ALL)
	assert_array(rig.problems).is_empty()
	assert_str(rig.run(TICKS, Orders.walkers.bind(11, 4, 4))).is_empty()
	assert_int(rig.loops[1].last_hash).is_equal(rig.loops[0].last_hash)
	_assert_reached(rig.tally(), WALKERS_FLOORS, "relief walkers")


func _assert_reached(
	tally: Dictionary[StringName, int], least: Dictionary[StringName, int], label: String
) -> void:
	for name: StringName in least:
		var message: String = "%s: reached %s (%d)" % [label, name, tally[name]]
		assert_int(tally[name]).override_failure_message(message).is_greater(least[name] - 1)
