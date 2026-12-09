extends RefCounted
## Worlds and helpers for the targeting tests (P41). Not a test suite.
##
## `data_world` builds a World from the three frozen unit types (rifle squad, rocket squad, light
## tank: types 0, 1 and 2, weapons 0, 1 and 2), so the ranges and armour percents are the ones of
## data/: rifle range 4000 and acquire 5000 with 100/10 percent against infantry/light, rocket 5000
## and 5500 with 20/100, tank 4500 and 5500 with 70/60; sight is 6000 or 7000. Targets within
## 6000 of their unit are inside its sight, which is the authoring rule of the fog PR (P46b). Units
## are the test's to add, owner 1 and 2 (`player_count` is 2).
##
## The vision rule (P46b) needs a stamped fog, and a row that is added to a prepared World starts
## blind (`fog_cell` -1) until its player's first FOG update (ADR 0010 section 1: tick 0 for
## player 1, tick 1 for player 2). The cases of the other suites add their units after the builder
## returns and order, attack and step from tick 0, so the builders reveal the map (`reveal`): every
## player sees every cell from the start, as the authoring rule would give them. The fog suites and
## the lockstep worlds pass `revealed` false and stamp real discs (`Worlds.stamp_fog`).

const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const RULES_PATH: String = "res://data/dev/arena/rules.tres"
const UNIT_DIR: String = "res://data/dev/arena/units/"
const RIFLE_PATH: String = UNIT_DIR + "rifle_squad.tres"
const ROCKET_PATH: String = UNIT_DIR + "rocket_squad.tres"
const TANK_PATH: String = UNIT_DIR + "light_tank.tres"
const RIFLE: int = 0
const ROCKET: int = 1
const TANK: int = 2


## A World of `cols` x `rows` open tiles with the frozen rules and the three frozen types, with
## the map revealed to both players unless `revealed` is false (see the top of the file). A suite
## about the shipped data passes `unit_dir` and `rules_path` (literals in the suite).
static func data_world(
	cols: int = 20,
	rows: int = 12,
	revealed: bool = true,
	unit_dir: String = UNIT_DIR,
	rules_path: String = RULES_PATH
) -> World:
	var units: Array[UnitDef] = []
	for id: String in ["rifle_squad", "rocket_squad", "light_tank"]:
		units.append(load(unit_dir + id + ".tres") as UnitDef)
	return world_of(units, cols, rows, revealed, 2, rules_path)


## A World of `cols` x `rows` open tiles with the frozen rules, one type per entry of `units`
## (type 0 is `units[0]`) and `players` players (two, as the scenarios), with the map
## revealed to all of them unless `revealed` is false (see the top of the file). `rules_path` is
## the rules file (the frozen one by default).
static func world_of(
	units: Array,
	cols: int = 20,
	rows: int = 12,
	revealed: bool = true,
	players: int = 2,
	rules_path: String = RULES_PATH
) -> World:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(cols, rows)
	scenario.player_count = players
	scenario.rules = load(rules_path) as RulesDef
	scenario.roster.assign(units)
	var world: World = World.from_scenario(scenario)
	if revealed:
		reveal(world)
	return world


## Makes every cell visible to every player for good: each visible count starts at 1, so a disc
## that is stamped or unstamped later (FOG updates, removals) never brings a cell to 0. `explored`
## and the dirty lists are left alone.
static func reveal(world: World) -> void:
	world.prepare()
	world.fog.visible.fill(1)


## A unit type for a test: a 300 radius, `sight` and `acquire` as given, and a weapon of `range`,
## `min_range` and `vs` (percents against infantry, light, heavy and building), or no weapon when
## `vs` is empty.
static func unit(
	id: StringName, sight: int, acquire: int, range_milli: int, min_range: int, vs: Array
) -> UnitDef:
	var def: UnitDef = UnitDef.new()
	def.type_id = id
	def.speed = 67
	def.radius = 300
	def.max_hp = 100
	def.sight_range = sight
	def.acquire_range = acquire
	if not vs.is_empty():
		var weapon: WeaponDef = WeaponDef.new()
		weapon.id = StringName(String(id) + "_gun")
		weapon.range = range_milli
		weapon.min_range = min_range
		weapon.damage = 10
		weapon.vs_armour = PackedInt32Array(vs)
		def.weapon = weapon
	return def


## The GRIDS and TARGETING phases as `Sim.step` runs them: the grid from the positions as they
## stand, then `Targeting.run` at the World's tick.
static func acquire(world: World) -> void:
	world.prepare()
	world.target_grid.rebuild(world.pos_x, world.pos_y, world.unit_count())
	Targeting.run(world)


## Sets the World's tick so that unit `id` is due (`(tick + stagger) % period == 0`, its row's
## stagger: the scan turn is on the stagger since row 132), at or after the current tick.
static func due_tick_for(world: World, id: int) -> int:
	var period: int = world.retarget_period_ticks
	var row: int = world.index_of(id)
	assert(row >= 0, "due_tick_for: no unit with id %d" % id)  # -1 would read the last row.
	if row < 0:
		return -1
	var turn: int = world.stagger[row]
	return world.tick + (period - (world.tick + turn) % period) % period


## The line-check and scan turns of a hand-built fixture on the id of its unit, for cases written
## in "unit N is due where (tick + N) % period == 0" (`GridWorld.align_turns`; row 125 keyed the
## turns on the owner's spawn ordinal, row 132 the scan too).
static func align_line_turns(world: World) -> void:
	GridWorld.align_turns(world)


## Makes unit `id` due, runs `acquire` and returns that unit's target id (0 = none).
static func target_of(world: World, id: int) -> int:
	world.tick = due_tick_for(world, id)
	acquire(world)
	return world.target[world.index_of(id)]


## `target_of` one tick later: the unit's next due tick after the one it just had.
static func retarget(world: World, id: int) -> int:
	world.tick += 1
	return target_of(world, id)


## Whether the unit in `row` scans at the World's tick: `(tick + stagger) % period == 0` (row 132).
static func is_due(world: World, row: int) -> bool:
	return (world.tick + world.stagger[row]) % maxi(world.retarget_period_ticks, 1) == 0


## The ids of the units that hold a target farther away than their own sight, in ascending order
## (with `due_only`, only the units that scan at the World's tick). Empty is what the fog PR's
## vision check needs to leave a case green (row P46b, the authoring rule): a test asserts it, so
## a failure names the units.
static func outside_sight(world: World, due_only: bool = false) -> Array[int]:
	var found: Array[int] = []
	for row: int in world.unit_count():
		var id: int = world.target[row]
		if id == 0 or (due_only and not is_due(world, row)):
			continue
		var other: int = world.index_of(id)
		if other < 0:
			found.append(world.unit_id[row])
			continue
		var dx: int = world.pos_x[other] - world.pos_x[row]
		var dy: int = world.pos_y[other] - world.pos_y[row]
		var sight: int = world.type_sight[world.type_index[row]]
		if dx * dx + dy * dy > sight * sight:
			found.append(world.unit_id[row])
	return found
