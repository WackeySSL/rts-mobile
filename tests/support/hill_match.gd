extends RefCounted
## A match on a real map, for the same-picture tests of row 274. On a map with ramps, tanks stand
## on a plateau, on a ramp and below it, and one drives up another ramp, stops on it and drives on
## to the top. Kestrel Flats has a relief without any: there they stand and drive on the plain.
## Not a suite.

const HIGHLAND: String = "res://data/scenarios/skirmish_highland_showcase.tres"
const KESTREL: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const ME: int = 1

var ids: PackedInt32Array = PackedInt32Array()  ## High, on the ramp, low, the driver.
var _slope: Vector2i = Vector2i.ZERO  ## Where the driver stops, milli-tiles.
var _top: Vector2i = Vector2i.ZERO


## Adds the four tanks to the running match.
func _init(runner: MatchRunner) -> void:
	var snap: MatchSnapshot = runner.snapshot
	var ramps: PackedInt32Array = Relief.ramp_list(snap.height, snap.map_cols, snap.map_rows)
	var found: Array[Array] = []
	for at: int in range(0, ramps.size(), MapRelief.RAMP_STRIDE):
		if ramps[at + 5] == MapRelief.SHAPE_STRAIGHT:
			found.append(_spots(ramps, at))
	if found.size() < 2:
		found = [_plain(14), _plain(18)]
	var tank: int = snap.type_ids.find(&"light_tank")
	for spot: Vector2i in [found[0][2], found[0][1], found[0][0], found[1][0]]:
		ids.append(runner.world.add_unit(ME, tank, spot.x, spot.y))
	_slope = found[1][1]
	_top = found[1][2]


## Low before the ramp at `at` of `ramps`, its middle, and high behind it.
@warning_ignore("integer_division")
static func _spots(ramps: PackedInt32Array, at: int) -> Array[Vector2i]:
	var ways: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	var size: Vector2i = Vector2i(ramps[at + 2], ramps[at + 3])
	var up: Vector2i = ways[ramps[at + 4]]
	var middle: Vector2i = Vector2i(ramps[at], ramps[at + 1]) * 1000 + size * 500
	var out: Vector2i = up * (size.x * absi(up.x) + size.y * absi(up.y)) * 500 + up * 1500
	return [middle - out, middle, middle + out]


## Three spots in a line on column `col` of the plain.
static func _plain(col: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for row: int in [14, 18, 22]:
		out.append(Vector2i(col, row) * 1000 + Vector2i(500, 500))
	return out


func drive_to_slope() -> void:
	CommandQueue.submit(Command.move(ME, ids.slice(3), _slope.x, _slope.y))


## Whether the driver reached the top, within a tile.
func on_top(snap: MatchSnapshot) -> bool:
	var row: int = snap.index_of(ids[3])
	return (Vector2i(snap.pos_x[row], snap.pos_y[row]) - _top).length() < 1000.0


func drive_to_top() -> void:
	CommandQueue.submit(Command.move(ME, ids.slice(3), _top.x, _top.y))


## The field of `snap`'s map as if all of it were high ground.
static func all_high(snap: MatchSnapshot) -> ReliefField:
	var levels: PackedByteArray = snap.height.duplicate()
	levels.fill(MapRelief.HIGH)
	return ReliefField.make(levels, snap.map_cols, snap.map_rows)


static func own_field(snap: MatchSnapshot) -> ReliefField:
	return ReliefField.make(snap.height, snap.map_cols, snap.map_rows)
