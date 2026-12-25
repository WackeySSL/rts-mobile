extends Node
## TEMPORARY, claude/r262-measure only: one AI match as the balance run plays it, with where units die (row 262).
## args joined by commas: map, lvl, seed (odd: League on top), v=<variant>: "base" or settings joined by "+":
## <unit>.<field>:<int>, w/<weapon>.<field>:<int>, ai/<level field>:<int>, order/<fossil|renew>:<steps by ;>.
const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const TICKS: int = 27000
const STEP: int = 15
const NEAR: int = 8000
const EARLY: int = 10800

var _hq: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _league: int = 1
var _seen: Dictionary = {}
var _r: Dictionary = {}
## The changed files: a Resource nobody holds leaves the cache, and the match would load the file afresh.
var _held: Array[Resource] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_play(arg)
	get_tree().quit()


func _change(variant: String, level: String) -> void:
	if variant == "base":
		return
	for part: String in variant.split("+"):
		var key: String = part.get_slice(":", 0)
		var value: String = part.get_slice(":", 1)
		if key.begins_with("order/"):
			var tier: String = {"easy": "weak", "normal": "standard", "hard": "strong"}[level]
			var order: AiBuildOrderDef = load(
				"res://data/ai/build_orders/%s_%s.tres" % [key.substr(6), tier]
			)
			var steps: Array[StringName] = []
			for step: String in value.split(";"):
				steps.append(StringName(step))
			order.steps = steps
			_held.append(order)
			continue
		var path: String = "res://data/units/%s.tres" % key.get_slice(".", 0)
		var field: String = key.get_slice(".", 1)
		if key.begins_with("w/"):
			path = "res://data/weapons/%s.tres" % key.substr(2).get_slice(".", 0)
		elif key.begins_with("ai/"):
			path = "res://data/ai/difficulty/%s.tres" % level
			field = key.substr(3)
		var def: Resource = load(path)
		assert(def != null and field in def, "no " + key)
		if def == null or not field in def:
			push_error("SCRIPT ERROR no such setting " + key)
			get_tree().quit(1)
			return
		def.set(field, int(value))
		_held.append(def)
	print("changed ", variant)


func _play(arg: String) -> void:
	var o: Dictionary = {"map": "kestrel", "lvl": "normal", "seed": "2001", "v": "base"}
	for part: String in arg.split(","):
		o[part.get_slice("=", 0)] = part.get_slice("=", 1)
	_change(o.v, o.lvl)
	var number: int = int(o.seed)
	var levels: Array[String] = [o.lvl, o.lvl]
	var setup: Dictionary = {}
	if o.map == "highland":
		var path: String = (
			"res://data/scenarios/skirmish_highland_showcase%s.tres"
			% ("" if number % 2 == 1 else "_mirrored")
		)
		var made: World = Smoke.world_of(number, path)
		Smoke.seat_income(made, levels)
		var refused: Array[String] = Smoke.attach_impl(made)
		assert(refused.is_empty())
		setup = {
			"world": made,
			"loop": Smoke.loop_of(made, number, path),
			"controllers": Smoke.controllers_of(number, path, levels),
			"seats": Smoke.seats_of(path, levels)
		}
	elif String(o.map).begins_with("gen-"):
		setup = Smoke.start(
			number,
			"cross",
			levels,
			"kestrel",
			String(o.map).get_slice("-", 1),
			int(String(o.map).get_slice("-", 2))
		)
	else:
		setup = Smoke.start(number, "cross", levels, o.map)
	if setup.is_empty():
		print("E " + JSON.stringify({"arg": arg, "refused": 1}))
		return
	var world: World = setup.world
	_league = 1 if setup.seats[0].faction == "fossil" else 2
	var extra: int = 25 * (((number - 1) / 2) % 16)  # Both sides, and both seats of a map: favours nobody.
	for player: int in [1, 2]:
		world.credits[player] += extra
	for row: int in world.unit_count():
		if world.type_foot_w[world.type_index[row]] > 0:
			_hq[world.owner[row]] = Vector2(world.pos_x[row], world.pos_y[row])
	_r = {
		"arg": arg,
		"extra": extra,
		"size": world.map_cols,
		"impl": Smoke.impl_name(),
		"defs": world.defs_hash(),
		"crushers": Array(world.type_crush_damage).max(),
		"dist": roundi(_hq[1].distance_to(_hq[2]) / 1000.0),
		"t": [],
		"died": [[0, 0, 0, 0, 0], [0, 0, 0, 0, 0]],
		"odds": [0.0, 0.0],
		"first": 0,
		"together": [0.0, 0.0],
		"samples": [0, 0],
		"lost": [{}, {}],
		"crush": 0
	}
	Smoke.run(world, setup.loop, setup.controllers, TICKS, null, _watch)
	_r.winner = 0 if world.match_end_tick == 0 else world.winner
	_r.side = "" if _r.winner == 0 else ("L" if _r.winner == _league else "A")
	_r.tick = world.tick
	_r.hash = world.state_hash()
	for side: int in 2:
		var total: int = (
			_r.died[side][0]
			+ _r.died[side][1]
			+ _r.died[side][2]
			+ _r.died[side][3]
			+ _r.died[side][4]
		)
		_r.odds[side] = snappedf(_r.odds[side] / maxf(total, 1.0), 0.001)
		_r.together[side] = snappedf(_r.together[side] / maxf(_r.samples[side], 1.0), 0.001)
	print("E " + JSON.stringify(_r))


