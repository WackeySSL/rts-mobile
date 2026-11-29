extends RefCounted
## A 64 x 64 skirmish on a transpose-symmetric map with relief (plan row P684, ADR 0055 section 8),
## crafted for the AI and the fairness suites. Not a test suite. Player 1 holds the left corner
## (column 7, row 54) and player 2 the right (column 54, row 7): the starts lie on the
## anti-diagonal, where the transpose and the half turn agree. The map has a plateau for each
## player with a ramp cut into its edge (the ADR 0055 implementation note: a ramp has walkable
## high ground at its top), a central plateau on the main diagonal with a pair of transposed
## ramps, and one ore field beside each base. Each layer is drawn for one side and merged with its
## transpose, so the map is its own transpose by construction; the suites check it anyway.

const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")

const SIDE: int = 64
## The scenario whose factions, rules and unit types the fixture takes.
const BASE_SCENARIO: String = SmokeRun.FOSSIL_MIRROR
const HQ_1: Vector2i = Vector2i(7, 54)
const HQ_2: Vector2i = Vector2i(54, 7)
const HQ_WIDE: int = 3


static func heights() -> Array[String]:
	var grid: Array[String] = []
	for _line: int in SIDE:
		grid.append("0".repeat(SIDE))
	# The central plateau on the main diagonal, a ramp in its west edge and one in its north edge.
	grid = _fill(grid, 26, 26, 12, 12, "1")
	grid = _fill(grid, 26, 30, 2, 3, "r")
	grid = _fill(grid, 30, 26, 3, 2, "r")
	# Player 1's side plateau, a ramp climbing east cut into its west edge.
	grid = _fill(grid, 18, 40, 8, 8, "1")
	grid = _fill(grid, 18, 42, 2, 3, "r")
	return _symmetric(grid, "0")


static func rows() -> Array[String]:
	var grid: Array[String] = _fill(Maps.grass(SIDE, SIDE), 13, 50, 4, 4, "o")
	# One more cell as near the Headquarters' centre as the field's nearest: a tie, which the base's
	# canonical order must settle the same way for both seats.
	grid = _fill(grid, 10, 50, 1, 1, "o")
	return _symmetric(grid, ".")


static func map() -> MapDef:
	return Maps.map(rows(), heights(), true, MapRelief.SYM_TRANSPOSE)


## The scenario: the mirror scenario's factions, rules and unit types, the fixture's map, and the
## two bases and rifle blocks on transposed tiles.
static func scenario() -> ScenarioDef:
	var base: ScenarioDef = load(BASE_SCENARIO) as ScenarioDef
	var made: ScenarioDef = ScenarioDef.new()
	made.map = map()
	made.map_size_tiles = Vector2i(SIDE, SIDE)
	made.camera_start_tile = HQ_1
	made.rules = base.rules
	made.player_count = 2
	made.factions = base.factions
	made.team_triads = base.team_triads
	var spawns: Array[SpawnDef] = []
	for spawn: SpawnDef in base.spawns:
		spawns.append(spawn.duplicate() as SpawnDef)
	spawns[0].origin_tile = HQ_1
	spawns[1].origin_tile = Vector2i(11, 50)
	spawns[2].origin_tile = HQ_2
	spawns[3].origin_tile = Vector2i(50, 11)
	spawns[3].columns = 1
	made.spawns = spawns
	return made


## The World of `match_seed` on the fixture, its replay loop and the controllers of `levels`, as
## `SmokeRun.start` makes them for a scenario file.
static func start(match_seed: int, levels: Array[String]) -> Dictionary:
	var made: ScenarioDef = scenario()
	var world: World = World.from_scenario(made, DetRandom.create(match_seed, DetRandom.STREAM_SIM))
	SmokeRun.seat_income(world, levels)
	var controllers: Array[AiController] = []
	for index: int in levels.size():
		var player: int = index + 1
		var rng: DetRandom = DetRandom.create(match_seed, DetRandom.STREAM_AI_BASE + player)
		var faction: String = String(made.factions[player].id)
		var level: AiDifficultyDef = (
			load("res://data/ai/difficulty/%s.tres" % levels[index]) as AiDifficultyDef
		)
		var def: AiDef = load(SmokeRun.def_path(faction, levels[index])) as AiDef
		controllers.append(AiFactory.create(def, level, player, rng))
	return {
		"world": world,
		"loop": MatchLoop.create(null, "", match_seed, world),
		"controllers": controllers,
	}


## `grid` with the rectangle at (`column`, `row`), `wide` x `tall`, set to `char`.
static func _fill(
	grid: Array[String], column: int, row: int, wide: int, tall: int, char: String
) -> Array[String]:
	var out: Array[String] = grid.duplicate()
	for line: int in range(row, row + tall):
		out[line] = out[line].left(column) + char.repeat(wide) + out[line].substr(column + wide)
	return out


## `grid` united with its transpose: a cell that is `blank` takes the transposed grid's character.
static func _symmetric(grid: Array[String], blank: String) -> Array[String]:
	var flipped: Array[String] = Maps.transpose(grid)
	var out: Array[String] = []
	for line: int in grid.size():
		var merged: String = ""
		for column: int in grid[line].length():
			var mine: String = grid[line][column]
			merged += flipped[line][column] if mine == blank else mine
		out.append(merged)
	return out
