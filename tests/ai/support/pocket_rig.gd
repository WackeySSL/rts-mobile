extends RefCounted
## The pocket guard's rig (plan row 210, `AiExitGuard.pockets`). Not a test suite. A 24 x 24
## half-turn map of open ground with a rock-walled 4 x 4 pocket in each seat's corner and a two-tile
## gap in its wall ((4, 1) and (4, 2) for seat 1), the Headquarters near the middle, every tile
## explored. Seat 2 takes the mirror of every tile (`at`).

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const FactionRig: GDScript = preload("res://tests/ai/support/faction_rig.gd")

const SIZE: int = 24
const HQ: int = 3
const HQ_1: Vector2i = Vector2i(8, 8)


## `tile` for seat 1, or the origin of the footprint of `size` that mirrors it for seat 2.
static func at(seat: int, tile: Vector2i, size: Vector2i) -> Vector2i:
	if seat == 1:
		return tile
	return Vector2i(SIZE - tile.x - size.x, SIZE - tile.y - size.y)


## The rig as a World, with rock also on `rocks` and scrub (FOOT walks it, vehicles do not) on
## `scrubs`, and their mirrors.
static func world(rocks: Array[Vector2i] = [], scrubs: Array[Vector2i] = []) -> World:
	var lines: Array[String] = []
	for line: int in SIZE:
		var text: String = ""
		for column: int in SIZE:
			var rock: bool = _wall(column, line) or _wall(SIZE - 1 - column, SIZE - 1 - line)
			rock = rock or rocks.has(Vector2i(column, line))
			rock = rock or rocks.has(Vector2i(SIZE - 1 - column, SIZE - 1 - line))
			var scrub: bool = scrubs.has(Vector2i(column, line))
			scrub = scrub or scrubs.has(Vector2i(SIZE - 1 - column, SIZE - 1 - line))
			text += "^" if scrub else ("#" if rock else ".")
		lines.append(text)
	var scenario: ScenarioDef = FactionRig.scenario("fossil", "fossil")
	scenario.map.rows = PackedStringArray(lines)
	scenario.map.symmetry = MapRelief.SYM_HALF_TURN
	var spawns: Array[SpawnDef] = []
	for seat: int in [1, 2]:
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = seat
		spawn.unit = load(FactionRig.UNIT_DIR + "headquarters.tres") as UnitDef
		spawn.count = 1
		spawn.origin_tile = at(seat, HQ_1, Vector2i(HQ, HQ))
		spawns.append(spawn)
	scenario.spawns = spawns
	var out: World = World.from_scenario(scenario)
	AiRig.explore_all(out)
	out.credits[1] = 100000
	out.credits[2] = 100000
	Power.run(out)
	return out


## A unit of `id` for `seat` on the centre of `tile` (seat 1's tile; seat 2 takes its mirror).
static func unit(out: World, seat: int, id: String, tile: Vector2i) -> int:
	var cell: Vector2i = at(seat, tile, Vector2i.ONE)
	return AiRig.add_unit_of(
		out,
		seat,
		id,
		cell.x * World.MILLI_PER_TILE + World.TILE_CENTRE,
		cell.y * World.MILLI_PER_TILE + World.TILE_CENTRE
	)


## A Normal fossil economy of `seat` whose census has run on `out`, with `exit_guard_pockets` as
## given (-1: the level's own).
static func economy(out: World, seat: int, pockets: int = -1) -> AiEconomy:
	var level: AiDifficultyDef = Rig.level_of("normal").duplicate()
	if pockets >= 0:
		level.exit_guard_pockets = pockets
	var made: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), level, seat)
	made._resolve(PlayerView.of(out, seat))
	made._take_census(PlayerView.of(out, seat))
	return made


## Seat 1's pocket wall: column 4 and row 4 up to the corner, but for the gap.
static func _wall(column: int, line: int) -> bool:
	var wall: bool = (column == 4 and line <= 4) or (line == 4 and column <= 4)
	return wall and not (column == 4 and (line == 1 or line == 2))