## Side 0 is the League, 1 the Accord, whichever seat they have; the axis runs from its base (0) to the other's (1).
func _watch(world: World) -> void:
	if world.tick % 900 == 0:
		var line: Array = []
		for side: int in 2:
			var player: int = _league if side == 0 else 3 - _league
			line.append(
				[
					SideStrength.of(world, player).army_value,
					world.stat_harvested[player],
					world.stat_built[player],
					world.stat_lost_units[player],
					world.stat_lost_buildings[player]
				]
			)
		_r.t.append(line)
	if world.tick % STEP != 0 or world.tick > EARLY:
		return
	var from: Vector2 = _hq[_league]
	var along: Vector2 = _hq[3 - _league] - from
	var now: Dictionary = {}
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if (
			world.owner[row] == 0
			or world.hp[row] <= 0
			or world.type_speed[type] <= 0
			or world.type_harvest[type] > 0
		):
			continue
		var at: Vector2 = Vector2(world.pos_x[row], world.pos_y[row])
		now[world.unit_id[row]] = [
			0 if world.owner[row] == _league else 1,
			world.type_cost[type],
			at,
			(at - from).dot(along) / along.length_squared(),
			String(world.type_ids[type])
		]
	for id: int in _seen:
		if now.has(id):
			continue
		var gone: Array = _seen[id]
		var side: int = gone[0]
		var mine: float = 0.0
		var theirs: float = 0.0
		for other: Array in _seen.values():
			if gone[2].distance_to(other[2]) <= NEAR:
				if other[0] == side:
					mine += other[1]
				else:
					theirs += other[1]
		if theirs == 0.0 and _r.first == 0:
			continue
		if _r.first == 0:
			_r.first = world.tick
		_r.died[side][clampi(int(gone[3] * 5.0), 0, 4)] += gone[1]
		_r.odds[side] += gone[1] * mine / maxf(mine + theirs, 1.0)
		_r.lost[side][gone[4]] = int(_r.lost[side].get(gone[4], 0)) + 1
	_seen = now
	for side: int in 2:
		_together(side)


## The share of the value that is out of its own fifth of the map and within 8 tiles of its middle unit.
func _together(side: int) -> void:
	var out: Array = []
	var total: float = 0.0
	for unit: Array in _seen.values():
		var gone_out: float = unit[3] if side == 0 else 1.0 - unit[3]
		if unit[0] == side and gone_out > 0.25:
			out.append(unit)
			total += unit[1]
	if total < 2500.0:
		return
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	var sum: float = 0.0
	var middle: Vector2 = Vector2.ZERO
	for unit: Array in out:
		sum += unit[1]
		if sum >= total * 0.5:
			middle = unit[2]
			break
	var near: float = 0.0
	for unit: Array in out:
		if middle.distance_to(unit[2]) <= NEAR:
			near += unit[1]
	_r.together[side] += near / total
	_r.samples[side] += 1
